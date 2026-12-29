// Runs the real migration on embedded Postgres, with a minimal stand-in for
// what Supabase provides (roles, auth.users, auth.uid).
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";

const db = new PGlite();
const id = (n: number) => `00000000-0000-4000-8000-00000000000${n}`;
const [ana, ben, eve, out] = [1, 2, 3, 4].map(id);

type Row = Record<string, any>;
async function as(user: string | null, sql: string, params: unknown[] = [], role = "authenticated"): Promise<Row[]> {
  return db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [user ?? ""]);
    await tx.exec(`set local role ${role}`);
    return (await tx.query(sql, params)).rows as Row[];
  });
}
const server = (sql: string, params: unknown[] = []) => as(null, sql, params, "service_role");
const denied = (p: Promise<unknown>, code = "42501") => assert.rejects(p, { code });
const post = async (user: string, body: string) => {
  await as(user, "insert into posts (body) values ($1)", [body]);
  return (await as(user, "select id from posts where body = $1", [body]))[0].id as string;
};

before(async () => {
  await db.exec(`
    create role anon; create role authenticated; create role service_role bypassrls;
    create schema auth;
    create table auth.users (id uuid primary key, raw_user_meta_data jsonb);
    create function auth.uid() returns uuid language sql stable as
      $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
    grant usage on schema auth to anon, authenticated, service_role;
    grant usage on schema public to anon, authenticated, service_role;`);
  for (const file of ["20261229000001_mvp.sql", "20261229000002_friend_requests.sql"]) {
    await db.exec(readFileSync(new URL(`../migrations/${file}`, import.meta.url), "utf8"));
  }
  for (const [u, name] of [[ana, "Ana"], [ben, "Ben"], [eve, "Eve"], [out, "Out"]]) {
    await db.query("insert into auth.users values ($1, $2)",
      [u, { display_name: name, preferred_language: "fr" }]);
  }
  await db.query("insert into campuses (code, name) values ('OTHER', 'Other')");
  await db.query("update profiles set campus_id = (select id from campuses where code='OTHER') where id = $1", [out]);
});

test("sign-up creates a profile and saves the language privately", async () => {
  assert.equal((await as(ana, "select preferred_language p from user_settings"))[0].p, "fr");
  assert.equal((await as(ana, "select * from user_settings where user_id = $1", [ben])).length, 0);
  await as(ana, `insert into user_settings (user_id, preferred_language) values ($1, 'ar')
                 on conflict (user_id) do update set preferred_language = excluded.preferred_language`, [ana]);
  assert.equal((await as(ana, "select preferred_language p from user_settings"))[0].p, "ar");
});

test("signed-out visitors get nothing", async () => {
  for (const t of ["posts", "messages", "profiles", "content_translations"]) {
    await denied(as(null, `select * from ${t}`, [], "anon"));
  }
});

test("posts stay on their campus and authors cannot be forged", async () => {
  const p = await post(ana, "campus post");
  assert.equal((await as(ben, "select author_name from post_feed where id = $1", [p]))[0].author_name, "Ana");
  assert.equal((await as(out, "select * from posts")).length, 0);
  await denied(as(eve, "insert into posts (body, author_id) values ('x', $1)", [ana]));
  assert.equal((await as(eve, "update posts set body = 'hacked' where id = $1 returning id", [p])).length, 0);
  await denied(as(out, "insert into post_comments (post_id, body) values ($1, 'hi')", [p]));
  await denied(as(ana, "update profiles set suspended_at = null"));
});

test("replies must belong to the same post", async () => {
  const [a, b] = [await post(ana, "post A"), await post(ana, "post B")];
  await as(ben, "insert into post_comments (post_id, body) values ($1, 'parent')", [a]);
  const c = (await as(ben, "select id from post_comments where post_id = $1", [a]))[0].id;
  await as(ana, "insert into post_comments (post_id, parent_id, body) values ($1, $2, 'ok')", [a, c]);
  await denied(as(ana, "insert into post_comments (post_id, parent_id, body) values ($1, $2, 'bad')", [b, c]), "23503");
});

test("anonymous aliases: stable in a thread, restarted in the next", async () => {
  const thread = async (u: string) => (await as(u, "select create_anonymous_thread('t') id"))[0].id;
  const say = (u: string, t: string, parent: string | null = null) =>
    as(u, "select add_anonymous_comment($1, 'c', $2) id", [t, parent]);
  const aliases = async (t: string) =>
    (await as(ana, "select alias_no from anonymous_comments where thread_id = $1 order by created_at", [t])).map((r) => r.alias_no);

  const t1 = await thread(ana);
  const first = (await say(ben, t1))[0].id;
  await say(eve, t1); await say(ana, t1); await say(ben, t1, first);
  assert.deepEqual(await aliases(t1), [1, 2, 0, 1]);
  const t2 = await thread(eve);
  await say(ana, t2); await say(eve, t2);
  assert.deepEqual(await aliases(t2), [1, 0]);
  assert.equal((await as(ben, "select my_anonymous_alias($1) n", [t1]))[0].n, 1);
  assert.equal((await as(ben, "select my_anonymous_alias($1) n", [t2]))[0].n, null);
  await denied(say(out, t1));
});

