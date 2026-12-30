import assert from "node:assert/strict";
import { before, test } from "node:test";
import { crc32, deflateSync } from "node:zlib";
import { PGlite } from "@electric-sql/pglite";
import { PhotoError } from "../functions/photos/core.ts";
import { clean, MAX_BYTES, wanted } from "../functions/stickers/core.ts";
import { migrations, supabase } from "./setup.ts";

// ---------------------------------------------------------------- pictures

const chunk = (name: string, data: Uint8Array | string = "") => {
  const body = Buffer.concat([Buffer.from(name), Buffer.from(data as string)]);
  const size = Buffer.alloc(4), sum = Buffer.alloc(4);
  size.writeUInt32BE(body.length - 4);
  sum.writeUInt32BE(crc32(body));
  return Buffer.concat([size, body, sum]);
};
const header = (width: number, height: number) => {
  const b = Buffer.alloc(13);
  b.writeUInt32BE(width); b.writeUInt32BE(height, 4); b.set([8, 6], 8);
  return chunk("IHDR", b);
};
const sign = Buffer.from([0x89, 0x50, 0x4e, 0x47, 13, 10, 26, 10]);
const picture = chunk("IDAT", deflateSync(Buffer.alloc(100)));
const png = (...parts: Buffer[]) => new Uint8Array(Buffer.concat([sign, ...parts]));
const plain = png(header(20, 10), picture, chunk("IEND"));

test("a PNG keeps its picture and loses everything that could identify someone", () => {
  const out = clean(png(header(20, 10), chunk("tEXt", "Author\0secret"), chunk("eXIf", "GPS secret"),
    chunk("tIME", "secret"), chunk("acTL", "secret"), picture, chunk("fdAT", "secret"), chunk("IEND"), Buffer.from("secret")));
  assert.deepEqual([out.type, out.width, out.height], ["image/png", 20, 10]);
  assert.deepEqual(out.bytes, plain);
});

test("refuses what is not a whole, small picture", () => {
  const broken = plain.slice();
  broken[broken.length - 20] ^= 1;
  for (const [why, input] of Object.entries({
    empty: new Uint8Array(), html: new TextEncoder().encode("<svg onload=x>"), gif: new TextEncoder().encode("GIF89a"),
    wide: png(header(513, 10), picture, chunk("IEND")), none: png(header(20, 10), chunk("IEND")),
    zero: png(header(0, 10), picture, chunk("IEND")), late: png(picture, header(20, 10), chunk("IEND")),
    twice: png(header(20, 10), header(20, 10), picture, chunk("IEND")), broken,
    unknown: png(header(20, 10), chunk("ABCD"), picture, chunk("IEND")), big: new Uint8Array(MAX_BYTES + 1),
  })) assert.throws(() => clean(input), PhotoError, why);
  for (let n = 0; n < plain.length; n++) assert.throws(() => clean(plain.subarray(0, n)), PhotoError, `${n} bytes`);
});

test("only well-formed questions are looked up", () => {
  const id = "00000000-0000-4000-8000-000000000001";
  assert.deepEqual(wanted(new URLSearchParams({ type: "own", id })), { type: "own", id });
  for (const q of [{ type: "message", id }, { type: "own", id: "1" }, { type: "own", id: `${id}/../x` }, { id }, {}]) {
    assert.equal(wanted(new URLSearchParams(q as Record<string, string>)), null);
  }
});

// ---------------------------------------------------------------- database

const db = new PGlite();
const [ana, ben, eve, out] = [1, 2, 3, 4].map((n) => `00000000-0000-4000-8000-00000000000${n}`);
type Row = Record<string, any>;
const as = (user: string | null, sql: string, params: unknown[] = [], role = "authenticated"): Promise<Row[]> =>
  db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [user ?? ""]);
    await tx.exec(`set local role ${role}`);
    return (await tx.query(sql, params)).rows as Row[];
  });
const server = (sql: string, params: unknown[] = []) => as(null, sql, params, "service_role");
const denied = (p: Promise<unknown>, code = "42501") => assert.rejects(p, { code });

