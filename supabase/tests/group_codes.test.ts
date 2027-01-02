// Joining a group by QR code: who can make one, and when it stops working.
import assert from "node:assert/strict";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";
import { migrations, supabase } from "./setup.ts";

const db = new PGlite();
type Row = Record<string, any>;
const id = (n: number) => `00000000-0000-4000-8000-0000000000${n}`;
const [ana, ben, cai, dee, eve, boss] = [10, 11, 12, 13, 14, 15].map(id);
async function as(user: string | null, sql: string, params: unknown[] = [], role = "authenticated"): Promise<Row[]> {
  return db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [user ?? ""]);
    await tx.exec(`set local role ${role}`);
    return (await tx.query(sql, params)).rows as Row[];
  });
}
const denied = (p: Promise<unknown>) => assert.rejects(p, { code: "42501" });
const create = async (u: string, name: string, restricted = false) => {
  const made = (await as(u, "select create_group($1, '', $2) id", [name, restricted]))[0].id as string;
  // Takes it out of the limit of five a day.
  await db.query("update private.groups set created_at = created_at - interval '2 days' where id = $1", [made]);
  return made;
};
const code = async (u: string, g: string) => (await as(u, "select * from group_code($1)", [g]))[0].code as string;
const look = (u: string, c: string) => as(u, "select * from group_by_code($1)", [c]);
const scan = async (u: string, c: string) => (await as(u, "select join_group_by_code($1) id", [c]))[0].id as string;
const role = (u: string, g: string, who: string, r: string) => as(u, "select set_group_role($1, $2, $3)", [g, who, r]);
// A code that does not work says nothing and lets nobody in.
const dead = async (u: string, c: string) => {
  assert.deepEqual(await look(u, c), []);
  await denied(scan(u, c));
};

before(async () => {
  await db.exec(supabase);
  for (const sql of migrations) await db.exec(sql);
  for (const [n, u] of Object.entries({ ana, ben, cai, dee, eve, boss })) {
    await db.query("insert into auth.users (id, raw_user_meta_data, email) values ($1, $2, $3)",
      [u, { display_name: n, username: `${n}_1` }, `${n}@example.test`]);
  }
  await db.query("insert into private.admins (user_id) values ($1)", [boss]);
  await db.query("insert into private.restricted_group_creators (user_id) values ($1)", [ana]);
});

test("scan, look, join", async () => {
  const g = await create(ana, "Class of 2027", true);
  const c = await code(ana, g);
  assert.match(c, /^[0-9a-f]{32}$/);
  assert.equal(await code(ana, g), c, "the same one when opened again");
  const [seen] = await look(ben, c);
  assert.deepEqual([seen.id, seen.name, seen.restricted, seen.role, Number(seen.members)], [g, "Class of 2027", true, null, 1]);
  assert.deepEqual(await as(ben, "select * from group_details($1)", [g]), [], "looking is not joining");
  assert.equal(await scan(ben, c), g);
  assert.equal(await scan(ben, c), g, "twice does no harm");
  assert.equal((await look(ben, c))[0].role, "member");
  assert.equal(await scan(ana, c), g);
  assert.equal((await look(ana, c))[0].role, "owner", "scanning your own code changes nothing");
});

test("joining by code uses up an invitation", async () => {
  const g = await create(ana, "Invited", true);
  await as(ana, "select * from invite_to_group($1, array['ben_1'])", [g]);
  const told = async () => (await as(ben, "select kind from notifications where group_id = $1", [g])).map((n) => n.kind);
  assert.deepEqual(await told(), ["group_invite"]);
  await scan(ben, await code(ana, g));
  assert.deepEqual(await as(ana, "select * from group_invited($1)", [g]), []);
  assert.deepEqual(await told(), [], "and its notification");
});

test("any member shares a public group, only its admins an invitation-only one", async () => {
  const open = await create(ana, "Football");
  await scan(ben, await code(ana, open));
  const c = await code(ben, open);
  assert.notEqual(c, await code(ana, open));
  assert.equal(await scan(cai, c), open);

  const closed = await create(ana, "Lab", true);
  await scan(ben, await code(ana, closed));
  await denied(code(ben, closed));
  await role(ana, closed, ben, "moderator");
  await denied(code(ben, closed));
  await role(ana, closed, ben, "admin");
  const made = await code(ben, closed);
  assert.equal((await look(cai, made)).length, 1);
  await role(ana, closed, ben, "member");
  await dead(cai, made);

  for (const g of [open, closed]) await denied(code(dee, g));
  await denied(code(dee, id(99)));
});

test("a code ends after seven days, and a fresh one is given after a day", async () => {
  const g = await create(ana, "Old");
  const c = await code(ana, g);
  const age = (time: string) => db.query(`update private.group_codes set expires_at = expires_at - interval '${time}' where code = $1`, [c]);
  await age("25 hours");
  assert.notEqual(await code(ana, g), c);
  assert.equal((await look(ben, c)).length, 1, "the earlier one still works");
  await age("6 days");
  await dead(ben, c);
  await code(ana, g);
  assert.equal((await db.query("select 1 from private.group_codes where code = $1", [c])).rows.length, 0);
});

test("resetting ends every code of this group only", async () => {
  const [g, h] = [await create(ana, "Reset"), await create(ana, "Other")];
  const mine = await code(ana, g), other = await code(ana, h);
  await scan(ben, mine);
  const theirs = await code(ben, g);
  await denied(as(ben, "select reset_group_codes($1)", [g]));
  await as(ana, "select reset_group_codes($1)", [g]);
  await dead(cai, mine);
  await dead(cai, theirs);
  assert.equal((await look(cai, other)).length, 1);
  assert.equal((await look(cai, await code(ana, g))).length, 1);
});

test("someone removed does not get back in, nor do their codes work", async () => {
  const g = await create(ana, "Removed");
  const c = await code(ana, g);
  await scan(ben, c);
  const theirs = await code(ben, g);
  await as(ana, "select remove_group_member($1, $2)", [g, ben]);
  await dead(ben, c);
  await dead(cai, theirs);
  await as(ana, "select * from invite_to_group($1, array['ben_1'])", [g]);
  await as(ben, "select join_group($1)", [g]);
  assert.equal((await look(ben, c)).length, 1);
});

test("deleted groups, suspended students, hidden and signed-out accounts", async () => {
  const g = await create(ana, "Closing");
  const c = await code(ana, g);
  await denied(scan(boss, c));
  await db.query("update public.profiles set suspended_at = now() where id = $1", [eve]);
  await dead(eve, c);
  await scan(ben, c);
  const theirs = await code(ben, g);
  await db.query("update public.profiles set suspended_at = now() where id = $1", [ben]);
  await dead(cai, theirs);
  await db.query("update public.profiles set suspended_at = null where id = $1", [ben]);
  for (const sql of ["select * from group_by_code($1)", "select join_group_by_code($1)"]) await denied(as(null, sql, [c], "anon"));
  await denied(as(cai, "select * from private.group_codes"));
  await denied(as(cai, "select private.code_group($1)", [c]));
  for (const wrong of ["", "x", c.toUpperCase(), g]) await dead(cai, wrong);
  await as(ana, "select delete_group($1)", [g]);
  await dead(cai, c);
});
