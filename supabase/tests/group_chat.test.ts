// The chat of a group: who reads which side, and what the anonymous side gives
// away. On embedded Postgres. Two students at once are in race.test.ts.
import assert from "node:assert/strict";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";
import { migrations, supabase } from "./setup.ts";

const db = new PGlite();
type Row = Record<string, any>;
const id = (n: number) => `00000000-0000-4000-8000-0000000000${n}`;
const [ana, ben, cai, dee, out] = [10, 11, 12, 13, 14].map(id);
const names: Record<string, string> = { ana, ben, cai, dee, out };
async function as(user: string | null, sql: string, params: unknown[] = [], role = "authenticated"): Promise<Row[]> {
  return db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [user ?? ""]);
    await tx.exec(`set local role ${role}`);
    return (await tx.query(sql, params)).rows as Row[];
  });
}
const code = (p: Promise<unknown>, c: string) => assert.rejects(p, { code: c });
const denied = (p: Promise<unknown>) => code(p, "42501");
const one = async (sql: string, params: unknown[] = []) => (await db.query<Row>(sql, params)).rows[0];
const join = (u: string, g: string) => as(u, "select join_group($1)", [g]);
const say = async (u: string, g: string, hidden: boolean, body = "hello", reply: string | null = null,
  photos: string[] = [], voice: string | null = null) =>
  (await as(u, "select send_group_message($1, $2, $3, $4, $5, $6) id", [g, hidden, body, photos, reply, voice]))[0].id as string;
const read = (u: string, g: string, hidden: boolean) => as(u, "select * from group_messages($1, $2)", [g, hidden]);
const bodies = async (u: string, g: string, hidden: boolean) => (await read(u, g, hidden)).map((m) => m.body);
const chat = async (u: string, g: string, hidden: boolean) =>
  (await as(u, "select * from my_group_chats() where group_id = $1 and anonymous = $2", [g, hidden]))[0];
const remove = (u: string, m: string) => as(u, "select remove_group_content('group_message', $1)", [m]);
const report = (u: string, m: string) =>
  as(u, "insert into reports (content_type, content_id, reason) values ('group_message', $1, 'spam')", [m]);
const notices = (u: string, g: string) =>
  as(u, "select * from notifications where group_id = $1 and kind like '%message' order by kind", [g]);
const photo = async (u: string) => (await one(
  "insert into private.photo_uploads (user_id, width, height) values ($1, 10, 10) returning id", [u])).id as string;
const voice = async (u: string) => (await one(
  "insert into private.voice_uploads (user_id, seconds) values ($1, 3) returning id", [u])).id as string;
/** A group of ana with everyone listed. */
async function group(...members: string[]): Promise<string> {
  // The limit of five a day is tested with the groups themselves.
  await db.exec("update private.groups set created_at = now() - interval '2 days'");
  const g = (await as(ana, "select create_group('Chat', '', false) id"))[0].id as string;
  for (const m of members) await join(m, g);
  return g;
}

before(async () => {
  await db.exec(supabase);
  for (const sql of migrations) await db.exec(sql);
  for (const [name, user] of Object.entries(names)) {
    await db.query("insert into auth.users values ($1, $2)", [user,
      JSON.stringify({ display_name: name.toUpperCase(), username: `${name}_x`, preferred_language: "en" })]);
  }
});

test("two histories with one membership", async () => {
  const g = await group(ben);
  await say(ana, g, false, "official words");
  await say(ana, g, true, "hidden words");
  assert.deepEqual(await bodies(ben, g, false), ["official words"]);
  assert.deepEqual(await bodies(ben, g, true), ["hidden words"]);
  const [named] = await read(ben, g, false);
  assert.deepEqual([named.author_username, named.alias, named.mine], ["ana_x", null, false]);
});

test("every group has both sides, and nothing can switch one off", async () => {
  const g = await group(ben);
  assert.equal((await as(ben, "select * from my_group_chats() where group_id = $1", [g])).length, 2);
  for (const u of [ana, ben]) {
    await denied(as(u, "update group_chat_states set changes = 0"));
    await denied(as(u, "delete from group_chat_states"));
  }
  const settings = (await db.query<Row>(
    "select column_name from information_schema.columns where table_schema = 'private' and table_name = 'groups'")).rows;
  assert.ok(!settings.some((c) => /anonym|side|chat/.test(c.column_name)));
});