/// What the function does with an accepted upload.
const add = async (user: string) => {
  const { id } = (await server("select claim_sticker_upload($1, 300, 200) id", [user]))[0];
  await server("insert into storage.objects (bucket_id, name, metadata) values ('stickers', $1, '{\"size\": 1000}')", [id]);
  await server("select keep_sticker($1, $2)", [user, id]);
  return id as string;
};
const mine = async (user: string) => (await as(user, "select * from my_stickers()")).map((r) => r.id);
const post = async (user: string) => (await as(user, "select create_post('a post') id"))[0].id as string;
const thread = async (user: string) => (await as(user, "select create_anonymous_thread('a discussion') id"))[0].id as string;
const comment = async (user: string, on: string, sticker: string | null, body = "", parent: string | null = null) =>
  (await as(user, "select add_comment(p_post => $1, p_body => $2, p_parent => $3, p_sticker => $4) id",
    [on, body, parent, sticker]))[0].id as string;
const whisper = async (user: string, on: string, sticker: string | null, body = "", parent: string | null = null) =>
  (await as(user, "select add_anonymous_comment(p_thread => $1, p_body => $2, p_parent => $3, p_sticker => $4) id",
    [on, body, parent, sticker]))[0].id as string;
const file = async (type: string, id: string) =>
  (await server("select sent_sticker_file($1, $2) f", [type, id]))[0].f as string | null;

before(async () => {
  await db.exec(supabase);
  for (const sql of migrations) await db.exec(sql);
  for (const u of [ana, ben, eve, out]) {
    await db.query("insert into auth.users values ($1, $2)", [u, { display_name: "Student" }]);
  }
  await db.query("insert into campuses (code, name) values ('OTHER', 'Other')");
  await db.query("update profiles set campus_id = (select id from campuses where code='OTHER') where id = $1", [out]);
});

test("a sticker can be sent alone or with words, under a name and under an alias", async () => {
  const own = await add(ana), p = await post(ben), t = await thread(ben);
  const shown = { width: 300, height: 200 };
  for (const [view, id, sticker, body] of [
    ["comment_feed", await comment(ana, p, "hello"), { pack: "hello" }, ""],
    ["comment_feed", await comment(ana, p, own, "look"), shown, "look"],
    ["anonymous_comment_feed", await whisper(ana, t, "tea"), { pack: "tea" }, ""],
    ["anonymous_comment_feed", await whisper(ana, t, own, "look"), shown, "look"],
  ] as const) {
    const [row] = await as(ben, `select body, sticker from ${view} where id = $1`, [id]);
    assert.deepEqual(row, { body, sticker });
  }
  // As a reply too, and the text of a comment can still be edited.
  const parent = await comment(ben, p, null, "question");
  const reply = await comment(ana, p, "haha", "yes", parent);
  await as(ana, "select edit_content('comment', $1, 1, 'no')", [reply]);
  assert.deepEqual(await as(ben, "select body, parent_id, sticker from comment_feed where id = $1", [reply]),
    [{ body: "no", parent_id: parent, sticker: { pack: "haha" } }]);
  assert.equal((await db.query("select 1 from notifications where user_id = $1 and kind = 'reply'", [ben])).rows.length, 1);
});

test("nothing is sent empty, and an app without stickers keeps working", async () => {
  const p = await post(ben), t = await thread(ben);
  for (const body of ["", "  "]) {
    await denied(comment(ana, p, null, body), "23514");
    await denied(whisper(ana, t, null, body), "23514");
  }
  await denied(comment(ana, p, "hello", "   "), "23514");
  await denied(comment(ana, p, "hello", "x".repeat(1001)), "23514");
  await as(ana, "select add_comment(p_post => $1, p_body => 'old', p_parent => null, p_photos => '{}')", [p]);
  await as(ana, "select add_anonymous_comment(p_thread => $1, p_body => 'old', p_parent => null, p_photos => '{}', p_key => null)", [t]);
});

test("posts, discussions and direct writes cannot carry a sticker", async () => {
  for (const table of ["posts", "anonymous_threads", "messages", "alias_messages"]) {
    const { rows } = await db.query("select 1 from information_schema.columns where table_name = $1 and column_name = 'sticker'", [table]);
    assert.equal(rows.length, 0, table);
  }
  await denied(as(ana, "select create_anonymous_thread(p_body => 'x', p_sticker => 'hello')"), "42883");
  const p = await post(ana);
  await denied(as(ana, `insert into post_comments (post_id, body, sticker) values ($1, 'x', '{"pack":"x"}')`, [p]));
});

