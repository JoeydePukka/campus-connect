// The admin page's data: who gets it, and what is in it. On embedded Postgres.
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";
import { migrations, supabase } from "./setup.ts";

const db = new PGlite();
type Row = Record<string, any>;
const id = (n: number) => `00000000-0000-4000-8000-0000000000${n}`;
const [boss, ana, ben, old] = [10, 11, 12, 13].map(id);
async function as(user: string | null, sql: string, params: unknown[] = [], role = "authenticated"): Promise<Row[]> {
  return db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [user ?? ""]);
    await tx.exec(`set local role ${role}`);
    return (await tx.query(sql, params)).rows as Row[];
  });
}
const denied = (p: Promise<unknown>) => assert.rejects(p, { code: "42501" });
const count = async (sql: string) => (await db.query<Row>(`select count(*)::int n from ${sql}`)).rows[0].n;
const join = (u: string, email: string, daysAgo = 0) => db.query(
  "insert into auth.users (id, raw_user_meta_data, email, created_at) values ($1, $2, $3, now() - make_interval(days => $4))",
  [u, { display_name: "Student", username: email.split("@")[0], is_admin: true, role: "admin" }, email, daysAgo]);
const signIn = (u: string) => db.query("insert into auth.sessions (id, user_id) values (gen_random_uuid(), $1)", [u]);
const calls = ["select admin_overview()", "select * from admin_users()", "select * from admin_sign_ins()"];

before(async () => {
  await db.exec(supabase);
  const at = migrations.findIndex((m) => m.includes("private.admins"));
  for (const sql of migrations.slice(0, at)) await db.exec(sql);
  await join(old, "old_one@example.test", 40);
  for (const sql of migrations.slice(at)) await db.exec(sql);
  await join(boss, "boss@example.test", 30);
  await join(ana, "ana@example.test", 3);
  await join(ben, "ben_100@example.test");
  // As in the documentation.
  await db.exec("insert into private.admins (user_id) select id from public.profiles where username = 'boss'");
});

test("others get nothing, whatever they call and whatever they say they are", async () => {
  for (const sql of calls) {
    await denied(as(ana, sql));
    await denied(as(null, sql));
    await denied(as(null, sql, [], "anon"));
    await denied(as(boss, sql, [], "service_role"));
  }
  assert.equal((await as(ana, "select am_admin() a"))[0].a, false);
  await denied(as(null, "select am_admin()", [], "anon"));
  for (const t of ["admins", "admin_log", "sign_ins", "sign_ins_since", "presence"]) {
    for (const [u, role] of [[ana, "authenticated"], [boss, "authenticated"], [null, "anon"]] as const) {
      await denied(as(u, `select * from private.${t}`, [], role));
    }
  }
  await denied(as(ana, "insert into private.admins (user_id) values ($1)", [ana]));
  await denied(as(boss, "insert into private.admins (user_id) values ($1)", [ana]));
  assert.equal(await count("private.admin_log"), 0, "a refusal is not a look");
});

test("no function makes an admin", async () => {
  const names = (await db.query<Row>(`select proname n from pg_proc p join pg_namespace s on s.oid = pronamespace
    where nspname in ('public', 'private') and prosrc ~* '(insert into|update|delete from)\\s+private\\.admins'`)).rows;
  assert.deepEqual(names, []);
});

test("an admin sees accounts, and each look is recorded without the words", async () => {
  assert.equal((await as(boss, "select am_admin() a"))[0].a, true);
  const rows = await as(boss, "select * from admin_users()");
  assert.deepEqual(Object.keys(rows[0]).sort(), ["created_at", "email", "last_sign_in_at", "total", "username"]);
  assert.deepEqual(rows.map((r) => r.username), ["ben_100", "ana", "boss", "old_one"]);
  assert.equal(Number(rows[0].total), 4);
  assert.equal(rows[0].last_sign_in_at, null, "unknown stays unknown");
  await as(boss, "select * from admin_users('secret words')");
  const log = (await db.query<Row>("select * from private.admin_log")).rows;
  assert.equal(log.length, 2);
  assert.ok(log.every((r) => r.admin_id === boss && r.looked_at === "users"));
  assert.ok(!JSON.stringify(log).includes("secret"));
});