test("only members read, write, remove, report or mute", async () => {
  const g = await group(ben);
  const m = await say(ana, g, false);
  for (const hidden of [false, true]) {
    await denied(read(out, g, hidden));
    await denied(say(out, g, hidden));
  }
  await denied(remove(out, m));
  await code(report(out, m), "23503");
  await denied(as(out, "select mute_group($1, true)", [g]));
  await as(out, "select mark_group_read($1)", [m]);
  assert.deepEqual(await as(out, "select * from my_group_chats()"), []);
  assert.deepEqual(await as(out, "select * from group_chat_states"), []);
  for (const call of ["my_group_chats()", "new_to_anonymous_chat()", `group_messages('${g}', true)`]) {
    await denied(as(null, `select * from ${call}`, [], "anon"));
  }
});

test("the tables are closed, and a live row names only its owner", async () => {
  const g = await group(ben);
  await say(ana, g, true);
  for (const table of ["private.group_messages", "private.group_personas", "private.group_members"]) {
    await denied(as(ana, `select * from ${table}`));
    await denied(as(ana, `select * from ${table}`, [], "service_role"));
  }
  const rows = await as(ben, "select * from group_chat_states");
  assert.ok(rows.every((r) => r.user_id === ben));
  assert.deepEqual(Object.keys(rows[0]).sort(), ["anonymous", "changes", "group_id", "id", "removals", "user_id"]);
});

test("nobody is given the account behind an anonymous message, not even the owner", async () => {
  const g = await group(ben, cai);
  const m = await say(ben, g, true, "secret", null, [await photo(ben)]);
  await report(cai, m);
  for (const u of [ana, cai]) {
    const seen = JSON.stringify([
      await read(u, g, true), await as(u, "select * from my_group_chats()"),
      await as(u, "select * from group_chat_states"), await as(u, "select * from notifications"),
      await as(u, "select * from photos where content_id = $1", [m]),
    ]);
    for (const trace of [ben, "ben_x", "BEN"]) assert.ok(!seen.includes(trace), `${trace} in ${seen}`);
  }
  const persona = (await one("select persona_id from private.group_messages where id = $1", [m])).persona_id;
  assert.ok(!JSON.stringify(await read(ana, g, true)).includes(persona));
  await remove(ana, m);
  const log = await one("select * from private.group_log where target = $1", [m]);
  assert.equal(log.actor_id, ana);
  assert.ok(!JSON.stringify(log).includes(ben));
});

test("anonymous times are to the minute everywhere, official ones exact", async () => {
  const g = await group(ben);
  await say(ana, g, true);
  await say(ana, g, false);
  const exact = (t: Date) => new Date(t).getTime() % 60_000;
  assert.equal(exact((await read(ben, g, true))[0].created_at), 0);
  assert.equal(exact((await chat(ben, g, true)).last_at), 0);
  await db.exec("update private.group_members set joined_at = joined_at - interval '1 hour'");
  await db.exec("update private.group_messages set created_at = date_trunc('minute', created_at) + interval '7 seconds'");
  assert.equal(exact((await read(ben, g, false))[0].created_at), 7_000);
  assert.equal(exact((await read(ben, g, true))[0].created_at), 0);
});

test("aliases: one a day in each group, shared with its topics, and old words keep theirs", async () => {
  const g = await group(ben);
  const other = await group(ben);
  await say(ben, g, true, "a");
  await say(ben, g, true, "b");
  await say(ben, other, true, "c");
  await as(ben, "select add_group_post($1, true, 'topic')", [g]);
  const [a, b] = await read(ana, g, true);
  assert.equal(a.alias, b.alias);
  assert.equal((await as(ana, "select alias from group_posts($1, true)", [g]))[0].alias, a.alias);
  assert.notEqual((await read(ana, other, true))[0].alias, a.alias);
  await db.exec("update private.group_aliases set day = day - 1");
  await say(ben, g, true, "d");
  const now = await read(ana, g, true);
  assert.equal(now[0].alias, a.alias);
  assert.notEqual(now[2].alias, a.alias);
});