test("a collection belongs to its owner alone", async () => {
  const own = await add(ana), p = await post(ana), t = await thread(ana);
  assert.ok((await mine(ana)).includes(own));
  assert.deepEqual(await mine(ben), []);
  assert.equal((await server("select own_sticker_file($1, $2) f", [ben, own]))[0].f, null);
  // Knowing the id is not enough to send, remove or open it.
  await denied(comment(ben, p, own), "P0411");
  await denied(whisper(ben, t, own), "P0411");
  await as(ben, "select remove_sticker($1)", [own]);
  assert.ok((await mine(ana)).includes(own));
  assert.equal((await as(ana, "select * from storage.objects")).length, 0, "not even the owner, directly");
  for (const gone of ["not-a-sticker", "00000000-0000-4000-8000-0000000000ff"]) {
    await denied(comment(ana, p, gone), "P0411");
  }
  await denied(as(null, "select * from my_stickers()", [], "anon"));
  for (const table of ["sticker_files", "sticker_collection", "sent_stickers", "sticker_uploads", "pack_stickers"]) {
    await denied(as(ana, `select * from private.${table}`));
  }
  for (const call of [`claim_sticker_upload('${ana}', 1, 1)`, `keep_sticker('${ana}', '${own}')`, "leftover_stickers()",
    `sent_sticker_file('comment', '${own}')`, `own_sticker_file('${ana}', '${own}')`, "private.sticker_for('hello')",
    `private.attach_sticker('comment', '${own}', 'x', '{}')`]) {
    await denied(as(ana, `select ${call}`));
  }
});

test("the same picture under a name and under an alias cannot be matched by id", async () => {
  const own = await add(eve), p = await post(ben), t = await thread(ben);
  const named = await comment(eve, p, own), hidden = await whisper(eve, t, own);
  assert.equal(await file("comment", named), own);
  assert.equal(await file("anonymous_comment", hidden), own);
  const seen = JSON.stringify([
    await as(ben, "select * from post_comments"), await as(ben, "select * from anonymous_comments"),
    await as(ben, "select * from comment_feed"), await as(ben, "select * from anonymous_comment_feed"),
    await as(ben, "select * from notifications"),
  ]);
  assert.ok(seen.includes(named) && seen.includes(hidden));
  assert.ok(!seen.includes(own));
  assert.ok(!JSON.stringify(await as(ben, "select * from anonymous_comment_feed where id = $1", [hidden])).includes(eve));
});

test("a sticker is readable exactly where its comment is", async () => {
  const p = await post(ana), t = await thread(ana);
  const named = await comment(ben, p, await add(ben)), hidden = await whisper(ben, t, "wow");
  const reads = async (user: string, table: string, id: string) =>
    (await as(user, `select id from ${table} where id = $1`, [id])).length === 1;
  assert.ok(await reads(eve, "post_comments", named));
  assert.ok(!await reads(out, "post_comments", named), "another campus");
  assert.ok(!await reads(out, "anonymous_comments", hidden), "another campus");
  await as(eve, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [eve, ben]);
  assert.ok(!await reads(eve, "post_comments", named), "blocked");
  assert.ok(await reads(eve, "anonymous_comments", hidden), "a gap would show who the alias is");
  await as(eve, "delete from blocks where blocked_id = $1", [ben]);
});

test("removing a sticker keeps the comments that show it; the file goes with the last one", async () => {
  await db.exec("insert into private.push_config (function_url) values ('https://x.test/functions/v1/push')").catch(() =>
    db.exec("update private.push_config set function_url = 'https://x.test/functions/v1/push'"));
  const own = await add(ana), unused = await add(ana), p = await post(ben);
  const c = await comment(ana, p, own);
  for (const s of [own, unused]) await as(ana, "select remove_sticker($1)", [s]);
  assert.ok(!(await mine(ana)).includes(own));
  await denied(comment(ana, p, own), "P0411");
  assert.equal(await file("comment", c), own);

  const sweep = async () => {
    await db.exec("update private.sticker_files set created_at = now() - interval '2 hours'");
    await db.exec("update storage.objects set created_at = now() - interval '2 hours'");
    await db.exec("delete from net.calls; select private.sweep_stickers()");
    return (await server("select leftover_stickers() n")).map((r) => r.n);
  };
  assert.deepEqual(await sweep(), [unused]);
  assert.deepEqual((await db.query<Row>("select url from net.calls")).rows, [{ url: "https://x.test/functions/v1/stickers?sweep=1" }]);
  await as(ana, "select delete_content('comment', $1)", [c]);
  assert.equal(await file("comment", c), null);
  assert.deepEqual((await sweep()).sort(), [own, unused].sort());
});