test("no client can reach the identity mapping", async () => {
  for (const role of ["anon", "authenticated"]) {
    await denied(as(ana, "select * from private.anonymous_participants", [], role));
  }
  await denied(as(ana, "insert into anonymous_comments (thread_id, alias_no, body) select id, 0, 'x' from anonymous_threads limit 1"));
  await denied(as(ana, "select suspend_anonymous_participant($1, 1, 'm', 'r')", [ana]));
  const cols = (await db.query<Row>(`select column_name c from information_schema.columns
    where table_schema = 'public' and table_name like 'anonymous%'`)).rows.map((r) => r.c);
  assert.ok(!cols.some((c) => /user|author|sender/.test(c)), cols.join());
});

test("messages: consent first, members only", async () => {
  const c = (await as(ana, "select request_conversation($1) id", [ben]))[0].id;
  const send = (u: string, body = "salut") => as(u, "insert into messages (conversation_id, body) values ($1, $2)", [c, body]);
  await denied(send(ana));
  await denied(as(ana, "select accept_conversation($1)", [c]));
  await as(ben, "select accept_conversation($1)", [c]);
  await send(ana); await send(ben);
  assert.equal((await as(ben, "select request_conversation($1) id", [ana]))[0].id, c, "one per pair");
  assert.equal((await as(eve, "select * from messages")).length, 0);
  await denied(send(eve));
  // Translation follows the same rule.
  const m = (await as(ana, "select id from messages limit 1"))[0].id;
  assert.equal((await as(ben, "select * from translation_source('message', $1)", [m])).length, 1);
  assert.equal((await as(eve, "select * from translation_source('message', $1)", [m])).length, 0);

  await as(ben, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [ben, ana]);
  await denied(send(ana));
  await denied(as(ana, "select request_conversation($1)", [ben]));
  await post(ana, "after block");
  assert.equal((await as(ben, "select * from posts where author_id = $1", [ana])).length, 0);
  await as(ben, "delete from blocks where blocker_id = $1", [ben]);
});

test("translations: cached privately, dropped on edit and delete", async () => {
  const p = await post(eve, "Hello");
  const save = (v: number) => server("select store_translation('post', $1, $2, 'fr', 'e/1', 'en', 'Bonjour') ok", [p, v]);
  const count = async () => (await server("select count(*)::int n from content_translations where content_id = $1", [p]))[0].n;
  assert.equal((await save(1))[0].ok, true);
  assert.equal((await as(ana, "select lang, version from posts where id = $1", [p]))[0].lang, "en");
  await denied(as(eve, "select * from content_translations"));
  await denied(as(eve, "select store_translation('post', $1, 1, 'ar', 'e/1', 'en', 'spam')", [p]));

  await as(eve, "update posts set body = 'Hello, edited' where id = $1", [p]);
  const row = (await as(eve, "select version, lang from posts where id = $1", [p]))[0];
  assert.deepEqual([row.version, row.lang, await count()], [2, null, 0]);
  assert.equal((await save(1))[0].ok, false, "late result for an old version is refused");
  await save(2);
  assert.equal(await count(), 1);
  await as(eve, "delete from posts where id = $1", [p]);
  assert.equal(await count(), 0);
});

test("deleting a post also clears its comments' translations", async () => {
  const p = await post(eve, "parent");
  await as(ben, "insert into post_comments (post_id, body) values ($1, 'hi')", [p]);
  const c = (await as(ben, "select id from post_comments where post_id = $1", [p]))[0].id;
  await server("select store_translation('comment', $1, 1, 'fr', 'e/1', 'en', 'salut')", [c]);
  await as(eve, "delete from posts where id = $1", [p]);
  assert.equal((await server("select * from content_translations where content_id = $1", [c])).length, 0);
});

test("translation quota is per user and for the whole month", async () => {
  const claim = async (u: string, chars: number) =>
    (await server("select claim_translation_quota($1, $2, 2, 100) ok", [u, chars]))[0].ok;
  assert.deepEqual([await claim(ana, 10), await claim(ana, 10), await claim(ana, 10)], [true, true, false]);
  assert.equal(await claim(ben, 81), false);
  assert.equal(await claim(ben, 80), true);
  await denied(as(ana, "select claim_translation_quota($1, 1, 9999, 9999)", [ana]));
});