test("a name that a message shows is not given to anyone else", async () => {
  const g = await group(ben);
  const real = (await one("select pg_get_functiondef('private.random_alias()'::regprocedure) d")).d;
  await db.exec("create or replace function private.random_alias() returns text language sql volatile as $$ select 'Otter 1000' $$");
  await say(ben, g, true);
  await db.exec("delete from private.group_aliases");
  await code(say(ana, g, true), "P0001");
  await db.exec(real);
});

test("a voice is for the official side only", async () => {
  const g = await group(ben);
  await denied(say(ben, g, true, "", null, [], await voice(ben)));
  const m = await say(ben, g, false, "", null, [], await voice(ben));
  assert.equal((await read(ana, g, false))[0].voice.seconds, 3);
  assert.equal((await as(ana, "select * from voice_notes where message_id = $1", [m])).length, 1);
  assert.equal((await as(out, "select * from voice_notes where message_id = $1", [m])).length, 0);
});

test("photos open for members only, and go with the message", async () => {
  const g = await group(ben);
  const m = await say(ana, g, true, "", null, [await photo(ana)]);
  const files = (u: string) => as(u, "select * from photos where content_id = $1", [m]);
  assert.equal((await files(ben)).length, 1);
  assert.equal((await files(out)).length, 0);
  assert.equal((await read(ben, g, true))[0].photos.length, 1);
  await as(ben, "select leave_group($1)", [g]);
  assert.equal((await files(ben)).length, 0);
  await remove(ana, m);
  assert.equal((await one("select count(*)::int n from public.photos where content_id = $1", [m])).n, 0);
  await code(say(ana, g, true, "  "), "23514");
});

test("newcomers see what is written after they join", async () => {
  const g = await group(ben);
  const old = await say(ana, g, false, "before");
  await join(cai, g);
  await say(ana, g, false, "after");
  assert.deepEqual(await bodies(cai, g, false), ["after"]);
  await code(say(cai, g, false, "re", old), "23503");
  await code(report(cai, old), "23503");
  await code(as(cai, "select * from group_messages($1, false, $2)", [g, old]), "23503");
  // Someone who left and came back is a newcomer.
  await as(ben, "select leave_group($1)", [g]);
  await join(ben, g);
  assert.deepEqual(await bodies(ben, g, false), []);
});

test("leaving, being removed and being suspended end reading and live rows", async () => {
  const g = await group(ben, cai, dee);
  await as(ben, "select leave_group($1)", [g]);
  await as(ana, "select remove_group_member($1, $2)", [g, cai]);
  for (const u of [ben, cai]) {
    await denied(read(u, g, true));
    assert.deepEqual(await as(u, "select * from group_chat_states where group_id = $1", [g]), []);
  }
  await db.query("update public.profiles set suspended_at = now() where id = $1", [dee]);
  await denied(read(dee, g, false));
  await denied(say(dee, g, true));
  assert.deepEqual(await as(dee, "select * from my_group_chats()"), []);
  await db.query("update public.profiles set suspended_at = null where id = $1", [dee]);
});

test("an answer stays on its side and in its group", async () => {
  const g = await group(ben);
  const other = await group(ben);
  const official = await say(ana, g, false);
  const m = await say(ben, g, false, "yes", official);
  assert.equal((await read(ana, g, false)).find((x) => x.id === m)!.reply_to, official);
  await code(say(ben, g, true, "no", official), "23503");
  await code(say(ben, other, false, "no", official), "23503");
});

test("a block hides official messages, and is not noticeable on the anonymous side", async () => {
  const g = await group(ben, cai);
  await as(ben, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [ben, cai]);
  const m = await say(cai, g, false, "named");
  await say(cai, g, true, "hidden");
  for (const hidden of [false, true]) {
    assert.deepEqual(await bodies(ben, g, hidden), hidden ? ["hidden"] : []);
    assert.equal((await chat(ben, g, hidden)).unread, hidden ? 1 : 0);
  }
  assert.deepEqual((await notices(ben, g)).map((n) => n.kind), ["group_anonymous_message"]);
  await code(say(ben, g, false, "re", m), "23503");
  await as(ben, "delete from blocks");
});