test("search and order; signs of a pattern are only letters", async () => {
  const find = async (q: string | null) => (await as(boss, "select username u from admin_users($1, 'username', false)", [q])).map((r) => r.u);
  assert.deepEqual(await find("ANA@exa"), ["ana"]);
  assert.deepEqual(await find("@ben"), ["ben_100"]);
  assert.deepEqual(await find("%"), []);
  assert.deepEqual(await find("n_1"), ["ben_100"]);
  assert.deepEqual(await find(null), ["ana", "ben_100", "boss", "old_one"]);
  assert.deepEqual(await find("' or true --"), []);
  await db.query("update auth.users set last_sign_in_at = now() where id = $1", [ana]);
  const order = async (sort: string, down: boolean) => (await as(boss, "select username u from admin_users('', $1, $2)", [sort, down])).map((r) => r.u);
  assert.equal((await order("signed_in", true))[0], "ana");
  assert.equal((await order("signed_in", false))[0], "ana", "unknown is always last");
  assert.deepEqual(await order("email", true), ["old_one", "boss", "ben_100", "ana"]);
  await assert.rejects(order("raw_user_meta_data", true), { code: "22023" });
});

test("sign-ins are recorded from now on; earlier ones are marked", async () => {
  await signIn(ana);
  const rows = await as(boss, "select * from admin_sign_ins()");
  assert.deepEqual(Object.keys(rows[0]).sort(), ["at", "earlier", "email", "recorded_since", "total", "username"]);
  assert.equal(rows[0].username, "ana");
  assert.deepEqual(rows.filter((r) => r.earlier).map((r) => r.username), ["old_one"]);
  for (const r of rows) for (const t of [r.at, r.recorded_since]) assert.equal(t.getTime() % 3600000, 0, "to the hour");
  // Signing out does not take it away; 90 days or the account's end do.
  await db.query("delete from auth.sessions where user_id = $1", [ana]);
  assert.equal(await count(`private.sign_ins where user_id = '${ana}'`), 2);
  await db.query("update private.sign_ins set at = now() - interval '91 days' where user_id = $1", [ana]);
  await signIn(ben);
  assert.equal(await count(`private.sign_ins where user_id = '${ana}'`), 0);
  await db.query("delete from auth.users where id = $1", [old]);
  assert.equal(await count("private.sign_ins where earlier"), 0);
});

test("a failure to record never stops a sign-in", async () => {
  await db.exec("alter table private.sign_ins rename to away");
  const n = await count("auth.sessions");
  await signIn(ben);
  assert.equal(await count("auth.sessions"), n + 1);
  await db.exec("alter table private.away rename to sign_ins");
});

test("numbers, and pages of fifty", async () => {
  assert.deepEqual((await as(boss, "select admin_overview(7) o"))[0].o, { users: 3, new_users: 2, signed_in: 1, online: 0, active: 0 });
  assert.equal((await as(boss, "select admin_overview(90) o"))[0].o.new_users, 3);
  for (let i = 0; i < 60; i++) await signIn(ben);
  const page = (offset: number) => as(boss, "select * from admin_sign_ins($1)", [offset]);
  const [a, b] = [await page(0), await page(50)];
  assert.equal(a.length, 50);
  assert.equal(a.length + b.length, Number(a[0].total));
  assert.equal((await page(-5)).length, 50);
});

