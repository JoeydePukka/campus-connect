// Runs the real migration on embedded Postgres, with a minimal stand-in for
// what Supabase provides (roles, auth.users, auth.uid).
import assert from "node:assert/strict";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";
import { migrations, supabase } from "./setup.ts";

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
// Sets the scene. Nothing in the app has this access.
const owner = async (sql: string, params: unknown[] = []) => (await db.query<Row>(sql, params)).rows;
const server = (sql: string, params: unknown[] = []) => as(null, sql, params, "service_role");
const denied = (p: Promise<unknown>, code = "42501") => assert.rejects(p, { code });
const post = async (user: string, body: string) => {
  await as(user, "insert into posts (body) values ($1)", [body]);
  return (await as(user, "select id from posts where body = $1", [body]))[0].id as string;
};
const vote = (user: string | null, type: string, item: string, value: number | null, role = "authenticated") =>
  as(user, "select cast_vote($1, $2, $3)", [type, item, value], role);

const edit = (user: string | null, type: string, item: string, version: number, body: string, role = "authenticated") =>
  as(user, "select edit_content($1, $2, $3, $4)", [type, item, version, body], role);
const remove = (user: string | null, type: string, item: string, role = "authenticated") =>
  as(user, "select delete_content($1, $2)", [type, item], role);

before(async () => {
  await db.exec(supabase);
  for (const sql of migrations) await db.exec(sql);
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
  await denied(as(eve, "update posts set body = 'hacked' where id = $1", [p]));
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

  await edit(eve, "post", p, 1, "Hello, edited");
  const row = (await as(eve, "select version, lang from posts where id = $1", [p]))[0];
  assert.deepEqual([row.version, row.lang, await count()], [2, null, 0]);
  assert.equal((await save(1))[0].ok, false, "late result for an old version is refused");
  await save(2);
  assert.equal(await count(), 1);
  await remove(eve, "post", p);
  assert.equal(await count(), 0);
});

test("deleting a post also clears its comments' translations", async () => {
  const p = await post(eve, "parent");
  await as(ben, "insert into post_comments (post_id, body) values ($1, 'hi')", [p]);
  const c = (await as(ben, "select id from post_comments where post_id = $1", [p]))[0].id;
  await server("select store_translation('comment', $1, 1, 'fr', 'e/1', 'en', 'salut')", [c]);
  await remove(eve, "post", p);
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
    (await owner("select status from friend_requests where id = $1", [request]))[0]?.status;

  // Ana asks Ben. Repeating returns the same request.
  const first = (await send(ana, ben))[0].id;
  assert.equal((await send(ana, ben))[0].id, first);
  assert.equal((await owner("select * from friend_requests")).length, 1);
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
  assert.equal((await owner("select * from friend_requests where status = 'accepted' and id = $1", [fourth])).length, 1);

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

  assert.equal((await owner("select * from friend_requests")).length, 3);
});

test("notifications: right person, own only, no forging", async () => {
  await owner("delete from notifications");
  await owner("delete from friend_requests");
  await owner("delete from conversations");
  const kinds = async (u: string) => (await as(u, "select kind from notifications order by created_at, kind")).map((r) => r.kind);
  const unread = async (u: string) => (await as(u, "select 1 from notifications where read_at is null")).length;

  // Comments and replies. Nobody is notified about themselves, or twice for one reply.
  const p = await post(ana, "notify me");
  const comment = async (u: string, parent: string | null) => (await as(u,
    "insert into post_comments (post_id, parent_id, body) values ($1, $2, 'c') returning id", [p, parent]))[0].id as string;
  await comment(ana, null);
  assert.deepEqual(await kinds(ana), []);
  const c = await comment(ben, null);
  const reply = await comment(eve, c);
  assert.deepEqual(await kinds(ana), ["comment", "comment"]);
  assert.deepEqual(await kinds(ben), ["reply"]);
  assert.equal((await as(ana, "select actor_id a from notifications order by created_at limit 1"))[0].a, ben);

  // Taking a like back, or deleting a comment, takes its notification back.
  await vote(ben, "post", p, 1);
  assert.equal((await kinds(ana)).filter((k) => k === "like").length, 1);
  await vote(ben, "post", p, -1);
  assert.equal((await kinds(ana)).filter((k) => k === "like").length, 0, "a downvote never notifies");
  await vote(ben, "post", p, 0);
  await remove(eve, "comment", reply);
  await remove(ben, "comment", c);
  assert.deepEqual(await kinds(ana), []);

  // Friends.
  const f = (await as(ana, "select send_friend_request($1) id", [ben]))[0].id;
  assert.deepEqual(await kinds(ben), ["friend_request"]);
  await as(ben, "select accept_friend_request($1)", [f]);
  assert.deepEqual(await kinds(ana), ["friend_accepted"]);

  // Chat: many messages are one notification, which becomes unread again.
  const chat = (await as(ana, "select request_conversation($1) id", [ben]))[0].id;
  await as(ben, "select accept_conversation($1)", [chat]);
  const say = (u: string) => as(u, "insert into messages (conversation_id, body) values ($1, 'hey')", [chat]);
  await say(ana); await say(ana);
  assert.deepEqual((await kinds(ben)).sort(), ["chat_request", "friend_request", "message"]);
  assert.deepEqual((await kinds(ana)).sort(), ["chat_accepted", "friend_accepted"]);
  await as(ben, "select mark_notifications_read()");
  assert.equal(await unread(ben), 0);
  assert.equal(await unread(ana), 2, "only the caller's own are marked");
  await say(ana);
  assert.equal(await unread(ben), 1);

  // Clients cannot write, forge or call the internals, and signed-out visitors see nothing.
  await denied(as(eve, "insert into notifications (user_id, actor_id, kind) values ($1, $2, 'like')", [ana, ben]));
  await denied(as(ben, "update notifications set read_at = null"));
  await denied(as(ben, "delete from notifications"));
  await denied(as(eve, "select private.notify($1, 'like')", [ana]));
  await denied(as(null, "select * from notifications", [], "anon"));
  await denied(as(null, "select mark_notifications_read()", [], "anon"));

  // Blocking hides old notifications and stops new ones.
  await as(ben, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [ben, ana]);
  assert.deepEqual(await kinds(ben), []);
  await as(ben, "delete from blocks where blocker_id = $1", [ben]);

});

test("notifications: anonymous discussions tell the author and whoever was answered, by alias only", async () => {
  const [sue, tom, una] = [await student("d1", "Sue"), await student("d2", "Tom"), await student("d3", "Una")];
  const t = (await as(sue, "select create_anonymous_thread('hello') id"))[0].id as string;
  const say = async (u: string, parent: string | null = null) =>
    (await as(u, "select add_anonymous_comment($1, 'secret words', $2) id", [t, parent]))[0].id as string;
  const mine = (u: string) => as(u, "select kind, alias_no, thread_id, read_at is null as unread from notifications");
  const entry = (kind: string, alias_no: number) => [{ kind, alias_no, thread_id: t, unread: true }];

  await say(sue);
  assert.deepEqual(await mine(sue), [], "not about oneself");
  const c = await say(tom);
  assert.deepEqual(await mine(sue), entry("anonymous_comment", 1));
  assert.deepEqual(await mine(tom), []);

  // Una answers Tom: only Tom hears about it, not Sue, whose discussion it is.
  await as(sue, "select mark_notifications_read()");
  const u = await say(una, c);
  assert.deepEqual(await mine(tom), entry("anonymous_reply", 2));
  assert.deepEqual(await mine(sue), [{ ...entry("anonymous_comment", 1)[0], unread: false }], "unchanged");
  assert.deepEqual(await mine(una), []);
  await say(una);
  assert.deepEqual(await mine(sue), entry("anonymous_comment", 2), "one entry, unread again");

  // Answering oneself tells nobody, not even the discussion's author.
  const all = async () => JSON.stringify(await owner("select * from notifications order by id"));
  const before = await all();
  await say(una, u);
  assert.equal(await all(), before);
  const own = await say(sue, u);
  assert.deepEqual(await mine(una), entry("anonymous_reply", 0), "the author answering");
  await say(tom, own);
  assert.deepEqual(await mine(sue), entry("anonymous_reply", 1), "an answer to the author counts once");

  // It leads to the latest answer, and stays when that is deleted.
  const leads = async (u: string) => (await as(u, "select answer_id a, anonymous_comment_id m from notifications"))[0];
  const last = await say(tom, own);
  assert.deepEqual(await leads(sue), { a: last, m: null });
  await as(tom, "select delete_content('anonymous_comment', $1)", [last]);
  assert.deepEqual(await mine(sue), entry("anonymous_reply", 1), "the entry stays");
  await owner("delete from anonymous_comments where id = $1", [last]);
  assert.deepEqual(await leads(sue), { a: null, m: null });

  // Nothing in a row points to the person who wrote.
  const rows = await as(sue, "select * from notifications");
  assert.equal(rows[0].actor_id, null);
  assert.ok(![tom, una].some((x) => JSON.stringify(rows).includes(x)) && !JSON.stringify(rows).includes("secret"));

  // Blocking by name changes nothing, or it would reveal who an alias is.
  await as(sue, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [sue, tom]);
  await as(sue, "select mark_notifications_read()");
  await say(tom);
  assert.deepEqual(await mine(sue), entry("anonymous_comment", 1));

  await db.query("delete from anonymous_threads where id = $1", [t]);
  for (const x of [sue, tom, una]) assert.deepEqual(await mine(x), [], "gone with the discussion");
});

