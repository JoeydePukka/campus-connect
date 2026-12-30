// @username in comments on posts, on embedded Postgres.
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
const denied = (p: Promise<unknown>, code = "42501") => assert.rejects(p, { code });

let next = 0;
async function student(username: string): Promise<string> {
  const id = `00000000-0000-4000-8000-${String(++next).padStart(12, "0")}`;
  await db.query("insert into auth.users values ($1, $2)", [id, { display_name: username, preferred_language: "en", username }]);
  await db.query("update profiles set username = coalesce(username, $2) where id = $1", [id, username]);
  return id;
}
const post = async (u: string) => (await as(u, "select create_post('p') id"))[0].id as string;
const say = async (u: string, p: string, body: string, parent: string | null = null) =>
  (await as(u, "select add_comment($1, $2, $3) id", [p, body, parent]))[0].id as string;
const found = async (u: string, c: string) =>
  (await as(u, "select mentions m from comment_feed where id = $1", [c]))[0].m;
const bells = async (u: string, c: string) =>
  (await as(u, "select kind from notifications where comment_id = $1 order by kind", [c])).map((r) => r.kind);
const block = (a: string, b: string) =>
  as(a, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [a, b]);

before(async () => {
  await db.exec(supabase);
  for (const sql of migrations) await db.exec(sql);
});

test("found by the server, only for those under the same post", async () => {
  const [ada, bob, cat, dan] = [await student("ada_1"), await student("bob"), await student("cat"), await student("dan")];
  const p = await post(ada);
  await say(dan, await post(bob), "only elsewhere");
  assert.deepEqual(await found(cat, await say(bob, p, "@cat @dan @bob @nobody mail@ada_1 @ada_1x @ada @ada_")), []);
  await say(cat, p, "hi");
  assert.deepEqual(await found(cat, await say(bob, p, "你好@cat，@ADA_1! @cat")), ["ada_1", "cat"]);

  // The author and the person answered each hear once, about the mention.
  const parent = await say(cat, p, "question");
  const both = await say(bob, p, "@ada_1 @cat look", parent);
  assert.deepEqual([await bells(ada, both), await bells(cat, both), await bells(bob, both)], [["mention"], ["mention"], []]);
  const [row] = await as(cat, "select actor_id, post_id from notifications where comment_id = $1", [both]);
  assert.deepEqual(row, { actor_id: bob, post_id: p });

  // Without a mention, everything is as before.
  const plain = await say(bob, p, "plain", parent);
  assert.deepEqual([await bells(ada, plain), await bells(cat, plain)], [["comment"], ["reply"]]);
  const one = await say(bob, p, "@cat", null);
  assert.deepEqual([await bells(ada, one), await bells(cat, one)], [["comment"], ["mention"]]);
});

test("editing tells only those it adds, deleting takes it back", async () => {
  const [eli, fay, gus] = [await student("eli"), await student("fay"), await student("gus")];
  const p = await post(eli);
  await say(fay, p, "hi");
  const c = await say(gus, p, "@eli typo");
  await as(gus, "select edit_content('comment', $1, 1, '@eli @fay fixed')", [c]);
  assert.deepEqual(await found(eli, c), ["eli", "fay"]);
  assert.deepEqual([await bells(eli, c), await bells(fay, c)], [["mention"], ["mention"]]);
  // A placeholder stays because of the answer.
  await say(fay, p, "answer", c);
  await as(gus, "select delete_content('comment', $1)", [c]);
  assert.deepEqual(await found(eli, c), []);
  assert.deepEqual([await bells(eli, c), await bells(fay, c)], [[], []]);
  // Whoever has nothing left under the post can no longer be mentioned.
  assert.deepEqual(await found(eli, await say(fay, p, "@gus come back")), []);
});

test("blocks stop mentions in both directions", async () => {
  const [hal, ivy, jon] = [await student("hal"), await student("ivy"), await student("jon")];
  const p = await post(hal);
  await say(ivy, p, "hi"); await say(jon, p, "hi");
  await block(ivy, jon);
  for (const [from, to, name] of [[jon, ivy, "ivy"], [ivy, jon, "jon"]]) {
    const c = await say(from, p, `@${name}`);
    assert.deepEqual(await found(hal, c), []);
    assert.deepEqual(await bells(to, c), []);
  }
  // Someone who can no longer open the post is not called to it.
  const kim = await student("kim");
  await say(kim, p, "hi");
  await block(hal, kim);
  const c = await say(jon, p, "@kim");
  assert.equal((await db.query("select 1 from notifications where comment_id = $1 and user_id = $2", [c, kim])).rows.length, 0);
});

test("at most five a comment and twenty in ten minutes", async () => {
  const writer = await student("writer");
  const p = await post(writer);
  const names = ["p_one", "p_two", "p_three", "p_four", "p_five", "p_six"];
  for (const n of names) await say(await student(n), p, "here");
  const at = names.map((n) => `@${n}`);
  await denied(say(writer, p, at.join(" ")), "P0413");
  for (let i = 0; i < 4; i++) await say(writer, p, at.slice(0, 5).join(" "));
  await denied(say(writer, p, "@p_one once more"), "P0429");
  await say(writer, p, "without one");
  await db.exec("update post_comments set created_at = created_at - interval '11 minutes'");
  await say(writer, p, "@p_one later");
});

test("nobody writes mentions or their notifications directly", async () => {
  const [lea, max] = [await student("lea"), await student("max")];
  const p = await post(lea);
  const c = await say(max, p, "hi");
  await denied(as(max, "update post_comments set mentions = '{lea}' where id = $1", [c]));
  await denied(as(max, "insert into post_comments (post_id, body, mentions) values ($1, 'x', '{lea}')", [p]));
  await denied(as(max, "insert into notifications (user_id, actor_id, kind, post_id, comment_id) values ($1, $2, 'mention', $3, $4)", [lea, max, p, c]));
  await denied(as(max, "select private.notify_named_mentions($1, $2, '{lea}')", [c, p]));
});