test("live users are two numbers, and nobody can read who", async () => {
  const live = async () => { const { online, active } = (await as(boss, "select admin_overview() o"))[0].o; return [online, active]; };
  await denied(as(null, "select still_here()", [], "anon"));
  for (const u of [ana, ana, ben, boss]) await as(u, "select still_here()");
  assert.deepEqual(await live(), [2, 2], "once each, and not the admin");
  await db.query("update private.presence set at = now() - interval '3 minutes' where user_id = $1", [ana]);
  assert.deepEqual(await live(), [1, 2]);
  await db.query("update private.presence set at = now() - interval '16 minutes' where user_id = $1", [ana]);
  assert.deepEqual(await live(), [1, 1], "ends without a goodbye");
  await as(ben, "select still_here()");
  assert.equal(await count("private.presence"), 1, "and is deleted");
  await db.query("update profiles set suspended_at = now() where id = $1", [ana]);
  await as(ana, "select still_here()");
  await db.query("update profiles set suspended_at = null where id = $1", [ana]);
  assert.equal(await count("private.presence"), 1);
  for (const u of [ana, boss]) await denied(as(u, "select * from private.presence"));
});

test("students cannot find an admin, who can still see them", async () => {
  const names = async (u: string) => (await as(u, "select username u from profiles order by 1")).map((r) => r.u);
  assert.deepEqual(await names(ana), ["ana", "ben_100"]);
  assert.deepEqual(await names(boss), ["ana", "ben_100", "boss"]);
  assert.deepEqual(await as(ana, "select id from profiles where id = $1", [boss]), []);
});

test("an admin account does nothing that students would see", async () => {
  await denied(as(boss, "select create_post('hello')"));
  await denied(as(boss, "insert into friend_requests (requester_id, recipient_id) values ($1, $2)", [boss, ana]));
  await denied(as(ana, "insert into friend_requests (requester_id, recipient_id) values ($1, $2)", [ana, boss]));
  assert.equal(await count("posts"), 0);
  await as(ana, "select create_post('hello')");
  await assert.rejects(db.query("insert into private.admins (user_id) values ($1)", [ana]), { code: "22023" });
});

test("names that look like the app's are refused", async () => {
  for (const name of ["campusconnect", "campusconnect_x", "the_campus_connect", "campus__connect1", "admin", "usx3"]) {
    assert.equal((await db.query<Row>("select private.username_allowed($1) a", [name])).rows[0].a, false, name);
  }
  for (const name of ["campus_life", "connector", "ana"]) {
    assert.equal((await db.query<Row>("select private.username_allowed($1) a", [name])).rows[0].a, true, name);
  }
});

test("an admin reaches nothing about aliases", async () => {
  const t = (await as(ana, "select create_anonymous_thread('hello') id"))[0].id;
  await as(ben, "select add_anonymous_comment($1, 'hi')", [t]);
  await as(ben, "select request_alias_chat($1, 0)", [t]);
  for (const table of ["anonymous_participants", "alias_chats", "alias_messages", "close_friend_asks", "votes", "comment_keys", "photo_uploads"]) {
    await denied(as(boss, `select * from private.${table}`));
  }
  assert.equal((await as(boss, "select my_anonymous_alias($1) a", [t]))[0].a, null);
  for (const from of ["my_alias_chats()", "my_anonymous_activity()", "notifications"]) {
    assert.deepEqual(await as(boss, `select * from ${from}`), []);
  }
  const seen = JSON.stringify([...await as(boss, "select * from admin_users()"), ...await as(boss, "select * from admin_sign_ins()")]);
  assert.ok(!seen.includes(t) && !/alias|thread|anonym/.test(seen));
});

test("a suspended or removed admin is out at once", async () => {
  await db.query("update profiles set suspended_at = now() where id = $1", [boss]);
  for (const sql of calls) await denied(as(boss, sql));
  await db.query("update profiles set suspended_at = null where id = $1", [boss]);
  await as(boss, calls[0]);
  await db.query("delete from private.admins");
  for (const sql of calls) await denied(as(boss, sql));
});

test("the app holds no server key", () => {
  const root = new URL("../../lib/", import.meta.url);
  for (const f of readdirSync(root, { recursive: true, encoding: "utf8" }).filter((f) => f.endsWith(".dart"))) {
    assert.doesNotMatch(readFileSync(new URL(f.replaceAll("\\", "/"), root), "utf8"), /service_role|sb_secret_/, f);
  }
});