test("my anonymous activity: the caller's own history only, no identity data", async () => {
  const mine = (u: string) => as(u, "select * from my_anonymous_activity()");
  const started = (await as(eve, "select create_anonymous_thread('eve started') id"))[0].id as string;
  await as(ben, "select add_anonymous_comment($1, 'ben says')", [started]);
  await as(eve, "select add_anonymous_comment($1, 'eve replies')", [started]);
  await as(ana, "select add_anonymous_comment($1, 'ana says')", [started]);
  const here = async (u: string) =>
    (await mine(u)).filter((r) => r.thread_id === started).map((r) => `${r.kind}:${r.body}`).sort();

  // Each student sees exactly their own entries, in the discussion they share.
  assert.deepEqual(await here(eve), ["comment:eve replies", "thread:eve started"]);
  assert.deepEqual(await here(ben), ["comment:ben says"]);
  assert.deepEqual(await here(ana), ["comment:ana says"]);
  const benRow = (await mine(ben)).find((r) => r.thread_id === started)!;
  assert.equal(benRow.thread_body, "eve started", "context is the public thread text");

  // Newest first, and nothing from other people or other campuses.
  const eveRows = await mine(eve);
  const times = eveRows.map((r) => new Date(r.created_at).getTime());
  assert.deepEqual(times, [...times].sort((a, b) => b - a));
  assert.deepEqual(await mine(out), []);

  // Only the minimum fields: no account id, alias number or email.
  assert.deepEqual(Object.keys(benRow).sort(),
    ["body", "created_at", "id", "kind", "lang", "sticker", "thread_body", "thread_id", "version"]);
  assert.ok(!JSON.stringify(eveRows).includes(ben) && !JSON.stringify(eveRows).includes(ana));

  // No way to ask about someone else: the function has no parameters at all.
  await assert.rejects(as(ana, "select * from my_anonymous_activity($1)", [eve]), { code: "42883" });
  await assert.rejects(as(ana, "select * from my_anonymous_activity(user_id => $1)", [eve]), { code: "42883" });

  // Signed-out callers fail, whatever the role.
  await denied(as(null, "select * from my_anonymous_activity()", [], "anon"));
  await denied(as(null, "select * from my_anonymous_activity()"));
  await denied(as(null, "select * from my_anonymous_activity()", [], "service_role"));

  // The mapping stays closed: no direct reads, and no view exposes it.
  for (const role of ["anon", "authenticated"]) {
    await denied(as(ana, "select * from private.anonymous_participants", [], role));
  }
  const views = await db.query<Row>("select viewname from pg_views where definition ilike '%anonymous_participants%'");
  assert.equal(views.rows.length, 0);

  // Fixed search path, security definer, executable by signed-in students only.
  const fn = (await db.query<Row>(`select prosecdef, proconfig::text cfg, proacl::text acl,
      has_function_privilege('anon', oid, 'execute') anon_ok,
      has_function_privilege('authenticated', oid, 'execute') auth_ok,
      has_function_privilege('service_role', oid, 'execute') service_ok
    from pg_proc where proname = 'my_anonymous_activity'`)).rows;
  assert.equal(fn.length, 1);
  assert.equal(fn[0].prosecdef, true);
  assert.match(fn[0].cfg, /search_path=\\?"\\?"/);
  assert.equal(fn[0].anon_ok, false);
  assert.equal(fn[0].auth_ok, true);
  assert.equal(fn[0].service_ok, false);
  assert.ok(!/(^\{|,)=/.test(fn[0].acl), `no public grant: ${fn[0].acl}`);

  // Public responses gain no identity-mapping fields.
  for (const t of ["anonymous_threads", "anonymous_comments", "anonymous_feed"]) {
    const cols = (await db.query<Row>(`select column_name c from information_schema.columns
      where table_schema = 'public' and table_name = '${t}'`)).rows.map((r) => r.c);
    assert.ok(!cols.some((c) => /user|author|sender|account|email/.test(c)), `${t}: ${cols.join()}`);
  }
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

// Alias chats
const student = async (n: string, name: string) => {
  const u = `00000000-0000-4000-8000-0000000000${n}`;
  await db.query("insert into auth.users values ($1, $2)", [u, { display_name: name }]);
  return u;
};
const anonThread = async (u: string, body: string) =>
  (await as(u, "select create_anonymous_thread($1) id", [body]))[0].id as string;
const chats = (u: string) => as(u, "select * from my_alias_chats()");
const ask = (u: string, thread: string, alias: number) =>
  as(u, "select request_alias_chat($1, $2)", [thread, alias]);
const answer = (u: string, chat: string, yes: boolean) =>
  as(u, "select answer_alias_chat($1, $2)", [chat, yes]);
const say = (u: string, chat: string, body: string) =>
  as(u, "select send_alias_message($1, $2)", [chat, body]);
const close = (u: string, chat: string) => as(u, "select ask_close_friend($1)", [chat]);
const notices = (u: string) => as(u, "select * from notifications order by created_at");
const kinds = async (u: string) => (await notices(u)).map((n) => n.kind).sort();
const friendRows = async (u: string) => (await as(u, "select * from friend_requests")).length;

test("alias chat: names stay hidden until both ask to be close friends", async () => {
  const [gus, hal, ivy] = [await student("b1", "Gus"), await student("b2", "Hal"), await student("b3", "Ivy")];
  const nobodyNamed = async () => {
    const seen = JSON.stringify([await chats(gus), await chats(hal), await notices(gus), await notices(hal)]
      .flat().map((r) => ({ ...r, user_id: "" })));
    assert.ok(!seen.match(new RegExp(`${gus}|${hal}|Gus|Hal`)), seen);
    assert.deepEqual([await friendRows(gus), await friendRows(hal)], [0, 0]);
  };

  // Hal never commented, so he gets an alias by asking. Repeating is harmless.
  const t = await anonThread(gus, "I love books. " + "x".repeat(200));
  await ask(hal, t, 0);
  await ask(hal, t, 0);
  const [incoming, ...more] = await chats(gus);
  assert.equal(more.length, 0);
  assert.deepEqual([incoming.status, incoming.alias_no, incoming.my_alias_no], ["incoming", 1, 0]);
  assert.ok(incoming.thread_start.startsWith("I love books.") && incoming.thread_start.length === 120);
  assert.equal((await chats(hal))[0].status, "outgoing");
  assert.deepEqual(await kinds(gus), ["alias_request"]);
  assert.deepEqual(await chats(ivy), []);
  await nobodyNamed();

  // No chatting before it is accepted, and only the student who was asked answers.
  const c = incoming.id;
  await denied(say(hal, c, "early"));
  await denied(answer(hal, c, true));
  await denied(answer(ivy, c, true));
  await denied(as(gus, "select cancel_alias_chat($1)", [c]));
  await answer(gus, c, true);
  await denied(answer(gus, c, false));
  assert.deepEqual([(await chats(gus))[0].status, (await chats(hal))[0].status], ["open", "open"]);
  assert.deepEqual([await kinds(gus), await kinds(hal)], [[], ["alias_accepted"]]);

  await say(hal, c, "hello");
  await say(hal, c, "again");
  await say(gus, c, "hi");
  const read = (u: string) => as(u, "select * from alias_chat_messages($1)", [c]);
  assert.deepEqual((await read(gus)).map((m) => [m.body, m.mine]),
    [["hello", false], ["again", false], ["hi", true]]);
  assert.deepEqual(Object.keys((await read(gus))[0]).sort(), ["body", "created_at", "id", "mine", "photos", "reply_to", "voice"]);
  assert.deepEqual(await kinds(gus), ["alias_message"], "one notification per chat");
  await denied(read(ivy));
  await denied(say(ivy, c, "intruder"));
  await denied(close(ivy, c));
  await nobodyNamed();

  // One side asking, twice, or being told "not now", reveals nothing.
  await close(hal, c);
  await close(hal, c);
  assert.equal((await chats(gus))[0].close, "asked_by_them");
  await nobodyNamed();
  await as(gus, "select dismiss_close_friend($1)", [c]);
  assert.deepEqual([(await chats(gus))[0].close, (await chats(hal))[0].close], ["none", "asked_by_me"]);
  await close(hal, c);
  assert.equal((await chats(gus))[0].close, "none", "asking again does not nag");
  await nobodyNamed();

  // Gus agrees after all: now both see who the other is.
  await close(gus, c);
  assert.deepEqual([(await chats(gus))[0].friend_name, (await chats(hal))[0].friend_name], ["Hal", "Gus"]);
  assert.deepEqual([await friendRows(gus), await friendRows(hal)], [1, 1]);
  assert.ok((await kinds(hal)).includes("friend_accepted"));
  assert.ok(!(await kinds(gus)).includes("friend_request"));
});

test("alias chat: asking each other opens it, and ending it is final", async () => {
  const [jo, kai] = [await student("b4", "Jo"), await student("b5", "Kai")];
  const t = await anonThread(jo, "mutual");
  await ask(kai, t, 0);
  // Even after saying no, asking back means yes.
  await answer(jo, (await chats(jo))[0].id, false);
  await ask(jo, t, 1);
  const [chat, ...more] = await chats(jo);
  assert.deepEqual([chat.status, more.length, (await chats(kai)).length], ["open", 0, 1]);
  await ask(jo, t, 1);
  assert.equal((await chats(kai)).length, 1);

  await as(jo, "select end_alias_chat($1)", [chat.id]);
  assert.deepEqual([(await chats(jo)).length, (await chats(kai))[0].status], [0, "ended"]);
  await denied(say(kai, chat.id, "wait"));
  await denied(close(kai, chat.id));
  await denied(as(jo, "select * from alias_chat_messages($1)", [chat.id]));
  await ask(kai, t, 0);
  assert.equal((await chats(jo)).length, 0);
});

test("alias chat: a block by name changes nothing that already arrived", async () => {
  for (const [n, blockerIsAsked] of [["7", true], ["8", false]] as const) {
    const [ned, ora] = [await student(`${n}1`, "Ned"), await student(`${n}2`, "Ora")];
    const [by, who] = blockerIsAsked ? [ned, ora] : [ora, ned];
    const block = () => as(by, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [by, who]);
    const unblock = () => as(by, "delete from blocks where blocker_id = $1", [by]);

    // A chat request.
    const waiting = await anonThread(ned, "ned one");
    await ask(ora, waiting, 0);
    assert.deepEqual(await kinds(ned), ["alias_request"]);
    const before = [await chats(ned), await notices(ned), await chats(ora)];
    await block();
    assert.deepEqual([await chats(ned), await notices(ned), await chats(ora)], before);

    // It can still be answered. A close friend request, in the open chat.
    const chat = (await chats(ned))[0].id;
    await answer(ned, chat, true);
    await unblock();
    await close(ora, chat);
    assert.deepEqual(await kinds(ned), ["alias_close"]);
    await block();
    assert.deepEqual([await kinds(ned), (await chats(ned))[0].close], [["alias_close"], "asked_by_them"]);
    await say(ora, chat, "hello");
    await say(ned, chat, "hi");
    assert.equal((await as(ned, "select * from alias_chat_messages($1)", [chat])).length, 2);
    assert.deepEqual((await kinds(ned)).sort(), ["alias_close", "alias_message"]);
    assert.ok((await kinds(ora)).includes("alias_message"));
    assert.ok((await notices(ned)).every((r) => r.actor_id === null));
  }
});

test("alias chat: refusals and blocks give nothing away", async () => {
  const [kim, leo] = [await student("a1", "Kim"), await student("a2", "Leo")];
  const block = (by: string, who: string) =>
    as(by, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [by, who]);
  const t = await anonThread(kim, "kim one");
  const view = async (u: string) => { const { id, thread_id, thread_start, created_at, ...r } = (await chats(u))[0]; return r; };
  await ask(leo, t, 0);
  const unanswered = await view(leo);
  await answer(kim, (await chats(kim))[0].id, false);
  assert.deepEqual(await view(leo), unanswered, "a refusal looks unanswered");
  await as(leo, "select cancel_alias_chat($1)", [(await chats(leo))[0].id]);
  assert.equal((await chats(leo)).length, 0);
  await ask(leo, t, 0);
  assert.deepEqual([(await chats(kim)).length, await kinds(kim)], [0, []], "does not reach someone who said no");

  // An open chat survives a block by name, but cannot become a friendship.
  const open = await anonThread(kim, "kim open");
  await ask(leo, open, 0);
  const c = (await chats(kim))[0].id;
  await answer(kim, c, true);
  await block(kim, leo);
  await say(leo, c, "still here");
  assert.equal((await as(kim, "select * from alias_chat_messages($1)", [c])).length, 1);
  await close(leo, c);
  assert.equal((await chats(kim)).find((r) => r.id === c)!.close, "none");
  await close(kim, c);
  for (const u of [kim, leo]) {
    assert.equal((await chats(u)).find((r) => r.id === c)!.close, "asked_by_me");
    assert.equal((await as(u, "select * from friend_requests")).length, 0);
  }

  // A new request between them looks normal and never arrives, either way.
  const blocked = await anonThread(kim, "kim two");
  await ask(leo, blocked, 0);
  assert.equal((await chats(leo)).find((r) => r.thread_id === blocked)!.status, "outgoing");
  assert.ok(!(await chats(kim)).some((r) => r.thread_id === blocked));
  assert.ok(!(await kinds(kim)).includes("alias_request"));
  await ask(kim, blocked, 1);
  assert.equal((await chats(kim)).find((r) => r.thread_id === blocked)!.status, "outgoing");

  // Lifting the block does not bring them back. Asking again does.
  await as(kim, "delete from blocks where blocker_id = $1", [kim]);
  for (const u of [kim, leo]) {
    assert.deepEqual((await chats(u)).filter((r) => r.thread_id === blocked).map((r) => r.status), ["outgoing"]);
  }
  await as(leo, "select cancel_alias_chat($1)", [(await chats(leo)).find((r) => r.thread_id === blocked)!.id]);
  await ask(leo, blocked, 0);
  assert.ok((await chats(kim)).some((r) => r.thread_id === blocked && r.status !== "outgoing"));

  // Yourself, a missing alias, another campus, signed out, and the tables.
  await denied(ask(kim, t, 0));
  await denied(ask(leo, t, 99));
  await denied(ask(out, t, 0));
  for (const call of ["my_alias_chats()", `request_alias_chat('${t}', 0)`, `alias_chat_messages('${c}')`]) {
    await denied(as(null, `select * from ${call}`, [], "anon"));
  }
  for (const table of ["alias_chats", "alias_messages", "close_friend_asks"]) {
    await denied(as(leo, `select * from private.${table}`));
  }
  await denied(as(leo, "select private.open_alias_chat($1)", [c]));
  await denied(as(leo, "select private.my_alias_chat($1)", [c]));
  await denied(as(leo, "insert into notifications (user_id, kind) values ($1, 'alias_request')", [kim]));

  await owner("update profiles set suspended_at = now() where id = $1", [leo]);
  await denied(say(leo, c, "suspended"));
});

test("close friends are told about named posts, never anonymous ones", async () => {
  const [mia, noa, oz] = [await student("a3", "Mia"), await student("a4", "Noa"), await student("a5", "Oz")];
  const request = (await as(mia, "select send_friend_request($1) id", [noa]))[0].id;
  await post(mia, "before friendship");
  await as(noa, "select accept_friend_request($1)", [request]);
  await as(mia, "select send_friend_request($1)", [oz]); // not accepted
  await post(noa, "a named post");
  await post(mia, "mia's named post");
  await anonThread(noa, "a secret");
  assert.equal((await kinds(mia)).filter((k) => k === "friend_post").length, 1);
  assert.equal((await kinds(noa)).filter((k) => k === "friend_post").length, 1);
  assert.ok(!(await kinds(oz)).includes("friend_post"));
});

test("only what is meant to be live is announced", async () => {
  const rows = await db.query<Row>(
    "select schemaname || '.' || tablename t from pg_publication_tables where pubname = 'supabase_realtime' order by 1");
  assert.deepEqual(rows.rows.map((r) => r.t), ["public.anonymous_comments", "public.anonymous_threads",
    "public.chat_states", "public.group_chat_states",
    "public.messages", "public.notifications", "public.post_comments", "public.posts"]);
  // The announced anonymous rows must never carry an account.
  const columns = await db.query<Row>(
    "select column_name c from information_schema.columns where table_name in ('anonymous_threads', 'anonymous_comments')");
  assert.ok(!columns.rows.some((r) => /user|author|owner/.test(r.c)));
});

const endpoint = (n: string) => `https://web.push.apple.com/${n}`;
const saveDevice = (user: string | null, url: string, role = "authenticated") => as(user,
  "select save_push_subscription($1, $2, $3)", [url, "B".repeat(87), "a".repeat(22)], role);
const [pia, pol, pam] = [1, 2, 3].map((n) => `00000000-0000-4000-9000-00000000000${n}`);
const calls = async () => {
  const rows = (await db.query<Row>("select body->>'job' job from net.calls")).rows.map((r) => r.job as string);
  await db.exec("delete from net.calls");
  return rows;
};
const claim = async (job: string) => (await server("select claim_push_job($1) j", [job]))[0].j;

test("phone notifications: one job per event, without names or content", async () => {
  for (const [u, name] of [[pia, "Pia"], [pol, "Pol"], [pam, "Pam"]]) {
    await db.query("insert into auth.users values ($1, $2)", [u, { display_name: name, preferred_language: "ar" }]);
  }
  await db.exec("update private.push_config set function_url = 'https://example.invalid/push'");
  await server("select store_push_keys('pub', 'priv')");
  await server("select store_push_keys('other', 'other')");
  assert.equal((await as(pia, "select push_public_key() k"))[0].k, "pub");

  const p = await post(pia, "post for push");
  await as(pol, "insert into post_comments (post_id, body) values ($1, 'before')", [p]);
  assert.deepEqual(await calls(), [], "no device, no call");

  await saveDevice(pia, endpoint("pia-1"));
  await vote(pol, "post", p, 1);
  assert.deepEqual(await calls(), [], "likes stay in the app");
  await as(pol, "insert into post_comments (post_id, body) values ($1, 'secret words')", [p]);
  const [job, ...more] = await calls();
  assert.equal(more.length, 0);
  const data = await claim(job);
  assert.equal(data.kind, "comment");
  assert.equal(data.lang, "ar");
  // The id leads its owner, and nobody else, to the comment.
  const find = (u: string) => as(u, "select kind, post_id from notifications where id = $1", [data.id]);
  assert.deepEqual(await find(pia), [{ kind: "comment", post_id: p }]);
  assert.deepEqual(await find(pol), []);
  const unread = async () => (await as(pia, "select id from notifications where read_at is null")).map((r) => r.id);
  const before = await unread();
  await as(pol, "select mark_notification_read($1)", [data.id]);
  assert.deepEqual(await unread(), before, "not by someone else");
  await as(pia, "select mark_notification_read($1)", [data.id]);
  assert.deepEqual(await unread(), before.filter((x) => x !== data.id), "only the one tapped");
  assert.ok(before.length > 1);
  await denied(as(null, "select mark_notification_read($1)", [data.id], "anon"));
  assert.deepEqual(data.subscriptions.map((s: Row) => s.endpoint), [endpoint("pia-1")]);
  assert.ok(!/secret words|Pol|Pia/.test(JSON.stringify(data)) && !JSON.stringify(data).includes(pol));
  assert.equal(await claim(job), null, "a job works once");
  assert.equal(await claim(id(9)), null);
});

test("phone notifications: anonymous answers, and at most one a minute in a steady conversation", async () => {
  const t = (await as(pia, "select create_anonymous_thread('busy') id"))[0].id;
  const say = () => as(pol, "select add_anonymous_comment($1, 'secret words')", [t]);
  // Moves this conversation's history back in time.
  const wait = (seconds: number) => owner(`update notifications set created_at = created_at - interval '${seconds} seconds',
    pushed_at = pushed_at - interval '${seconds} seconds' where thread_id = $1`, [t]);
  await calls();
  await say();
  const data = await claim((await calls())[0]);
  assert.equal(data.kind, "anonymous_comment");
  assert.ok(!JSON.stringify(data).includes(pol) && !JSON.stringify(data).includes(t) && !/secret/.test(JSON.stringify(data)));

  // An answer every 40 seconds: the second is quiet, the third is not.
  const sent: number[] = [];
  for (let i = 0; i < 4; i++) {
    await db.exec("alter table notifications disable trigger push_due; alter table notifications disable trigger push");
    await wait(40);
    await db.exec("alter table notifications enable trigger push_due; alter table notifications enable trigger push");
    await say();
    sent.push((await calls()).length);
  }
  assert.deepEqual(sent, [0, 1, 0, 1]);
  await as(pia, "select mark_notifications_read()");
  assert.deepEqual(await calls(), [], "reading sends nothing");
  await say();
  assert.equal((await calls()).length, 1, "after reading, the next answer counts as new");
});

test("phone notifications: a device stops when its sign-in ends", async () => {
  const [quin, rae] = [await student("e1", "Quin"), await student("e2", "Rae")];
  const p = await post(quin, "post for sessions");
  const devices = async () => (await db.query<Row>(
    "select endpoint e from private.push_subscriptions where user_id = $1", [quin])).rows.map((r) => r.e);
  const reached = async () => {
    await calls();
    await as(rae, "insert into post_comments (post_id, body) values ($1, 'x')", [p]);
    const jobs = await calls();
    return jobs.length ? (await claim(jobs[0])).subscriptions.map((s: Row) => s.endpoint) : [];
  };
  const here = endpoint("quin");
  await saveDevice(quin, here);
  assert.deepEqual(await reached(), [here]);

  // Signed out elsewhere, or by the server, without the app saying anything.
  await db.query("delete from auth.sessions where id = $1", [quin]);
  assert.deepEqual([await reached(), await devices()], [[], []]);
  await denied(saveDevice(quin, here));

  await db.query("insert into auth.sessions values ($1, $1)", [quin]);
  await saveDevice(quin, here);
  assert.deepEqual(await reached(), [here]);
  await db.query("update auth.sessions set not_after = now() - interval '1 minute' where id = $1", [quin]);
  assert.deepEqual([await reached(), await devices()], [[], []]);

  // Registered before devices followed sessions.
  await db.query("update auth.sessions set not_after = null where id = $1", [quin]);
  await saveDevice(quin, here);
  await db.query("update private.push_subscriptions set session_id = null where user_id = $1", [quin]);
  assert.deepEqual([await reached(), await devices()], [[], []]);
});

test("phone notifications: a failing sender never stops a message", async () => {
  const p = await post(pia, "post while push is broken");
  await db.exec("alter function net.http_post(text, jsonb) rename to broken");
  await as(pol, "insert into post_comments (post_id, body) values ($1, 'still saved')", [p]);
  await db.exec("alter function net.broken(text, jsonb) rename to http_post");
  assert.equal((await as(pia, "select 1 from post_comments where body = 'still saved'")).length, 1);
  assert.equal((await as(pia, "select 1 from notifications where post_id = $1", [p])).length, 1);
});

test("phone notifications: devices belong to whoever is signed in", async () => {
  await saveDevice(pam, endpoint("shared"));
  await saveDevice(pol, endpoint("shared"));
  const owners = async (n: string) => (await db.query<Row>(
    "select user_id u from private.push_subscriptions where endpoint = $1", [endpoint(n)])).rows.map((r) => r.u);
  assert.deepEqual(await owners("shared"), [pol]);
  await as(pam, "select remove_push_subscription($1)", [endpoint("shared")]);
  assert.deepEqual(await owners("shared"), [pol], "only the owner removes it");
  await as(pol, "select remove_push_subscription($1)", [endpoint("shared")]);
  assert.deepEqual(await owners("shared"), []);

  for (let i = 0; i < 12; i++) await saveDevice(pam, endpoint(`pam-${i}`));
  const count = await db.query<Row>("select count(*)::int n from private.push_subscriptions where user_id = $1", [pam]);
  assert.equal(count.rows[0].n, 10);
  await db.query("delete from private.push_subscriptions where user_id = $1", [pam]);

  for (const bad of ["http://web.push.apple.com/x", "https://example.com/x", "https://web.push.apple.com.example.com/x",
    "https://169.254.169.254/x", "https://web.push.apple.com@example.com/x", "https://push.apple.com:81/x"]) {
    await denied(saveDevice(pam, bad), "23514");
  }
  await denied(saveDevice(null, endpoint("x"), "anon"));
  await denied(as(pam, "select * from private.push_subscriptions"));
  await denied(as(pam, "select * from private.push_config"));
  for (const call of ["claim_push_job(gen_random_uuid())", "store_push_keys('a', 'b')", "drop_push_subscription(gen_random_uuid())"]) {
    await denied(as(pam, `select ${call}`));
    await denied(as(null, `select ${call}`, [], "anon"));
  }
});

test("votes: one per student, private, and only on what they can see", async () => {
  const people = [21, 22, 23, 24].map((n) => `00000000-0000-4000-8000-0000000000${n}`);
  const [uma, vic, wen, far] = people;
  for (const [i, u] of people.entries()) {
    await db.query("insert into auth.users values ($1, $2)", [u, { display_name: `Voter ${i}`, preferred_language: "en" }]);
  }
  await db.query("update profiles set campus_id = (select id from campuses where code='OTHER') where id = $1", [far]);
  const p = await post(uma, "vote on me");
  const c = (await as(vic, "insert into post_comments (post_id, body) values ($1, 'c') returning id", [p]))[0].id;
  const nested = (await as(uma, "insert into post_comments (post_id, parent_id, body) values ($1, $2, 'n') returning id", [p, c]))[0].id;
  const t = (await as(uma, "select create_anonymous_thread('secret') id"))[0].id;
  const a = (await as(vic, "select add_anonymous_comment($1, 'a') id", [t]))[0].id;
  const items = [["post", p, "post_feed"], ["comment", c, "comment_feed"], ["comment", nested, "comment_feed"],
    ["anonymous_thread", t, "anonymous_feed"], ["anonymous_comment", a, "anonymous_comment_feed"]];
  await owner("delete from notifications");

  for (const [type, item, view] of items) {
    const seen = async (u: string) => {
      const [r] = await as(u, `select score, my_vote from ${view} where id = $1`, [item]);
      return [r.score, r.my_vote];
    };
    await vote(vic, type, item, 1);
    await vote(vic, type, item, 1); // a repeated request changes nothing
    assert.deepEqual(await seen(vic), [1, 1], type);
    await vote(wen, type, item, -1);
    assert.deepEqual(await seen(wen), [0, -1], type);
    await vote(vic, type, item, -1); // switching moves the score by two
    assert.deepEqual(await seen(vic), [-2, -1], type);
    await vote(vic, type, item, 0);
    await vote(vic, type, item, 0);
    assert.deepEqual(await seen(vic), [-1, 0], type);
    assert.deepEqual(await seen(uma), [-1, 0], "one student's vote is never shown as another's");
    await denied(vote(far, type, item, 1));
    await denied(vote(null, type, item, 1, "anon"));
    await denied(vote(null, type, item, 1));
    await denied(vote(wen, type, item, 5), "22023");
    await denied(vote(wen, type, item, null), "22023");
  }
  assert.equal((await owner("select 1 from notifications")).length, 0, "nothing left after the votes were taken back");
  await vote(vic, "anonymous_thread", t, 1);
  await vote(vic, "anonymous_comment", a, 1);
  assert.equal((await owner("select 1 from notifications")).length, 0, "anonymous votes never notify");
  await denied(vote(wen, "message", p, 1));
  await denied(vote(wen, "post", c, 1));

  // Nobody can list voters, set a score or use the old likes.
  await denied(as(wen, "select * from private.votes"));
  await denied(as(uma, "update posts set score = 99 where id = $1", [p]));
  await denied(as(uma, "insert into posts (body, score) values ('x', 99)"));
  await denied(as(vic, "insert into post_likes (post_id) values ($1)", [p]));

  // Blocking works both ways; being suspended stops voting.
  await as(uma, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [uma, wen]);
  await denied(vote(wen, "post", p, 1));
  await denied(vote(wen, "comment", c, 1));
  await as(uma, "delete from blocks");
  await owner("update profiles set suspended_at = now() where id = $1", [wen]);
  await denied(vote(wen, "post", p, 1));

  // A deleted account takes its votes along; a deleted item leaves none behind.
  await vote(vic, "post", p, 1);
  assert.equal((await as(uma, "select score from posts where id = $1", [p]))[0].score, 0);
  await db.query("delete from auth.users where id = $1", [wen]);
  assert.equal((await as(uma, "select score from posts where id = $1", [p]))[0].score, 1);
  await remove(uma, "post", p);
  const left = await db.query("select 1 from private.votes where content_id = any($1)", [[p, c, nested]]);
  assert.equal(left.rows.length, 0);

  // Voting does not count as editing.
  assert.equal((await as(vic, "select version from anonymous_threads where id = $1", [t]))[0].version, 1);
});

test("votes: at most sixty changes in a minute, even on one item", async () => {
  const [zoe, yan] = [await student("25", "Zoe"), await student("26", "Yan")];
  const [p, other] = [await post(yan, "switch on me"), await post(yan, "another")];
  const inbox = async () => (await notices(yan)).length;
  // Up, down, up, down: thirty returns to an upvote, then no more.
  for (let i = 0; i < 60; i++) {
    await vote(zoe, "post", p, i % 2 ? -1 : 1);
    await vote(zoe, "post", p, i % 2 ? -1 : 1); // repeats are free
    assert.ok(await inbox() <= 1);
  }
  await denied(vote(zoe, "post", p, 1), "P0429");
  await denied(vote(zoe, "post", p, 0), "P0429");
  await denied(vote(zoe, "post", other, 1), "P0429");
  await vote(zoe, "post", p, -1);
  assert.equal((await as(yan, "select score from posts where id = $1", [p]))[0].score, -1);
  assert.equal(await inbox(), 0, "a refused vote notifies nobody");
  await vote(yan, "post", p, 1); // others are not affected

  await db.query("update private.vote_actions set acted_at = acted_at - interval '61 seconds' where user_id = $1", [zoe]);
  await vote(zoe, "post", p, 1);
  const kept = await db.query("select 1 from private.vote_actions where user_id = $1", [zoe]);
  assert.equal(kept.rows.length, 1, "old entries are removed");
  await denied(as(zoe, "select * from private.vote_actions"));
});

test("likes from before the change become upvotes", async () => {
  const old = new PGlite();
  await old.exec(supabase);
  for (const sql of migrations.slice(0, 7)) await old.exec(sql);
  await old.query("insert into auth.users values ($1, '{\"display_name\":\"Ana\"}'), ($2, '{\"display_name\":\"Ben\"}')", [ana, ben]);
  await old.exec(`insert into posts (author_id, campus_id, body) select id, campus_id, 'old' from profiles where id = '${ana}';
    insert into post_likes (post_id, user_id) select posts.id, profiles.id from posts, profiles;`);
  await old.exec(migrations[7]);
  assert.equal((await old.query<Row>("select score from posts")).rows[0].score, 2);
  assert.equal((await old.query("select 1 from notifications")).rows.length, 0);
});

test("photos follow their item and never say who uploaded them", async () => {
  const people = [31, 32, 33].map((n) => `00000000-0000-4000-8000-0000000000${n}`);
  const [kim, lee, far] = people;
  for (const [i, u] of people.entries()) {
    await db.query("insert into auth.users values ($1, $2)", [u, { display_name: `Photo ${i}`, preferred_language: "en" }]);
  }
  await db.query("update profiles set campus_id = (select id from campuses where code='OTHER') where id = $1", [far]);
  const upload = async (user: string) => {
    const id = (await server("select claim_photo_upload($1, 800, 600) id", [user]))[0].id as string;
    await server("insert into storage.objects (bucket_id, name, metadata) values ('photos', $1, '{\"size\": 1000}')", [`${id}.jpg`]);
    return id;
  };
  const opens = async (user: string | null, id: string, role = "authenticated") =>
    (await as(user, "select 1 from storage.objects where name = $1", [`${id}.jpg`], role)).length === 1;

  // Unused photos can be opened by nobody, not even the uploader.
  const [p1, p2, c1, t1, a1, spare] = [await upload(kim), await upload(kim), await upload(lee), await upload(kim), await upload(lee), await upload(kim)];
  assert.equal(await opens(kim, p1), false);

  const p = (await as(kim, "select create_post('with photos', $1) id", [[p2, p1]]))[0].id;
  const c = (await as(lee, "select add_comment($1, 'c', null, $2) id", [p, [c1]]))[0].id;
  const t = (await as(kim, "select create_anonymous_thread('secret', $1) id", [[t1]]))[0].id;
  const a = (await as(lee, "select add_anonymous_comment($1, 'a', null, $2) id", [t, [a1]]))[0].id;
  const seen = async (u: string, view: string, id: string) => (await as(u, `select * from ${view} where id = $1`, [id]))[0];
  assert.deepEqual((await seen(lee, "post_feed", p)).photos.map((x: Row) => x.id), [p2, p1], "in the chosen order");
  for (const [view, item, photo] of [["comment_feed", c, c1], ["anonymous_feed", t, t1], ["anonymous_comment_feed", a, a1]]) {
    assert.deepEqual((await seen(kim, view, item)).photos, [{ id: photo, width: 800, height: 600 }], view);
  }
  for (const photo of [p1, p2, c1, t1, a1]) {
    assert.ok(await opens(kim, photo) && await opens(lee, photo));
    assert.equal(await opens(far, photo), false, "another campus");
    await assert.doesNotReject(async () => assert.equal(await opens(null, photo), false));
  }

  // Nothing readable links a photo to a person.
  const row = JSON.stringify([await seen(lee, "anonymous_feed", t), await seen(lee, "anonymous_comment_feed", a),
    await as(lee, "select * from photos")]);
  for (const secret of [kim, "Photo 0"]) assert.ok(!row.includes(secret));
  await denied(as(kim, "select * from private.photo_uploads"));

  // Only your own, once, recent, at most four, and never written directly.
  const theirs = await upload(lee);
  for (const list of [[theirs], [p1], [spare, spare], [id(9)]]) {
    await denied(as(kim, "select create_post('no', $1)", [list]), "P0410");
  }
  await denied(as(kim, "select create_post('no', $1)", [[spare, p1, p2, t1, c1]]), "22023");
  assert.equal((await as(kim, "select 1 from posts where body = 'no'")).length, 0, "a refused photo leaves no post");
  await db.query("update private.photo_uploads set created_at = now() - interval '51 minutes' where id = $1", [theirs]);
  await denied(as(lee, "select create_post('late', $1)", [[theirs]]), "P0410");
  await denied(as(kim, "insert into photos (id, content_type, content_id, position, width, height) values ($1, 'post', $2, 3, 1, 1)", [spare, p]));
  await denied(as(kim, "select private.attach_photos('post', $1, $2)", [p, [spare]]));
  await denied(as(kim, "select claim_photo_upload($1, 1, 1)", [kim]));
  await denied(as(kim, "select leftover_photos()"));

  // The new ways to write keep the old rules.
  await denied(as(far, "select add_comment($1, 'hi')", [p]));
  await denied(as(null, "select create_post('hi')"));
  await denied(as(null, "select create_post('hi')", [], "anon"));
  await denied(as(kim, "select create_post('  ')"), "23514");

  // Blocking hides photos with the post, but not in anonymous discussions.
  await as(kim, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [kim, lee]);
  assert.equal(await opens(lee, p1), false);
  assert.equal(await opens(lee, t1), true);
  await denied(as(lee, "select add_comment($1, 'hi')", [p]));
  await as(kim, "delete from blocks");

  // Clean-up: unused and deleted ones, but nothing new and nothing in use.
  const leftovers = async () => (await server("select leftover_photos() n")).map((r) => r.n).sort();
  assert.deepEqual(await leftovers(), []);
  await server("update storage.objects set created_at = now() - interval '2 hours'");
  assert.deepEqual(await leftovers(), [`${spare}.jpg`, `${theirs}.jpg`].sort());
  await db.exec("begin; delete from net.calls; update private.push_config set function_url = 'https://x.test/functions/v1/push'");
  await db.exec("select private.sweep_photos()");
  assert.deepEqual((await db.query<Row>("select url from net.calls")).rows, [{ url: "https://x.test/functions/v1/photos?sweep=1" }]);
  await db.exec("rollback");
  await remove(kim, "post", p);
  assert.equal(await opens(kim, p1), false, "deleted with its post, at once");
  assert.deepEqual(await leftovers(), [spare, theirs, p1, p2, c1].map((x) => `${x}.jpg`).sort());

  // A deleted account's anonymous photos stay with the discussion, linked to nobody.
  await db.query("delete from auth.users where id = $1", [lee]);
  assert.equal(await opens(kim, a1), true);
  assert.equal((await db.query("select 1 from private.photo_uploads where user_id = $1", [lee])).rows.length, 0);
});

test("photos need no words, and nothing at all is refused", async () => {
  const [gil, hana] = ["00000000-0000-4000-8000-000000000036", "00000000-0000-4000-8000-000000000037"];
  for (const u of [gil, hana]) {
    await db.query("insert into auth.users values ($1, $2)", [u, { display_name: "Photo only", preferred_language: "en" }]);
  }
  const upload = async (user: string) =>
    (await server("select claim_photo_upload($1, 800, 600) id", [user]))[0].id as string;
  const box = (await as(hana, "select create_post('box') id"))[0].id;
  const room = (await as(hana, "select create_anonymous_thread('room') id"))[0].id;
  const ways = [
    ["post", "post_feed", (b: string | null, p: string[]) => as(gil, "select create_post($1, $2) id", [b, p])],
    ["comment", "comment_feed", (b: string | null, p: string[]) => as(gil, "select add_comment($1, $2, null, $3) id", [box, b, p])],
    ["anonymous_thread", "anonymous_feed", (b: string | null, p: string[]) => as(gil, "select create_anonymous_thread($1, $2) id", [b, p])],
    ["anonymous_comment", "anonymous_comment_feed", (b: string | null, p: string[]) => as(gil, "select add_anonymous_comment($1, $2, null, $3) id", [room, b, p])],
  ] as const;
  for (const [type, view, write] of ways) {
    for (const [given, stored] of [["", ""], ["  \n ", ""], ["look", "look"]]) {
      const photo = await upload(gil);
      const item = (await write(given, [photo]))[0].id;
      const [row] = await as(hana, `select body, photos from ${view} where id = $1`, [item]);
      assert.deepEqual([row.body, row.photos.map((x: Row) => x.id)], [stored, [photo]], `${type}: ${JSON.stringify(given)}`);
      if (stored) continue;
      // Words can be added, never replaced by nothing, and it can be deleted.
      await denied(as(gil, "select edit_content($1, $2, 1, '  ')", [type, item]), "23514");
      await as(gil, "select edit_content($1, $2, 1, 'words')", [type, item]);
      await as(gil, "select delete_content($1, $2)", [type, item]);
    }
    // Refused photos and missing words leave nothing behind, and free the photo.
    const count = async () => (await as(hana, `select count(*)::int n from ${view}`))[0].n;
    const [before, spare, theirs] = [await count(), await upload(gil), await upload(hana)];
    for (const blank of ["", "  ", "\n"]) await denied(write(blank, []), "23514");
    await denied(write(null, []), "23502");
    await denied(write("", [theirs]), "P0410");
    await denied(write("", [spare, spare]), "P0410");
    assert.equal(await count(), before, type);
    const last = (await write("", [spare]))[0].id;
    await as(hana, "insert into reports (content_type, content_id, reason) values ($1, $2, 'spam')", [type, last]);
  }
  // Two in one request: the first must not change how the second is checked.
  const [one, two] = [await upload(gil), await upload(gil)];
  await as(gil, "select create_post('', $1), create_post('', $2)", [[one], [two]]);
  // Nor directly, past the functions.
  await denied(as(gil, "insert into posts (body) values ('')"), "23514");
  await denied(as(gil, "insert into post_comments (post_id, body) values ($1, '')", [box]), "23514");

  // Lists of words say what an entry without words is.
  await as(gil, "select add_anonymous_comment(p_thread => $1, p_body => '', p_sticker => 'hello')", [room]);
  const mine = await as(gil, "select kind, sticker from my_anonymous_activity() where body = ''");
  assert.deepEqual([...new Set(mine.map((r) => `${r.kind} ${r.sticker}`))].sort(), ["comment false", "comment true", "thread false"]);
  for (const call of ["private.check_complete()", "private.caption('x', '{}')"]) await denied(as(gil, `select ${call}`));
});

test("photo limits: per student and for the whole app", async () => {
  const max = "00000000-0000-4000-8000-000000000034";
  await db.query("insert into auth.users values ($1, $2)", [max, { display_name: "Max", preferred_language: "en" }]);
  const claim = () => server("select claim_photo_upload($1, 1, 1)", [max]);
  await db.query("insert into private.photo_uploads (user_id, width, height) select $1, 1, 1 from generate_series(1, 39)", [max]);
  await claim();
  await denied(claim(), "P0429");
  await db.query("delete from private.photo_uploads where user_id = $1", [max]);
  await server("insert into storage.objects (bucket_id, name, metadata) values ('photos', 'big', '{\"size\": 800000001}')");
  await denied(claim(), "P0507");
  await server("delete from storage.objects where name = 'big'");
  await db.query("update profiles set suspended_at = now() where id = $1", [max]);
  await denied(claim());
});

test("a message can answer one of the same chat, never of another", async () => {
  const [ana, ben, cat] = [await student("c1", "Ana"), await student("c2", "Ben"), await student("c3", "Cat")];
  const chatOf = async (a: string, b: string) => {
    const c = (await as(a, "select request_conversation($1) id", [b]))[0].id as string;
    await as(b, "select accept_conversation($1)", [c]);
    return c;
  };
  const [ab, ac] = [await chatOf(ana, ben), await chatOf(ana, cat)];
  const send = async (u: string, c: string, body: string, to: string | null = null) =>
    (await as(u, "insert into messages (conversation_id, body, reply_to) values ($1, $2, $3) returning id", [c, body, to]))[0].id as string;
  const first = await send(ana, ab, "first");
  const answerId = await send(ben, ab, "answer", first);
  await denied(send(cat, ac, "sneaky", first), "23503");
  await denied(send(ana, ac, "sneaky", first), "23503");
  await denied(as(ben, "update messages set reply_to = null"));
  await as(ana, "delete from messages where id = $1", [first]);
  const left = await as(ana, "select body, reply_to, conversation_id from messages where id = $1", [answerId]);
  assert.deepEqual(left, [{ body: "answer", reply_to: null, conversation_id: ab }]);

  // The same between aliases.
  const open = async (a: string, b: string) => {
    const t = await anonThread(a, "t");
    await ask(b, t, 0);
    const c = (await chats(a)).find((x) => x.thread_id === t)!.id as string;
    await answer(a, c, true);
    return c;
  };
  const [x, y] = [await open(ana, ben), await open(ana, cat)];
  const reply = async (u: string, c: string, to: string | null) =>
    (await as(u, "select send_alias_message($1, 'm', $2) id", [c, to]))[0].id as string;
  const m1 = await reply(ana, x, null);
  const m2 = await reply(ben, x, m1);
  await denied(reply(cat, y, m1), "23503");
  const seen = await as(ana, "select * from alias_chat_messages($1)", [x]);
  assert.deepEqual(seen.find((m) => m.id === m2)!.reply_to, m1);
  await denied(as(null, "select send_alias_message($1, 'm', null)", [x], "anon"));

  // Equal times keep one order.
  await db.query("update private.alias_messages set created_at = '2026-01-01' where chat_id = $1", [x]);
  assert.deepEqual((await as(ben, "select * from alias_chat_messages($1)", [x])).map((m) => m.id), [m1, m2].sort());
});

// ---------------------------------------------------------------- edit and delete

const people = async (first: number, names: string[]) => {
  const ids = names.map((_, i) => `00000000-0000-4000-8000-0000000000${first + i}`);
  for (const [i, u] of ids.entries()) {
    await db.query("insert into auth.users values ($1, $2)", [u, { display_name: names[i], preferred_language: "en" }]);
  }
  return ids;
};
const one = async (u: string, view: string, item: string) => (await as(u, `select * from ${view} where id = $1`, [item]))[0];
// One of each kind by the first student, with an answer by the second.
const conversation = async (a: string, b: string) => {
  const val = async (u: string, sql: string, params: unknown[]) => (await as(u, sql, params))[0].id as string;
  const p = await val(a, "select create_post('post') id", []);
  const c = await val(a, "select add_comment($1, 'comment') id", [p]);
  const r = await val(b, "select add_comment($1, 'reply', $2) id", [p, c]);
  const t = await val(a, "select create_anonymous_thread('thread') id", []);
  const ac = await val(a, "select add_anonymous_comment($1, 'comment') id", [t]);
  const ar = await val(b, "select add_anonymous_comment($1, 'reply', $2) id", [t, ac]);
  return { p, c, r, t, ac, ar };
};
const tables = { post: "posts", comment: "post_comments", anonymous_thread: "anonymous_threads", anonymous_comment: "anonymous_comments" } as const;
const views = { post: "post_feed", comment: "comment_feed", anonymous_thread: "anonymous_feed", anonymous_comment: "anonymous_comment_feed" } as const;

test("authors edit for five minutes, in place, and nobody else can", async () => {
  const [nia, oli] = await people(40, ["Nia", "Oli"]);
  const { p, c, r, t, ac } = await conversation(nia, oli);
  for (const [type, item] of Object.entries({ post: p, comment: c, anonymous_thread: t, anonymous_comment: ac })) {
    const table = tables[type as keyof typeof tables], view = views[type as keyof typeof views];
    const before = await one(oli, view, item);
    assert.equal(before.edited, false);
    assert.ok(before.edit_seconds > 0 && before.edit_seconds <= 300);

    await denied(edit(oli, type, item, 1, "not mine"));
    await denied(edit(null, type, item, 1, "nobody"));
    await denied(edit(null, type, item, 1, "nobody", "anon"));
    await denied(as(nia, `update ${table} set body = 'around the function' where id = $1`, [item]));
    await denied(as(nia, `delete from ${table} where id = $1`, [item]));
    await denied(edit(nia, type, item, 1, "  \n "), "23514");
    await denied(edit(nia, type, item, 1, "x".repeat(2001)), "23514");
    await edit(nia, type, item, 1, before.body);
    assert.equal((await one(oli, view, item)).edited, false, "saving the same text changes nothing");

    await edit(nia, type, item, 1, `${type} edited`);
    const after = await one(oli, view, item);
    assert.deepEqual([after.body, after.version, after.edited], [`${type} edited`, 2, true]);
    for (const same of ["created_at", "parent_id", "post_id", "thread_id", "alias_no", "score"]) {
      assert.deepEqual(after[same], before[same], same);
    }
    // Written on another device from the old text.
    await denied(edit(nia, type, item, 1, "overwrites"), "P0409");

    const age = (interval: string) => db.query(`update ${table} set created_at = now() - interval '${interval}' where id = $1`, [item]);
    await age("4 minutes 50 seconds");
    await edit(nia, type, item, 2, "just in time");
    await age("5 minutes 1 second");
    assert.equal((await one(nia, view, item)).edit_seconds, 0);
    await denied(edit(nia, type, item, 3, "too late"), "P0408");
    await denied(edit(oli, type, item, 3, "not mine"), "42501");
    assert.equal((await one(oli, view, item)).body, "just in time");
  }
  assert.equal((await one(nia, "comment_feed", r)).parent_id, c);

  // Suspended students cannot edit, but can still remove what they wrote.
  await db.query("update profiles set suspended_at = now() where id = $1", [oli]);
  await denied(edit(oli, "comment", r, 1, "no"));
  await remove(oli, "comment", r);
  await db.query("update profiles set suspended_at = null where id = $1", [oli]);
  await denied(edit(nia, "message", p, 1, "no"));
  await denied(remove(nia, "message", p));
});

test("being blocked by the post's author stops editing, not deleting", async () => {
  const [pam, quin] = await people(42, ["Pam", "Quin"]);
  const { r } = await conversation(pam, quin);
  await as(pam, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [pam, quin]);
  await denied(edit(quin, "comment", r, 1, "one more thing"));
  await remove(quin, "comment", r);
  assert.equal((await db.query("select 1 from post_comments where id = $1", [r])).rows.length, 0);
});

test("a deleted comment leaves a placeholder only while it has replies", async () => {
  const [rae, sol] = await people(44, ["Rae", "Sol"]);
  const x = await conversation(rae, sol);
  for (const [type, item, reply, box, view, feed] of [
    ["comment", x.c, x.r, x.p, "comment_feed", "post_feed"],
    ["anonymous_comment", x.ac, x.ar, x.t, "anonymous_comment_feed", "anonymous_feed"]]) {
    await vote(sol, type, item, 1);
    assert.equal(Number((await one(sol, feed, box)).comment_count), 2);
    await denied(remove(sol, type, item));
    await remove(rae, type, item);
    const left = await one(sol, view, item);
    assert.deepEqual([left.deleted, left.body, left.score, left.edited, left.photos], [true, "", 0, false, []]);
    if (type === "comment") assert.equal(left.author_name, "");
    assert.equal((await one(sol, view, reply)).parent_id, item, "the reply keeps its place");
    assert.equal(Number((await one(sol, feed, box)).comment_count), 1);
    assert.equal((await db.query("select 1 from private.votes where content_id = $1", [item])).rows.length, 0);

    // The placeholder takes no more replies, votes, edits or deletions.
    await denied(vote(sol, type, item, 1), "23503");
    await denied(edit(rae, type, item, 2, "back again"));
    await denied(remove(rae, type, item));
    await denied(type === "comment" ? as(sol, "select add_comment($1, 'hi', $2)", [box, item])
      : as(sol, "select add_anonymous_comment($1, 'hi', $2)", [box, item]), "23503");

    await remove(sol, type, reply);
    assert.equal(await one(sol, view, item), undefined, "the empty placeholder goes with its last reply");
  }
  assert.deepEqual((await as(rae, "select kind from my_anonymous_activity()")).map((r) => r.kind), ["thread"]);
});

test("deleting a comment takes its notification back", async () => {
  const [tia, uri] = await people(46, ["Tia", "Uri"]);
  const p = (await as(tia, "select create_post('hello') id"))[0].id;
  const c = (await as(uri, "select add_comment($1, 'hi') id", [p]))[0].id;
  await as(tia, "select add_comment($1, 'hi back', $2)", [p, c]);
  const notices = async () => (await as(tia, "select kind from notifications")).map((r) => r.kind);
  assert.deepEqual(await notices(), ["comment"]);
  await remove(uri, "comment", c);
  assert.deepEqual(await notices(), [], "also when a placeholder stays");
});

test("deleting a post or discussion removes the whole conversation", async () => {
  const [val, wes] = await people(48, ["Val", "Wes"]);
  const { p, c, r, t, ac, ar } = await conversation(val, wes);
  for (const [type, item] of [["post", p], ["anonymous_thread", t]]) {
    await vote(wes, type, item, 1);
    await denied(remove(wes, type, item));
    await denied(remove(null, type, item));
    await denied(remove(null, type, item, "anon"));
    await db.query(`update ${tables[type as keyof typeof tables]} set created_at = now() - interval '9 days' where id = $1`, [item]);
    await remove(val, type, item);
  }
  for (const [table, ids] of [["posts", [p]], ["post_comments", [c, r]], ["anonymous_threads", [t]], ["anonymous_comments", [ac, ar]],
    ["notifications", []]] as const) {
    assert.equal((await db.query(`select 1 from ${table} where id = any($1)`, [ids])).rows.length, 0, table);
  }
  assert.equal((await db.query("select 1 from private.votes where content_id = any($1)", [[p, t]])).rows.length, 0);
  assert.equal((await as(val, "select 1 from notifications where post_id = $1", [p])).length, 0);
});

test("a deleted discussion disappears, but private chats that came from it stay", async () => {
  const [xia, yan, zed] = await people(50, ["Xia", "Yan", "Zed"]);
  const { t, ar } = await conversation(xia, yan);
  await as(zed, "select add_anonymous_comment($1, 'me too')", [t]);
  await as(yan, "select request_alias_chat($1, 0)", [t]);
  const chat = (await as(xia, "select id from my_alias_chats()"))[0].id;
  await as(xia, "select answer_alias_chat($1, true)", [chat]);
  await as(yan, "select send_alias_message($1, 'just between us')", [chat]);
  await as(zed, "select request_alias_chat($1, 0)", [t]);

  await remove(xia, "anonymous_thread", t);
  for (const u of [xia, yan, zed]) {
    assert.equal(await one(u, "anonymous_feed", t), undefined);
    assert.equal(await one(u, "anonymous_threads", t), undefined);
    assert.equal(await one(u, "anonymous_comments", ar), undefined);
    assert.deepEqual(await as(u, "select * from my_anonymous_activity()"), []);
  }
  for (const u of [xia, yan]) {
    const [row] = await as(u, "select * from my_alias_chats()");
    assert.deepEqual([row.id, row.status, row.thread_start, row.friend_name], [chat, "open", "", null]);
    assert.equal((await as(u, "select body from alias_chat_messages($1)", [chat]))[0].body, "just between us");
  }
  assert.deepEqual(await as(zed, "select * from my_alias_chats()"), [], "an unanswered request goes too");
  await denied(as(zed, "select add_anonymous_comment($1, 'hello?')", [t]), "23503");
  await denied(as(zed, "select request_alias_chat($1, 1)", [t]), "23503");
  await denied(vote(zed, "anonymous_thread", t, 1), "23503");
  await denied(edit(xia, "anonymous_thread", t, 2, "back"));
});

test("nothing about editing or deleting tells who an anonymous author is", async () => {
  const [abe, bea] = await people(53, ["Abe", "Bea"]);
  const { t, ac, ar } = await conversation(abe, bea);
  await edit(abe, "anonymous_thread", t, 1, "changed");
  await remove(abe, "anonymous_comment", ac);
  assert.equal((await one(abe, "anonymous_feed", t)).mine, true);
  assert.equal((await one(bea, "anonymous_feed", t)).mine, false);
  const seen = JSON.stringify([await one(bea, "anonymous_feed", t), await one(bea, "anonymous_threads", t),
    await one(bea, "anonymous_comment_feed", ac), await one(bea, "anonymous_comments", ac), await one(bea, "anonymous_comments", ar)]);
  for (const secret of [abe, "Abe", "comment\""]) assert.ok(!seen.includes(secret), secret);
  await denied(as(bea, "select private.is_my_content('anonymous_thread', $1)", [t]));
  await denied(as(bea, "select private.remove_comment('anonymous_comment', $1)", [ar]));
});

// ---------------------------------------------------------------- mentions

test("mentions: found by the server, only for aliases visible in the same discussion", async () => {
  const [ada, bob, cat] = [await student("f1", "Ada"), await student("f2", "Bob"), await student("f3", "Cat")];
  const start = async (u: string) => (await as(u, "select create_anonymous_thread('m') id"))[0].id as string;
  const t = await start(ada);
  const say = async (u: string, body: string, parent: string | null = null, key: string | null = null) =>
    (await as(u, "select add_anonymous_comment($1, $2, $3, '{}', $4) id", [t, body, parent, key]))[0].id as string;
  const found = async (c: string) => (await as(cat, "select mentions m from anonymous_comment_feed where id = $1", [c]))[0].m;
  const bells = async (u: string) => (await as(u,
    "select kind, alias_no, anonymous_comment_id c from notifications where thread_id = $1 order by created_at, kind", [t]));

  // Numbers of another discussion mean nothing here.
  const other = await start(bob);
  await as(cat, "select add_anonymous_comment($1, 'x')", [other]);
  const b = await say(bob, "hi");
  assert.deepEqual(await found(await say(bob, "@USX2 @USX7 @USX1 mail@USX0 @USX0x @USX00")), [], "unknown, own, and not mentions");
  const c = await say(cat, "hello");

  // Case, punctuation, repeats, and scripts written without spaces.
  assert.deepEqual(await found(await say(cat, "你好@USX1，@usx0! @USX1")), [0, 1]);
  assert.deepEqual(await found(await say(cat, "@USX10 @USX1 @USX0")), [0, 1]);
  await owner("delete from notifications where thread_id = $1", [t]);

  // Ada wrote the discussion and Bob is answered: each hears once, about the mention.
  const m = await say(cat, "@USX0 @USX1 @USX1 look", b);
  const entry = [{ kind: "anonymous_mention", alias_no: 2, c: m }];
  assert.deepEqual([await bells(ada), await bells(bob), await bells(cat)], [entry, entry, []]);

  // Ordinary answers afterwards neither replace nor merge with it.
  await say(bob, "unrelated"); await say(cat, "unrelated");
  assert.deepEqual((await bells(ada)).map((r) => r.kind), ["anonymous_mention", "anonymous_comment"]);
  const second = await say(cat, "@USX0 again");
  assert.deepEqual((await bells(ada)).filter((r) => r.kind === "anonymous_mention").map((r) => r.c), [m, second]);
  const rows = JSON.stringify(await as(ada, "select * from notifications"));
  assert.ok(![bob, cat].some((x) => rows.includes(x)) && !rows.includes("again"), "no account, no content");

  // Blocking by name changes nothing, or it would reveal who an alias is.
  await as(ada, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [ada, bob]);
  const blocked = await say(bob, "@USX0 hey");
  assert.ok((await bells(ada)).some((r) => r.c === blocked));

  // An edit can add someone. Nobody hears twice about one comment.
  const e = await say(cat, "@USX0 typo");
  await edit(cat, "anonymous_comment", e, 1, "@USX0 @USX1 fixed");
  assert.deepEqual(await found(e), [0, 1]);
  for (const u of [ada, bob]) assert.equal((await bells(u)).filter((r) => r.c === e).length, 1);

  // Deleting takes the notification along, also when a placeholder stays.
  await say(bob, "answer", e);
  await remove(cat, "anonymous_comment", e);
  assert.deepEqual(await found(e), []);
  await remove(cat, "anonymous_comment", second);
  for (const x of [e, second]) assert.ok(!(await bells(ada)).some((r) => r.c === x));

  // Someone with nothing left to see can no longer be mentioned.
  const [dan, eli] = [await student("f4", "Dan"), await student("f5", "Eli")];
  const d = await say(dan, "bye");
  await remove(dan, "anonymous_comment", d);
  assert.deepEqual(await found(await say(eli, "@USX3 hello")), []);
  assert.deepEqual(await bells(dan), []);

  // Nobody writes the column or an entry directly, or reads the send keys.
  await denied(as(cat, "update anonymous_comments set mentions = '{0}' where id = $1", [c]));
  await denied(as(cat, "insert into notifications (user_id, kind, thread_id, alias_no, anonymous_comment_id) values ($1, 'anonymous_mention', $2, 2, $3)", [ada, t, c]));
  await denied(as(cat, "select * from private.comment_keys"));
  await denied(as(cat, "select private.notify_mentions($1, $2, 2, '{0}')", [c, t]));

  await db.query("delete from anonymous_threads where id = $1", [t]);
  assert.deepEqual(await bells(ada), []);
});

test("mentions: sending again returns the first comment and notifies once", async () => {
  const [fay, gus] = [await student("f6", "Fay"), await student("f7", "Gus")];
  const t = (await as(fay, "select create_anonymous_thread('retry') id"))[0].id;
  const send = async (u: string, key: string | null) =>
    (await as(u, "select add_anonymous_comment($1, '@USX0 hi', null, '{}', $2) id", [t, key]))[0].id;
  const count = async () => Number((await as(fay, "select count(*) n from notifications where thread_id = $1", [t]))[0].n);
  const first = await send(gus, id(7));
  assert.equal(await send(gus, id(7)), first);
  assert.equal(await count(), 1);
  assert.notEqual(await send(fay, id(7)), first, "keys belong to one student");
  assert.notEqual(await send(gus, id(8)), first);
  assert.notEqual(await send(gus, null), first);
  assert.equal(await count(), 3);
  // The app from before this version sends no key.
  await as(gus, "select add_anonymous_comment(p_thread => $1, p_body => 'old app', p_parent => null, p_photos => '{}')", [t]);
});

test("mentions: at most five a comment and twenty in ten minutes", async () => {
  const people = [];
  for (let i = 0; i < 7; i++) people.push(await student(`e${3 + i}`, `P${i}`));
  const [hal, ...rest] = people;
  const t = (await as(hal, "select create_anonymous_thread('busy') id"))[0].id;
  const say = (u: string, body: string) => as(u, "select add_anonymous_comment($1, $2)", [t, body]);
  for (const u of rest) await say(u, "here");
  await denied(say(hal, "@USX1 @USX2 @USX3 @USX4 @USX5 @USX6"), "P0413");
  for (let i = 0; i < 4; i++) await say(hal, "@USX1 @USX2 @USX3 @USX4 @USX5");
  await denied(say(hal, "@USX1 once more"), "P0429");
  await say(hal, "without a mention");
  await db.exec("update anonymous_comments set created_at = created_at - interval '11 minutes'");
  await say(hal, "@USX1 later");
  assert.equal((await as(rest[0], "select 1 from notifications where kind = 'anonymous_mention'")).length, 5);
});

test("mentions: always reach the phone, even right after another notification", async () => {
  const [ivy, jon] = [await student("fa", "Ivy"), await student("fb", "Jon")];
  await saveDevice(ivy, endpoint("ivy"));
  const t = (await as(ivy, "select create_anonymous_thread('push') id"))[0].id;
  const say = (body: string) => as(jon, "select add_anonymous_comment($1, $2)", [t, body]);
  await calls();
  await say("first");
  assert.equal((await calls()).length, 1);
  await say("quiet: within a minute");
  assert.equal((await calls()).length, 0);
  for (const text of ["@USX0 one", "@USX0 two"]) {
    await say(text);
    const jobs = await calls();
    assert.equal(jobs.length, 1, text);
    const data = await claim(jobs[0]);
    assert.equal(data.kind, "anonymous_mention");
    assert.ok(![jon, t, "USX"].some((x) => JSON.stringify(data).includes(x)));
  }
  // Without a device the entry in the app is still there.
  await db.query("delete from private.push_subscriptions where user_id = $1", [ivy]);
  await say("@USX0 three");
  assert.equal((await calls()).length, 0);
  assert.equal((await as(ivy, "select 1 from notifications where kind = 'anonymous_mention'")).length, 3);
});

// ---------------------------------------------------------------- reports

const report = (user: string, type: string, item: string) =>
  as(user, "insert into reports (content_type, content_id, reason) values ($1, $2, 'harassment')", [type, item]);
const resolve = (item: string) => owner("update reports set resolved_at = now() where content_id = $1", [item]);

test("reported items cannot be deleted until every report is resolved", async () => {
  const [abe, bea, cid] = await people(90, ["Abe", "Bea", "Cid"]);
  const { p, c, t, ac } = await conversation(abe, bea);
  // Comments first: a post waits for them too, which the next test covers.
  for (const [type, item] of [["comment", c], ["post", p], ["anonymous_comment", ac], ["anonymous_thread", t]]) {
    await report(bea, type, item);
    await report(cid, type, item);
    const before = await one(abe, tables[type as keyof typeof tables], item);
    await denied(remove(abe, type, item), "P0423");
    assert.deepEqual(await one(abe, tables[type as keyof typeof tables], item), before, "nothing changed");
    // Others only learn that it is not theirs, reported or not.
    await denied(remove(bea, type, item));
    await denied(remove(null, type, item));
    await owner("update reports set resolved_at = now() where content_id = $1 and reporter_id = $2", [item, bea]);
    await denied(remove(abe, type, item), "P0423");
    await resolve(item);
    await remove(abe, type, item);
  }
});

test("a post or discussion waits for reports on anything below it", async () => {
  const [dee, eli] = await people(93, ["Dee", "Eli"]);
  const { p, c, r, t, ac, ar } = await conversation(dee, eli);
  const other = await conversation(dee, eli);
  // Both answers are replies to a comment, not directly below the post.
  for (const [type, item, answerType, answer] of [["post", p, "comment", r], ["anonymous_thread", t, "anonymous_comment", ar]]) {
    await report(dee, answerType, answer);
    await denied(remove(dee, type, item), "P0423");
    assert.equal((await one(eli, tables[answerType as keyof typeof tables], answer)).body, "reply");
    await remove(dee, type, type === "post" ? other.p : other.t); // unaffected
  }
  // Deleting the comment in between keeps the reported reply, so it is allowed.
  await remove(dee, "comment", c);
  await remove(dee, "anonymous_comment", ac);
  for (const [answerType, answer] of [["comment", r], ["anonymous_comment", ar]]) {
    assert.equal((await one(eli, tables[answerType as keyof typeof tables], answer)).body, "reply");
    await resolve(answer);
  }
  await remove(dee, "post", p);
  await remove(dee, "anonymous_thread", t);
});

test("students can neither resolve a report nor ask what was reported", async () => {
  const [fay, gus] = await people(95, ["Fay", "Gus"]);
  const { p } = await conversation(fay, gus);
  await report(gus, "post", p);
  for (const u of [fay, gus]) {
    await denied(as(u, "select * from reports"));
    await denied(as(u, "update reports set resolved_at = now() where content_id = $1", [p]));
    await denied(as(u, "delete from reports where content_id = $1", [p]));
    await denied(as(u, "select private.has_open_report('post', $1)", [p]));
  }
  await denied(as(gus, "insert into reports (content_type, content_id, reason, resolved_at) values ('post', $1, 'spam', now())", [p]));
});

test("nothing can be reported that is already gone", async () => {
  const [hal, ivo] = await people(97, ["Hal", "Ivo"]);
  const { p, c, r, t, ac, ar } = await conversation(hal, ivo);
  // Comments with an answer stay as placeholders; there is nothing left in them.
  await remove(hal, "comment", c);
  await remove(hal, "anonymous_comment", ac);
  for (const [type, item] of [["comment", c], ["anonymous_comment", ac]]) await denied(report(ivo, type, item), "23503");
  await remove(hal, "post", p);
  await remove(hal, "anonymous_thread", t);
  for (const [type, item] of [["post", p], ["comment", r], ["anonymous_thread", t], ["anonymous_comment", ar]]) {
    await denied(report(ivo, type, item), "23503");
  }
  assert.equal((await db.query("select 1 from reports where content_id = any($1)", [[p, c, r, t, ac, ar]])).rows.length, 0);
});
