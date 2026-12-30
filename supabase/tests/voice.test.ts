// Voice messages: the format, and who may send and open them.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { before, test } from "node:test";
import { runInNewContext } from "node:vm";
import { PGlite } from "@electric-sql/pglite";
import { secondsOf } from "../functions/photos/voice.ts";
import { migrations, supabase } from "./setup.ts";

const window: Record<string, any> = {};
runInNewContext(readFileSync(new URL("../../web/voice/voice.js", import.meta.url), "utf8"),
  { window, navigator: {}, Uint8Array, DataView, ArrayBuffer });
const { encode, decode } = window.campusConnectVoice;
const tone = (seconds: number, loud = 0.8) =>
  Float32Array.from({ length: seconds * 16000 }, (_, i) => loud * Math.sin((i * 2 * Math.PI * 300) / 16000));

test("what is recorded in the browser is what others hear, and the server accepts it", () => {
  const sound = tone(3);
  const file = encode(sound);
  assert.equal(file.length, 4 + 3 * 8000);
  assert.equal(secondsOf(file), 3);
  const wav = decode(file);
  const view = new DataView(wav.buffer);
  assert.equal(view.getUint32(24, true), 16000);
  assert.equal(wav.length, 44 + 3 * 32000);
  let error = 0, power = 0;
  for (let i = 1000; i < sound.length; i++) {
    const wanted = (sound[i] / 0.8) * 0.9, heard = view.getInt16(44 + i * 2, true) / 32767;
    error += (wanted - heard) ** 2;
    power += wanted ** 2;
  }
  assert.ok(power / error > 300, `noise is ${error / power}`); // 25 dB
});

test("silence, clipping and long recordings stay within bounds", () => {
  assert.ok(decode(encode(new Float32Array(16000))).length > 44);
  assert.ok(decode(encode(tone(1, 5))).length > 44);
  assert.equal(secondsOf(encode(tone(125))), 120);
});

test("the server refuses anything else", () => {
  const good = encode(tone(1));
  assert.equal(secondsOf(new Uint8Array()), null);
  assert.equal(secondsOf(good.slice(0, 2000)), null);
  assert.equal(secondsOf(good.slice(1)), null);
  assert.equal(secondsOf(new Uint8Array([0xff, 0xd8, ...new Array(9000).fill(0)])), null);
  const long = new Uint8Array(4 + 120 * 8000 + 1);
  long.set(good.slice(0, 4));
  assert.equal(secondsOf(long), null);
});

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
const [ana, ben, eve] = [1, 2, 3].map((n) => `00000000-0000-4000-8000-0000000000a${n}`);
let chat: string, alias: string;
const upload = async (user: string, seconds = 7) => {
  const id = (await as(null, "select claim_voice_upload($1, $2) id", [user, seconds], "service_role"))[0].id as string;
  await db.query("insert into storage.objects (bucket_id, name, metadata) values ('voice', $1, '{\"size\": 1000}')", [`${id}.bin`]);
  return id;
};
const opens = async (user: string | null, id: string) =>
  (await as(user, "select 1 from storage.objects where name = $1", [`${id}.bin`])).length === 1;
const send = (user: string, voice: string | null, body = "", photos: string[] = []) =>
  as(user, "select send_message($1, $2, $3, null, $4) id", [chat, body, photos, voice]);
const say = (user: string, voice: string | null, body = "") =>
  as(user, "select send_alias_message(p_chat => $1, p_body => $2, p_voice => $3) id", [alias, body, voice]);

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

test("only the two students of a chat can open its voice messages", async () => {
  const [named, hidden] = [await upload(ana), await upload(ana, 9)];
  await send(ana, named);
  await say(ana, hidden);
  assert.deepEqual((await as(ben, "select body, voice from messages"))[0], { body: "", voice: { id: named, seconds: 7 } });
  assert.deepEqual((await as(ben, "select voice from alias_chat_messages($1)", [alias]))[0], { voice: { id: hidden, seconds: 9 } });
  for (const v of [named, hidden]) {
    assert.ok(await opens(ana, v) && await opens(ben, v));
    assert.equal(await opens(eve, v) || await opens(null, v), false);
  }
  assert.equal((await as(eve, "select 1 from voice_notes")).length, 0);
  const seen = await as(ben, "select * from voice_notes");
  assert.deepEqual(Object.keys(seen[0]).sort(), ["id", "message_id"]);
  const rows = await as(ben, "select last_body, last_voice, unread from my_chat_summaries()");
  assert.deepEqual(rows, [{ last_body: "", last_voice: true, unread: 1 }, { last_body: "", last_voice: true, unread: 1 }]);
});

test("a voice message stands alone, is used once and by its owner", async () => {
  const mine = await upload(ana);
  const photo = (await as(null, "select claim_photo_upload($1, 80, 60) id", [ana], "service_role"))[0].id;
  await assert.rejects(send(ana, mine, "words"), { code: "23514" });
  await assert.rejects(send(ana, mine, "", [photo]), { code: "23514" });
  await assert.rejects(send(ana, null), { code: "23514" });
  await assert.rejects(say(ana, null, "  "), { code: "23514" });
  await assert.rejects(send(ben, mine), { code: "P0412" });
  await send(ana, mine);
  await assert.rejects(say(ana, mine), { code: "P0412" });
  await denied(as(ana, "insert into messages (conversation_id, body, voice) values ($1, '', '{}')", [chat]));
  await denied(as(ana, "select claim_voice_upload($1, 5)", [ana]));
  // Calls from the app as it was before.
  await as(ana, "insert into messages (conversation_id, body) values ($1, 'plain')", [chat]);
  await as(ana, "select send_alias_message(p_chat => $1, p_body => 'plain', p_reply_to => null)", [alias]);
  assert.equal((await as(ben, "select last_voice from my_chat_summaries()")).some((r) => r.last_voice), false);
});

test("strangers, blocks, suspension and ended chats", async () => {
  await denied(send(eve, await upload(eve)));
  const v = await upload(ana);
  await as(ben, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [ben, ana]);
  await denied(send(ana, v));
  await as(ben, "delete from blocks");
  await say(ana, v);
  await as(ben, "select end_alias_chat($1)", [alias]);
  assert.equal(await opens(ben, v), false);
  assert.ok(await opens(ana, v));
  await denied(say(ana, await upload(ana)));
  await db.query("update profiles set suspended_at = now() where id = $1", [eve]);
  await denied(upload(eve));
});

test("files without a message are cleared out, others kept", async () => {
  const [kept, unsent] = [await upload(ben), await upload(ben)];
  const id = (await send(ben, kept))[0].id;
  const left = async () => (await as(null, "select leftover_voice() n", [], "service_role")).map((r) => r.n);
  assert.deepEqual(await left(), []);
  await db.query("update storage.objects set created_at = now() - interval '2 hours'");
  assert.ok((await left()).includes(`${unsent}.bin`) && !(await left()).includes(`${kept}.bin`));
  await as(ben, "delete from messages where id = $1", [id]);
  assert.ok((await left()).includes(`${kept}.bin`));
});

test("at most 60 a day", async () => {
  await db.query("insert into private.voice_uploads (user_id, seconds) select $1, 5 from generate_series(1, 60)", [ben]);
  await assert.rejects(upload(ben), { code: "P0429" });
});
