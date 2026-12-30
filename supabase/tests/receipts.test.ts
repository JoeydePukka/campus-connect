// Receipts, unread counts and the list of chats, on embedded Postgres.
import assert from "node:assert/strict";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";
import { migrations, supabase } from "./setup.ts";

const db = new PGlite();
type Row = Record<string, any>;
async function as(user: string | null, sql: string, params: unknown[] = [], role = "authenticated"): Promise<Row[]> {
  return db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [user ?? ""]);
    await tx.exec(`set local role ${role}`);
    return (await tx.query(sql, params)).rows as Row[];
  });
}
const denied = (p: Promise<unknown>) => assert.rejects(p, { code: "42501" });

let next = 10;
async function people(...names: string[]) {
  const ids = names.map(() => `00000000-0000-4000-8000-0000000000${next++}`);
  for (const [i, u] of ids.entries()) await db.query("insert into auth.users values ($1, $2)", [u, { display_name: names[i] }]);
  return ids;
}
async function namedChat(a: string, b: string) {
  const c = (await as(a, "select request_conversation($1) id", [b]))[0].id as string;
  await as(b, "select accept_conversation($1)", [c]);
  return c;
}
async function aliasChat(from: string, to: string) {
  const t = (await as(to, "select create_anonymous_thread('hello') id"))[0].id;
  await as(from, "select request_alias_chat($1, 0)", [t]);
  const c = (await as(to, "select * from my_alias_chats()")).find((r) => r.thread_id === t)!.id as string;
  await as(to, "select answer_alias_chat($1, true)", [c]);
  return c;
}
const send = async (u: string, c: string, body = "hi") => {
  await as(u, "insert into messages (conversation_id, body) values ($1, $2)", [c, body]);
  return (await as(u, "select id from messages where conversation_id = $1 order by created_at desc limit 1", [c]))[0].id as string;
};
const say = async (u: string, c: string, body = "hi") =>
  (await as(u, "select send_alias_message($1, $2) id", [c, body]))[0].id as string;
const got = (u: string | null, ...m: string[]) => as(u, "select confirm_delivery($1)", [m]);
const read = (u: string | null, m: string) => as(u, "select mark_chat_read($1)", [m]);
/** What the sender may show for a message of theirs. */
async function shown(u: string, m: string) {
  const at = "(select created_at from messages where id = $1 union all select created_at from private.alias_messages where id = $1)";
  const rows = await db.query<Row>(`select coalesce(other_read_until >= ${at}, false) r, coalesce(other_delivered_until >= ${at}, false) d
    from chat_states where user_id = $2 and (conversation_id = (select conversation_id from messages where id = $1)
      or alias_chat_id = (select chat_id from private.alias_messages where id = $1))`, [m, u]);
  assert.equal(rows.rows.length, 1);
  return rows.rows[0].r ? "read" : rows.rows[0].d ? "delivered" : "sent";
}
const summary = async (u: string, c: string) =>
  (await as(u, "select * from my_chat_summaries()")).find((r) => (r.conversation_id ?? r.alias_chat_id) === c);
const unread = async (u: string, c: string) => (await summary(u, c))!.unread;
/** Everything stored, to show that a call changed nothing. */
const all = async () => JSON.stringify((await db.query("select * from chat_states order by id")).rows);

before(async () => {
  await db.exec(supabase);
  for (const sql of migrations) await db.exec(sql);
});