test("removing: the author and those who look after the group", async () => {
  const g = await group(ben, cai);
  for (const hidden of [false, true]) {
    const mine = await say(ben, g, hidden);
    await denied(remove(cai, mine));
    await remove(ben, mine);
    const theirs = await say(ben, g, hidden);
    await remove(ana, theirs);
    assert.deepEqual(await bodies(cai, g, hidden), []);
    const state = (await as(cai, "select * from group_chat_states where group_id = $1 and anonymous = $2", [g, hidden]))[0];
    assert.deepEqual([state.changes, state.removals], [4, 2]);
  }
});

test("reported words are kept for review, also when the group is deleted", async () => {
  const g = await group(ben, cai);
  const m = await say(ben, g, true, "bad");
  await report(cai, m);
  await code(remove(ben, m), "P0423");
  await remove(ana, m);
  assert.deepEqual(await bodies(cai, g, true), []);
  assert.equal((await one("select body from private.group_messages where id = $1", [m])).body, "bad");
  await as(ana, "select delete_group($1)", [g]);
  assert.equal((await one("select body from private.group_messages where id = $1", [m])).body, "bad");
  await denied(read(ben, g, true));
});

test("unread counts, per side, and reading is told to nobody", async () => {
  const g = await group(ben);
  await say(ana, g, false);
  const last = await say(ana, g, false);
  await say(ana, g, true);
  assert.deepEqual([(await chat(ben, g, false)).unread, (await chat(ben, g, true)).unread], [2, 1]);
  assert.equal((await chat(ana, g, false)).unread, 0);
  const before = await as(ana, "select * from group_chat_states where group_id = $1 order by anonymous", [g]);
  await as(ben, "select mark_group_read($1)", [last]);
  assert.deepEqual([(await chat(ben, g, false)).unread, (await chat(ben, g, true)).unread], [0, 1]);
  assert.deepEqual(await as(ana, "select * from group_chat_states where group_id = $1 order by anonymous", [g]), before);
  assert.ok(!JSON.stringify(await as(ana, "select * from group_members($1)", [g])).includes("read"));
});

test("every phone is told of a change alike, the writer's too", async () => {
  const g = await group(ben, cai);
  await say(ben, g, true);
  const states = (await db.query<Row>(
    "select changes, removals from public.group_chat_states where group_id = $1 and anonymous", [g])).rows;
  assert.deepEqual(states, [1, 1, 1].map((changes) => ({ changes, removals: 0 })));
});

test("one notification per side, which does not ring for every message", async () => {
  const g = await group(ben, cai);
  await as(cai, "select mute_group($1, true)", [g]);
  await say(ana, g, false);
  await say(ana, g, true);
  const first = await notices(ben, g);
  assert.deepEqual(first.map((n) => n.kind), ["group_anonymous_message", "group_message"]);
  assert.ok(first.every((n) => n.actor_id === null && n.group_alias === null && n.group_name === "Chat"));
  assert.deepEqual(await notices(cai, g), []);
  assert.deepEqual(await notices(ana, g), []);
  const again = async () => {
    const m = await say(ana, g, false);
    const now = (await notices(ben, g))[1];
    return { m, rang: now.read_at === null && now.created_at.getTime() !== at };
  };
  let at = first[1].created_at.getTime();
  assert.equal((await again()).rang, false, "still unread");
  const { m } = await again();
  await as(ben, "select mark_group_read($1)", [m]);
  assert.equal((await again()).rang, false, "reading just now");
  await db.exec("update public.notifications set read_at = now() - interval '1 minute' where kind = 'group_message'");
  assert.equal((await again()).rang, true);
  await db.exec("update public.notifications set created_at = now() - interval '11 minutes' where kind = 'group_message'");
  at = 0;
  assert.equal((await again()).rang, true, "unread for a while");
  // Muting keeps the chat's own count, and answers to topics still come.
  assert.ok((await chat(cai, g, false)).unread > 0);
  assert.equal((await chat(cai, g, true)).muted, true);
  const topic = (await as(cai, "select add_group_post($1, false, 'mine') id", [g]))[0].id;
  await as(ben, "select add_group_comment($1, 'answer')", [topic]);
  assert.equal((await as(cai, "select * from notifications where group_post_id = $1", [topic])).length, 1);
  // Leaving takes them away.
  await as(ben, "select leave_group($1)", [g]);
  assert.deepEqual(await notices(ben, g), []);
});