test("friend requests: lifecycle, direction, campus and no direct writes", async () => {
  const send = (u: string, other: string) => as(u, "select send_friend_request($1) id", [other]);
  const act = (u: string, fn: string, request: string) => as(u, `select ${fn}($1)`, [request]);
  const rows = (u: string) => as(u, "select id, status, requester_id from friend_requests");
  const statusOf = async (request: string) =>
    (await server("select status from friend_requests where id = $1", [request]))[0]?.status;

  // Ana asks Ben. Repeating returns the same request.
  const first = (await send(ana, ben))[0].id;
  assert.equal((await send(ana, ben))[0].id, first);
  assert.equal((await server("select * from friend_requests")).length, 1);
  assert.equal((await rows(ana)).length, 1);
  assert.equal((await rows(ben)).length, 1);
  assert.equal((await rows(eve)).length, 0, "strangers see nothing");

  // Wrong people, wrong direction.
  await denied(act(ana, "accept_friend_request", first));
  await denied(act(eve, "accept_friend_request", first));
  await denied(act(eve, "cancel_friend_request", first));
  await denied(act(eve, "decline_friend_request", first));
  await denied(act(ben, "cancel_friend_request", first));
  await denied(act(ana, "decline_friend_request", first));
  await denied(act(ben, "accept_friend_request", "00000000-0000-4000-8000-0000000000ff"));
  assert.equal(await statusOf(first), "pending");

  // Accepting works once for the recipient and twice does no harm.
  await act(ben, "accept_friend_request", first);
  await act(ben, "accept_friend_request", first);
  assert.equal(await statusOf(first), "accepted");
  assert.equal((await send(ben, ana))[0].id, first, "friends stay one row");
  await denied(act(ana, "cancel_friend_request", first));
  await denied(act(ben, "decline_friend_request", first));

  // Not yourself, not another campus, in either direction.
  await denied(send(ana, ana));
  await denied(send(ana, out));
  await denied(send(out, ana));

  // Clients cannot write to the table directly.
  await denied(as(ana, "insert into friend_requests (requester_id, recipient_id) values ($1, $2)", [ana, eve]));
  await denied(as(ben, "update friend_requests set status = 'accepted'"));
  await denied(as(ben, "delete from friend_requests"));
  await denied(as(null, "select * from friend_requests", [], "anon"));
  assert.equal(await statusOf(first), "accepted");

  // Decline and cancel remove the row, so the pair can start again.
  const second = (await send(ben, eve))[0].id;
  await act(eve, "decline_friend_request", second);
  assert.equal(await statusOf(second), undefined);
  await denied(act(eve, "decline_friend_request", second));
  const third = (await send(ben, eve))[0].id;
  await act(ben, "cancel_friend_request", third);
  assert.equal(await statusOf(third), undefined);

  // Blocking, in either direction, hides the request and stops accepting.
  const fourth = (await send(ben, eve))[0].id;
  await as(eve, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [eve, ben]);
  await denied(act(eve, "accept_friend_request", fourth));
  await denied(send(ben, eve));
  await denied(send(eve, ben));
  assert.equal((await rows(ben)).filter((r) => r.id === fourth).length, 0);
  assert.equal((await rows(eve)).length, 0);
  await as(eve, "delete from blocks where blocker_id = $1", [eve]);
  assert.equal((await rows(eve)).length, 1, "unblocking brings it back");

  // Repeated and simultaneous requests end as a single friendship.
  const both = await Promise.all([send(ben, eve), send(eve, ben), send(ben, eve)]);
  assert.deepEqual([...new Set(both.map((r) => r[0].id))], [fourth]);
  assert.equal((await server("select * from friend_requests where status = 'accepted' and id = $1", [fourth])).length, 1);

  // Ana asks Eve while Eve asks Ana: one friendship.
  const mutual = await Promise.all([send(ana, eve), send(eve, ana)]);
  assert.equal(mutual[0][0].id, mutual[1][0].id);
  assert.equal(await statusOf(mutual[0][0].id), "accepted");

  // An existing friendship is hidden while either student has blocked the other.
  await as(ana, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [ana, ben]);
  assert.equal((await rows(ben)).filter((r) => r.id === first).length, 0);
  assert.equal((await rows(ana)).filter((r) => r.id === first).length, 0);
  await as(ana, "delete from blocks where blocker_id = $1", [ana]);
  assert.equal((await rows(ana)).filter((r) => r.id === first).length, 1);

  assert.equal((await server("select * from friend_requests")).length, 3);
});

test("spam limit, suspension without naming, and account deletion", async () => {
  await assert.rejects((async () => { for (let i = 0; i < 20; i++) await as(ben, "insert into posts (body) values ('spam')"); })(), { code: "P0429" });
  const t = (await as(ana, "select create_anonymous_thread('x') id"))[0].id;
  await as(ben, "select add_anonymous_comment($1, 'abuse')", [t]);
  await server("select suspend_anonymous_participant($1, 1, 'mod', 'abuse')", [t]);
  await denied(as(ben, "select add_anonymous_comment($1, 'more')", [t]));
  assert.equal((await db.query("select * from private.moderation_log")).rows.length, 1);

  await db.query("delete from auth.users where id = $1", [ben]);
  assert.equal((await db.query("select * from posts where author_id = $1", [ben])).rows.length, 0);
  // The freed alias is not reused, so nobody inherits old comments.
  await as(eve, "select add_anonymous_comment($1, 'new')", [t]);
  assert.equal((await as(eve, "select my_anonymous_alias($1) n", [t]))[0].n, 2);
});