test("named chat: sent, delivered, read, and never backwards", async () => {
  const [ana, ben, eve] = await people("Ana", "Ben", "Eve");
  const c = await namedChat(ana, ben);
  const one = await send(ana, c, "one"), two = await send(ana, c, "two");
  assert.equal(await shown(ana, two), "sent", "stored is not delivered");
  assert.equal(await unread(ben, c), 2);
  assert.equal(await unread(ana, c), 0, "own messages are never unread");

  // Neither the sender, a stranger, nor a visitor can confirm anything.
  const before = await all();
  for (const u of [ana, eve]) { await got(u, one, two); await read(u, two); }
  await denied(as(null, "select confirm_delivery($1)", [[one]], "anon"));
  await denied(as(null, "select mark_chat_read($1)", [one], "anon"));
  assert.equal(await all(), before);

  await got(ben, one);
  assert.deepEqual([await shown(ana, one), await shown(ana, two)], ["delivered", "sent"]);
  assert.equal(await unread(ben, c), 2, "delivered is not read");
  await got(ben, two, one);
  await read(ben, one);
  assert.deepEqual([await shown(ana, one), await shown(ana, two)], ["read", "delivered"]);
  assert.equal(await unread(ben, c), 1);
  await read(ben, two);
  await read(ben, one);
  await got(ben, one);
  assert.equal(await shown(ana, two), "read");
  assert.equal(await unread(ben, c), 0);
});

test("the list: last message, whose it is, and what to confirm", async () => {
  const [cy, di] = await people("Cy", "Di");
  const c = await namedChat(cy, di);
  assert.deepEqual([(await summary(cy, c))!.last_at, await unread(cy, c)], [null, 0]);
  const first = await send(cy, c, "x".repeat(500));
  await send(di, c, "newest");
  const [mine, theirs] = [await summary(cy, c), await summary(di, c)];
  assert.deepEqual([mine!.last_body, mine!.last_mine, mine!.unread], ["newest", false, 1]);
  assert.deepEqual([theirs!.last_mine, theirs!.unread, theirs!.incoming_id], [true, 1, first]);
  const a = await aliasChat(cy, di);
  await say(cy, a, "y".repeat(500));
  const s = (await summary(di, a))!;
  assert.deepEqual([s.last_body.length, s.last_mine, s.unread, s.incoming_id], [120, false, 1, null]);
  await denied(as(null, "select * from my_chat_summaries()", [], "anon"));
});

test("alias chat: sent and read, never delivered", async () => {
  const [flo, gil] = await people("Flo", "Gil");
  const c = await aliasChat(flo, gil);
  const m = await say(flo, c);
  await got(gil, m);
  assert.equal(await shown(flo, m), "sent");
  await assert.rejects(db.query("update chat_states set other_delivered_until = now() where alias_chat_id = $1", [c]), { code: "23514" });
  await read(gil, m);
  assert.equal(await shown(flo, m), "read");
});

test("two alias chats and a named chat of the same pair stay apart", async () => {
  const [hal, ivy] = await people("Hal", "Ivy");
  const [a, b, n] = [await aliasChat(hal, ivy), await aliasChat(hal, ivy), await namedChat(hal, ivy)];
  const [ma, mb, mn] = [await say(hal, a), await say(hal, b), await send(hal, n)];
  await got(ivy, ma, mb, mn);
  assert.deepEqual([await shown(hal, ma), await shown(hal, mb), await shown(hal, mn)], ["sent", "sent", "delivered"]);
  await read(ivy, ma);
  assert.deepEqual([await shown(hal, ma), await shown(hal, mb), await shown(hal, mn)], ["read", "sent", "delivered"]);
  assert.deepEqual([await unread(ivy, a), await unread(ivy, b), await unread(ivy, n)], [0, 1, 1]);
});

test("a block by name stops receipts there, and changes nothing in an alias chat", async () => {
  const [jo, kim] = await people("Jo", "Kim");
  const [n, a] = [await namedChat(jo, kim), await aliasChat(jo, kim)];
  const [mn, ma] = [await send(jo, n), await say(jo, a)];
  for (const [blocker, blocked] of [[jo, kim], [kim, jo]]) {
    await as(blocker, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [blocker, blocked]);
    await got(kim, mn);
    await read(kim, mn);
    assert.equal(await shown(jo, mn), "sent");
    assert.equal(await unread(kim, n), 0, "Kim's own count still clears");
    await as(blocker, "delete from blocks where blocker_id = $1", [blocker]);
  }
  await as(kim, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [kim, jo]);
  await read(kim, ma);
  assert.equal(await shown(jo, ma), "read");
});