test("pages: the latest, the ones before, and only what is new", async () => {
  const g = await group(ben);
  await db.query(`insert into private.group_messages (group_id, author_id, body, created_at)
    select $1, $2, 'm' || n, now() + n * interval '1 millisecond' from generate_series(1, 120) n`, [g, ana]);
  const page = await read(ben, g, false);
  assert.deepEqual([page.length, page[0].body, page[49].body], [50, "m71", "m120"]);
  const older = await as(ben, "select * from group_messages($1, false, p_before => $2)", [g, page[0].id]);
  assert.deepEqual([older.length, older[0].body, older[49].body], [50, "m21", "m70"]);
  const newer = await as(ben, "select * from group_messages($1, false, p_after => $2)", [g, page[47].id]);
  assert.deepEqual(newer.map((m) => m.body), ["m119", "m120"]);
  await code(as(ben, "select * from group_messages($1, true, p_after => $2)", [g, page[0].id]), "23503");
});

test("at most forty messages a minute, both sides together", async () => {
  const g = await group(dee);
  await as(dee, `select send_group_message($1, n % 2 = 0, 'm' || n) from generate_series(1, 40) n`, [g]);
  await code(say(dee, g, false), "P0429");
  await code(say(dee, g, true), "P0429");
});

test("the explanation is offered until the first anonymous message", async () => {
  const fresh = async () => (await as(out, "select new_to_anonymous_chat() n"))[0].n;
  const g = await group(out);
  await say(out, g, false);
  assert.equal(await fresh(), true);
  await say(out, g, true);
  assert.equal(await fresh(), false);
  await as(out, "select leave_group($1)", [g]);
});

test("a deleted account takes its named words along, and leaves the anonymous ones without a link", async () => {
  const g = await group(dee);
  await db.exec("update private.group_messages set created_at = created_at - interval '1 hour'");
  await say(dee, g, false, "named");
  await say(dee, g, true, "hidden");
  await db.query("delete from auth.users where id = $1", [dee]);
  assert.deepEqual(await bodies(ana, g, false), []);
  assert.deepEqual(await bodies(ana, g, true), ["hidden"]);
  assert.equal((await one(`select p.user_id from private.group_messages m join private.group_personas p on p.id = m.persona_id
    where m.group_id = $1`, [g])).user_id, null);
});

test("what existed before: members get both chats, and topics are untouched", async () => {
  const old = new PGlite();
  await old.exec(supabase);
  for (const sql of migrations.slice(0, -1)) await old.exec(sql);
  await old.query("insert into auth.users values ($1, $2)",
    [ana, JSON.stringify({ display_name: "Ana", username: "ana_x", preferred_language: "en" })]);
  await old.exec(`select set_config('request.jwt.claim.sub', '${ana}', false)`);
  const g = (await old.query<Row>("select create_group('Old', 'about', false) id")).rows[0].id;
  const p = (await old.query<Row>("select add_group_post($1, true, 'old words') id", [g])).rows[0].id;
  await old.query("select add_group_comment($1, 'old answer')", [p]);
  const all = async () => JSON.stringify([
    (await old.query("select * from group_posts($1, true)", [g])).rows,
    (await old.query("select * from group_comments($1)", [p])).rows,
    (await old.query("select * from group_members($1)", [g])).rows,
    (await old.query("select * from profiles")).rows]);
  const was = await all();
  await old.exec(migrations.at(-1)!);
  assert.equal(await all(), was);
  const chats = (await old.query<Row>("select * from my_group_chats()")).rows;
  assert.deepEqual(chats.map((c) => [c.name, c.unread, c.last_at]), [["Old", 0, null], ["Old", 0, null]]);
  await old.query("select send_group_message($1, false, 'works')", [g]);
});
