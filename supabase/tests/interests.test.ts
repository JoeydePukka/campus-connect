// Interests on profiles, on embedded Postgres.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";
import { migrations, supabase } from "./setup.ts";

const db = new PGlite();
type Row = Record<string, any>;
const [ana, ben, far, old] = [1, 2, 3, 4].map((n) => `00000000-0000-4000-8000-00000000000${n}`);
async function as(user: string | null, sql: string, params: unknown[] = [], role = "authenticated"): Promise<Row[]> {
  return db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [user ?? ""]);
    await tx.exec(`set local role ${role}`);
    return (await tx.query(sql, params)).rows as Row[];
  });
}
const denied = (p: Promise<unknown>, code = "42501") => assert.rejects(p, { code });
const choose = (as_: string | null, whose: string, keys: string, role?: string) =>
  as(as_, "update profiles set interests = $1::text[] where id = $2", [keys, whose], role);
const seen = async (by: string, whose: string) =>
  (await as(by, "select profile_interests($1) i", [whose]))[0].i;

before(async () => {
  await db.exec(supabase);
  const at = migrations.findIndex((m) => m.includes("add column interests"));
  for (const sql of migrations.slice(0, at)) await db.exec(sql);
  await db.query("insert into auth.users values ($1, $2)", [old, { display_name: "Old" }]);
  for (const sql of migrations.slice(at)) await db.exec(sql);
  for (const [id, n] of [[ana, "Ana"], [ben, "Ben"], [far, "Far"]]) await db.query("insert into auth.users values ($1, $2)", [id, { display_name: n }]);
  await db.exec("insert into campuses (code, name) values ('OTHER', 'Other')");
  await db.query("update profiles set campus_id = (select id from campuses where code = 'OTHER') where id = $1", [far]);
});

test("empty until the student chooses, and only the owner can", async () => {
  assert.deepEqual([await seen(ana, ana), await seen(old, old)], [[], []]);
  await choose(ana, ana, "{coffee,football}");
  assert.deepEqual(await seen(ana, ana), ["coffee", "football"]);
  await choose(ben, ana, "{anime}");
  assert.deepEqual(await seen(ana, ana), ["coffee", "football"]);
  await denied(choose(null, ana, "{anime}", "anon"));
  await db.query("update profiles set suspended_at = now() where id = $1", [ana]);
  await choose(ana, ana, "{anime}");
  await db.query("update profiles set suspended_at = null where id = $1", [ana]);
  assert.deepEqual(await seen(ana, ana), ["coffee", "football"]);
  await choose(ana, ana, "{}");
  assert.deepEqual(await seen(ana, ana), []);
});

test("at most six, all from the list, none twice", async () => {
  await choose(ana, ana, "{football,music,art,coffee,reading,travel}");
  for (const bad of ["{football,music,art,coffee,reading,travel,anime}", "{astrology}", "{Football}", "{music,music}",
    "{music,NULL}", '{""}', "{{music,art},{coffee,travel}}"]) {
    await denied(choose(ana, ana, bad), "23514");
  }
  await denied(as(ana, "update profiles set interests = null where id = $1", [ana]), "23502");
  assert.equal((await seen(ana, ana)).length, 6);
});

test("only the owner and accepted close friends read them", async () => {
  assert.equal((await seen(ana, ana)).length, 6);
  // The column itself is closed, whoever asks and however.
  for (const u of [ana, ben]) {
    await denied(as(u, "select interests from profiles where id = $1", [ana]));
    await denied(as(u, "select * from profiles where id = $1", [ana]));
    await denied(as(u, "select id from profiles where 'music' = any (interests)"));
    await denied(as(u, "update profiles set interests = '{}' where id = $1 returning interests", [u]));
  }
  await denied(as(null, "select profile_interests($1)", [ana], "anon"));
  assert.deepEqual(await as(null, "select profile_interests($1) i", [ana]), [{ i: [] }]);

  assert.deepEqual(await seen(ben, ana), [], "same campus, no friend");
  const ask = (await as(ben, "select send_friend_request($1) id", [ana]))[0].id;
  assert.deepEqual([await seen(ben, ana), await seen(ana, ben)], [[], []], "asked is not accepted");
  await as(ana, "select accept_friend_request($1)", [ask]);
  await choose(ben, ben, "{art}");
  assert.equal((await seen(ben, ana)).length, 6);
  assert.deepEqual(await seen(ana, ben), ["art"], "whoever asked");
  assert.deepEqual(await seen(old, ana), [], "a friend of nobody");

  // A block by either side closes both ways, and lifting it opens again.
  for (const [by, whom] of [[ana, ben], [ben, ana]]) {
    await as(by, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [by, whom]);
    assert.deepEqual([await seen(ben, ana), await seen(ana, ben)], [[], []]);
    await as(by, "delete from blocks where blocker_id = $1", [by]);
  }
  assert.equal((await seen(ben, ana)).length, 6);
  await db.query("update profiles set suspended_at = now() where id = $1", [ben]);
  assert.deepEqual(await seen(ben, ana), [], "suspended");
  await db.query("update profiles set suspended_at = null where id = $1", [ben]);
  // Another campus, even with a friendship from before.
  await db.query("insert into friend_requests (requester_id, recipient_id, status, responded_at) values ($1, $2, 'accepted', now())", [far, ana]);
  assert.deepEqual(await seen(far, ana), []);
});

test("a choice does not touch the biography or its translations", async () => {
  await as(ana, "update profiles set body = 'hi' where id = $1", [ana]);
  const version = async () => (await as(ana, "select version v from profiles where id = $1", [ana]))[0].v;
  const v = await version();
  await choose(ana, ana, "{singing}");
  assert.equal(await version(), v);
});

test("nothing else in the database returns them", async () => {
  const columns = (await db.query<Row>(`select table_name t from information_schema.columns
    where column_name = 'interests' or column_name like '%interest%'`)).rows;
  assert.deepEqual(columns, [{ t: "profiles" }]);
  const functions = (await db.query<Row>("select proname n from pg_proc p join pg_namespace s on s.oid = pronamespace where nspname in ('public', 'private') and prosrc ilike '%interest%'")).rows;
  assert.deepEqual(functions, [{ n: "profile_interests" }]);
});

test("the app and the database have the same list", () => {
  const dart = readFileSync(new URL("../../lib/features/profile/domain/interest.dart", import.meta.url), "utf8");
  const app = [...dart.matchAll(/^ {2}\w+\('(\w+)'\)[,;]/gm)].map((m) => m[1]);
  const list = migrations.find((m) => m.includes("function private.valid_interests"))!.match(/array\[([^\]]+)\]/)![1];
  assert.equal(app.length, 24);
  assert.deepEqual([...list.matchAll(/'(\w+)'/g)].map((m) => m[1]), app);
});