test("an ended alias chat tells nothing more, and another one goes on", async () => {
  const [leo, mia] = await people("Leo", "Mia");
  const [a, b] = [await aliasChat(leo, mia), await aliasChat(leo, mia)];
  const [ma, mb] = [await say(leo, a), await say(leo, b)];
  await as(leo, "select end_alias_chat($1)", [a]);
  assert.equal(await summary(leo, a), undefined);
  await read(mia, ma);
  assert.equal(await shown(leo, ma), "sent");
  assert.equal(await unread(mia, a), 0);
  await read(mia, mb);
  assert.equal(await shown(leo, mb), "read");
});

test("a suspended student confirms nothing", async () => {
  const [ned, ora] = await people("Ned", "Ora");
  const c = await namedChat(ned, ora);
  const m = await send(ned, c);
  await db.query("update profiles set suspended_at = now() where id = $1", [ora]);
  const before = await all();
  await got(ora, m);
  await read(ora, m);
  assert.equal(await all(), before);
});

test("rows: own only, not writable, and without a word about the other student", async () => {
  const [pam, quin, rae] = await people("Pam", "Quin", "Rae");
  const c = await namedChat(pam, quin), a = await aliasChat(pam, quin);
  await as(quin, "select accept_conversation($1)", [c]); // Again: no second row.
  assert.equal((await as(rae, "select * from chat_states")).length, 0);
  await denied(as(null, "select * from chat_states", [], "anon"));
  const rows = await as(pam, "select * from chat_states");
  assert.deepEqual(rows.map((r) => r.conversation_id ?? r.alias_chat_id).sort(), [c, a].sort());
  assert.ok(!JSON.stringify([rows, await as(pam, "select * from my_chat_summaries()")]).includes(quin));
  assert.deepEqual(Object.keys(rows[0]).sort(), ["alias_chat_id", "changed_at", "conversation_id", "id",
    "other_delivered_until", "other_read_until", "other_typing", "read_until", "theme", "user_id"]);
  await denied(as(pam, "update chat_states set other_read_until = now()"));
  await denied(as(pam, "delete from chat_states"));
  await denied(as(pam, "insert into chat_states (user_id, conversation_id) values ($1, $2)", [pam, c]));
  // Both sides hear about a message, and rows go with their chat or account.
  const changed = async () => (await db.query<Row>("select changed_at::text t from chat_states where alias_chat_id = $1", [a])).rows.map((r) => r.t);
  const old = await changed();
  await say(pam, a);
  assert.ok((await changed()).every((t) => !old.includes(t)));
  await db.query("delete from auth.users where id = $1", [quin]);
  assert.equal((await as(pam, "select * from chat_states")).length, 0);
});