test("a deleted comment that keeps its place loses its sticker, and so do whole conversations", async () => {
  const own = await add(ben);
  const p = await post(ana), t = await thread(ana);
  for (const [type, view, id, answer] of [
    ["comment", "comment_feed", await comment(ben, p, own), (c: string) => comment(ana, p, "haha", "", c)],
    ["anonymous_comment", "anonymous_comment_feed", await whisper(ben, t, own), (c: string) => whisper(ana, t, "haha", "", c)],
  ] as const) {
    await answer(id);
    await as(ben, "select delete_content($1, $2)", [type, id]);
    assert.deepEqual(await as(ana, `select deleted, body, sticker from ${view} where id = $1`, [id]),
      [{ deleted: true, body: "", sticker: null }]);
    assert.equal(await file(type, id), null);
  }
  const last = [await comment(ben, p, own), await whisper(ben, t, own)];
  await as(ana, "select delete_content('post', $1)", [p]);
  await as(ana, "select delete_content('anonymous_thread', $1)", [t]);
  assert.equal((await db.query("select 1 from private.sent_stickers where content_id = any ($1)", [last])).rows.length, 0);
});

test("a reported sticker stays for the moderator, also after its owner removes it", async () => {
  const own = await add(ben), c = await comment(ben, await post(ana), own);
  await as(eve, "insert into reports (content_type, content_id, reason) values ('comment', $1, 'harassment')", [c]);
  await as(ben, "select remove_sticker($1)", [own]);
  await denied(as(ben, "select delete_content('comment', $1)", [c]), "P0423");
  assert.equal(await file("comment", c), own);
});

test("sending the same anonymous sticker again does not comment twice", async () => {
  const t = await thread(ana), key = "00000000-0000-4000-8000-0000000000aa";
  const send = () => as(ben, "select add_anonymous_comment(p_thread => $1, p_body => '', p_key => $2, p_sticker => 'cheer') id", [t, key]);
  assert.deepEqual(await send(), await send());
  assert.equal((await as(ana, "select 1 from anonymous_comments where thread_id = $1", [t])).length, 1);
});

test("the sticker used last comes first", async () => {
  const [a, b] = [await add(eve), await add(eve)], p = await post(eve);
  await comment(eve, p, a);
  assert.equal((await mine(eve))[0], a);
  await comment(eve, p, b);
  assert.equal((await mine(eve))[0], b);
});

test("limits: a day's uploads, the size of a collection, and the whole app", async () => {
  const claim = (user = out) => server("select claim_sticker_upload($1, 10, 10)", [user]);
  await db.query("insert into private.sticker_uploads (user_id) select $1 from generate_series(1, 29)", [out]);
  await claim();
  await denied(claim(), "P0429");
  await db.query("update private.sticker_uploads set created_at = now() - interval '25 hours' where user_id = $1", [out]);
  await claim();
  await db.query(`with f as (insert into private.sticker_files (width, height) select 1, 1 from generate_series(1, 60) returning id)
                  insert into private.sticker_collection (user_id, file_id) select $1, id from f`, [out]);
  await denied(claim(), "P0414");
  await server("insert into storage.objects (bucket_id, name, metadata) values ('photos', 'big', '{\"size\": 800000001}')");
  await denied(claim(ana), "P0507");
  await db.exec("delete from storage.objects where name = 'big'");
  await db.query("update profiles set suspended_at = now() where id = $1", [eve]);
  await denied(claim(eve));
  await db.query("update profiles set suspended_at = null where id = $1", [eve]);
});

test("after an account is deleted its anonymous stickers stay and name nobody", async () => {
  const own = await add(eve), c = await whisper(eve, await thread(ana), own);
  await db.query("delete from auth.users where id = $1", [eve]);
  assert.equal(await file("anonymous_comment", c), own);
  assert.equal((await db.query("select 1 from private.sticker_collection where user_id = $1", [eve])).rows.length, 0);
});
