// Photos in chats, on embedded Postgres.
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
const [ana, ben, eve] = [1, 2, 3].map((n) => `00000000-0000-4000-8000-00000000009${n}`);
let chat: string, alias: string;

const upload = async (user: string) => {
  const id = (await as(null, "select claim_photo_upload($1, 800, 600) id", [user], "service_role"))[0].id as string;
  await db.query("insert into storage.objects (bucket_id, name, metadata) values ('photos', $1, '{\"size\": 1000}')", [`${id}.jpg`]);
  return id;
};
const opens = async (user: string | null, id: string) =>
  (await as(user, "select 1 from storage.objects where name = $1", [`${id}.jpg`])).length === 1;
const send = async (user: string, body: string, photos: string[], to = chat) =>
  (await as(user, "select send_message($1, $2, $3) id", [to, body, photos]))[0].id as string;
const say = async (user: string, body: string, photos: string[]) =>
  (await as(user, "select send_alias_message(p_chat => $1, p_body => $2, p_photos => $3) id", [alias, body, photos]))[0].id as string;

before(async () => {
  await db.exec(supabase);
  for (const m of migrations) await db.exec(m);
  for (const u of [ana, ben, eve]) await db.query("insert into auth.users values ($1, '{\"display_name\": \"x\"}')", [u]);
  chat = (await as(ana, "select request_conversation($1) id", [ben]))[0].id;
  await as(ben, "select accept_conversation($1)", [chat]);
  const t = (await as(ben, "select create_anonymous_thread('hello') id"))[0].id;
  await as(ana, "select request_alias_chat($1, 0)", [t]);
  alias = (await as(ben, "select id from my_alias_chats()"))[0].id;
  await as(ben, "select answer_alias_chat($1, true)", [alias]);
});

test("only the two students of a chat can open its photos", async () => {
  const [p1, p2, a1] = [await upload(ana), await upload(ana), await upload(ana)];
  const m = await send(ana, "look", [p2, p1]);
  await say(ana, "", [a1]);
  const [row] = await as(ben, "select body, photos from messages where id = $1", [m]);
  assert.deepEqual(row, { body: "look", photos: [{ id: p2, width: 800, height: 600 }, { id: p1, width: 800, height: 600 }] });
  const [aliasRow] = await as(ben, "select body, photos from alias_chat_messages($1)", [alias]);
  assert.deepEqual(aliasRow, { body: "", photos: [{ id: a1, width: 800, height: 600 }] });
  for (const p of [p1, p2, a1]) {
    assert.ok(await opens(ana, p) && await opens(ben, p));
    assert.equal(await opens(eve, p), false);
    assert.equal(await opens(null, p), false);
  }
  assert.equal((await as(eve, "select 1 from photos")).length, 0);
  // Nothing readable says who sent a photo in an alias chat, or that it is one.
  const seen = await as(ben, "select * from photos where id = any ($1)", [[a1, p1]]);
  assert.equal(seen.length, 2);
  assert.ok(seen.every((r) => r.content_type === "message"));
  assert.ok(!JSON.stringify(seen).includes(ana));
});

test("words are optional with a photo, and only then", async () => {
  await send(ana, "  \n ", [await upload(ana)]);
  for (const body of ["", "   "]) {
    await assert.rejects(send(ana, body, []), { code: "23514" });
    await assert.rejects(say(ana, body, []), { code: "23514" });
  }
  await denied(as(ana, "insert into messages (conversation_id, body, photos) values ($1, '', '[1]')", [chat]));
  // Apps from before this change.
  await as(ana, "insert into messages (conversation_id, body) values ($1, 'plain')", [chat]);
  await as(ana, "select send_alias_message(p_chat => $1, p_body => 'plain', p_reply_to => null)", [alias]);
});

test("photos of others, used ones and too many are refused, with the message", async () => {
  const count = async () => (await db.query<Row>("select (select count(*) from messages) + (select count(*) from private.alias_messages) n")).rows[0].n;
  const [theirs, used] = [await upload(ben), await upload(ana)];
  await send(ana, "", [used]);
  const five = await Promise.all([1, 2, 3, 4, 5].map(() => upload(ana)));
  const before = await count();
  for (const bad of [[theirs], [used], five]) {
    await assert.rejects(send(ana, "no", bad));
    await assert.rejects(say(ana, "no", bad));
  }
  assert.equal(await count(), before);
});

test("strangers, blocks, open requests and ended chats", async () => {
  const mine = await upload(eve);
  await denied(send(eve, "hi", [mine]));
  await denied(as(eve, "select send_alias_message(p_chat => $1, p_body => 'hi')", [alias]));
  await denied(as(null, "select send_message($1, 'hi')", [chat], "anon"));
  const waiting = (await as(eve, "select request_conversation($1) id", [ana]))[0].id;
  await denied(send(eve, "hi", [mine], waiting));

  await as(ben, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [ben, ana]);
  await denied(send(ana, "hi", []));
  await denied(send(ben, "hi", []));
  await as(ben, "delete from blocks");

  const last = await upload(ana);
  await say(ana, "", [last]);
  await as(ben, "select end_alias_chat($1)", [alias]);
  assert.equal(await opens(ben, last), false, "whoever ends a chat leaves its photos too");
  assert.ok(await opens(ana, last));
  await denied(say(ana, "hi", [await upload(ana)]));
});

test("photos go with their message", async () => {
  const p = await upload(ana);
  const m = await send(ana, "", [p]);
  await as(ana, "delete from messages where id = $1", [m]);
  assert.equal(await opens(ana, p), false);
  await db.query("delete from auth.users where id = $1", [ana]);
  assert.equal((await db.query("select 1 from photos")).rows.length, 0);
});