test("typing: only the other student of that chat hears it, and nothing is kept", async () => {
  const [vic, wes, xia] = await people("Vic", "Wes", "Xia");
  const c = await namedChat(vic, wes), a = await aliasChat(vic, wes);
  const type = (u: string | null, chat: string, typing = true, role = "authenticated") =>
    as(u, "select chat_typing($1, $2)", [chat, typing], role);
  const hears = async (u: string) => (await as(u, "select * from chat_states where other_typing is not null"))
    .map((r) => r.conversation_id ?? r.alias_chat_id);
  const later = () => db.query("update chat_states set other_typing = other_typing - interval '5 seconds'");
  await type(vic, a);
  assert.deepEqual([await hears(vic), await hears(wes), await hears(xia)], [[], [a], []]);
  // A flood changes nothing; the next signal of a normal app does.
  const at = async () => (await db.query<Row>("select other_typing::text t from chat_states where user_id = $1 and alias_chat_id = $2", [wes, a])).rows[0].t;
  const first = await at();
  await type(vic, a);
  assert.equal(await at(), first);
  await later();
  await type(vic, a);
  assert.notEqual(await at(), first);
  await type(vic, a, false);
  assert.deepEqual(await hears(wes), []);
  // Strangers and visitors change nothing.
  const before = await all();
  await type(xia, c);
  await type(xia, a);
  await type(null, c);
  assert.equal(await all(), before);
  await denied(type(null, c, true, "anon"));
  // Blocked by name: silent there, unchanged between the aliases.
  await as(wes, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [wes, vic]);
  await type(vic, c);
  assert.deepEqual(await hears(wes), []);
  await type(vic, a);
  assert.deepEqual((await db.query<Row>("select alias_chat_id id from chat_states where other_typing is not null")).rows, [{ id: a }]);
  await type(vic, a, false);
  await as(wes, "select end_alias_chat($1)", [a]);
  await type(vic, a);
  assert.equal((await db.query("select 1 from chat_states where other_typing is not null")).rows.length, 0);
});

test("a look belongs to one student and one chat, and nobody else sees it", async () => {
  const [sam, tia, uma] = await people("Sam", "Tia", "Uma");
  const c = await namedChat(sam, tia), a = await aliasChat(sam, tia);
  const dress = (u: string | null, chat: string, theme: string | null, role = "authenticated") =>
    as(u, "select set_chat_theme($1, $2)", [chat, theme], role);
  const looks = async (u: string) => Object.fromEntries(
    (await as(u, "select * from chat_states")).map((r) => [r.conversation_id ?? r.alias_chat_id, r.theme]));
  const theirs = async () => JSON.stringify((await db.query("select * from chat_states where user_id = $1 order by id", [tia])).rows);
  const before = await theirs();
  await dress(sam, c, "ocean");
  await dress(sam, a, "candy");
  assert.deepEqual(await looks(sam), { [c]: "ocean", [a]: "candy" });
  // Not even a time changes on the other side.
  assert.equal(await theirs(), before);
  await dress(sam, c, null);
  assert.deepEqual(await looks(sam), { [c]: null, [a]: "candy" });
  await denied(dress(uma, c, "ocean"));
  await denied(dress(uma, a, "ocean"));
  await denied(dress(null, c, "ocean"));
  await denied(dress(null, c, "ocean", "anon"));
  await denied(as(sam, "update chat_states set theme = 'ocean'"));
  for (const bad of ["", "Ocean", "<b>", "x".repeat(21)]) await assert.rejects(dress(sam, c, bad), { code: "23514" });
});

test("chats from before: nothing unread, and nothing claimed about the other", async () => {
  const old = new PGlite();
  await old.exec(supabase);
  const last = migrations.findIndex((sql) => sql.includes("create table public.chat_states"));
  for (const sql of migrations.slice(0, last)) await old.exec(sql);
  const [x, y] = [1, 2].map((n) => `00000000-0000-4000-8000-00000000000${n}`);
  await old.query("insert into auth.users values ($1, '{\"display_name\":\"X\"}'), ($2, '{\"display_name\":\"Y\"}')", [x, y]);
  await old.exec(`insert into conversations (requester_id, recipient_id, accepted_at) values ('${x}', '${y}', now());
    insert into messages (conversation_id, sender_id, body) select id, '${x}', 'old' from conversations;`);
  await old.exec(migrations[last]);
  await old.query("select set_config('request.jwt.claim.sub', $1, false)", [y]);
  assert.deepEqual((await old.query<Row>("select last_body, unread from my_chat_summaries()")).rows, [{ last_body: "old", unread: 0 }]);
  assert.deepEqual((await old.query<Row>("select other_delivered_until d, other_read_until r from chat_states")).rows,
    [{ d: null, r: null }, { d: null, r: null }]);
});
