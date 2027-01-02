// Who can connect an account with an alias (issue #77), on embedded Postgres.
import assert from "node:assert/strict";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";
import { migrations, supabase } from "./setup.ts";

const db = new PGlite();
type Row = Record<string, any>;
const [ana, ben, eve] = [1, 2, 3].map((n) => `00000000-0000-4000-8000-00000000000${n}`);
async function as(user: string | null, sql: string, params: unknown[] = [], role = "authenticated"): Promise<Row[]> {
  return db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [user ?? ""]);
    await tx.exec(`set local role ${role}`);
    return (await tx.query<Row>(sql, params)).rows;
  });
}
const denied = (p: Promise<unknown>) => assert.rejects(p, /permission denied|not allowed|only grow/);
const key = (sql: string, params: unknown[] = []) => as(null, sql, params, "service_role");
let threads: string[];

before(async () => {
  await db.exec(supabase);
  for (const m of migrations) await db.exec(m);
  for (const [id, name] of [[ana, "Ana"], [ben, "Ben"], [eve, "Eve"]]) {
    await db.query("insert into auth.users values ($1, $2)", [id, { display_name: name }]);
  }
  threads = [];
  for (const body of ["one", "two"]) {
    const t = (await as(ana, "select create_anonymous_thread($1) id", [body]))[0].id;
    await as(ben, "select add_anonymous_comment($1, 'hello')", [t]);
    threads.push(t);
  }
  await as(ben, "select request_alias_chat($1, 0)", [threads[0]]);
});

test("no role of the app reads a private table that names an account", async () => {
  const { rows } = await db.query<Row>(`
    select distinct c.oid::regclass::text t from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'private' and c.relkind in ('r', 'v', 'm')`);
  assert.ok(rows.some((r) => r.t === "private.anonymous_participants"));
  for (const { t } of rows) {
    for (const role of ["anon", "authenticated", "service_role"]) {
      await denied(as(ana, `select 1 from ${t}`, [], role));
    }
  }
});

test("the server key reads translations and nothing about people", async () => {
  const { rows } = await db.query<Row>(`
    select c.relname t from pg_class c join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'public' and c.relkind in ('r', 'v', 'm')
       and has_any_column_privilege('service_role', c.oid, 'select, insert, update, references')`);
  assert.deepEqual(rows, [{ t: "content_translations" }]);
  // A table added later is closed until its migration opens it.
  await db.exec("create table public.later (id int)");
  for (const role of ["anon", "authenticated", "service_role"]) {
    await denied(as(ana, "select 1 from later", [], role));
  }
  await db.exec("drop table public.later");
});

test("anonymous rows hold no account, name or number that repeats elsewhere", async () => {
  const secrets = (await db.query<Row>("select id::text v from auth.users union select display_name from profiles")).rows;
  for (const view of ["anonymous_threads", "anonymous_comments", "anonymous_feed", "anonymous_comment_feed"]) {
    const { rows } = await db.query<Row>(
      "select column_name c from information_schema.columns where table_name = $1", [view]);
    assert.ok(rows.length && !rows.some((r) => /user|author|owner|sender|account|email|profile/.test(r.c)), view);
    const seen = JSON.stringify(await as(eve, `select * from ${view}`));
    assert.ok(seen.length > 10 && !secrets.some((s) => seen.includes(s.v)), view);
  }
  // Two comments by one student share only what everyone's comments share.
  const [a, b] = await as(eve, "select * from anonymous_comments order by thread_id");
  const same = Object.keys(a).filter((k) => a[k] !== null && JSON.stringify(a[k]) === JSON.stringify(b[k]));
  assert.deepEqual(same.sort(), ["alias_no", "body", "mentions", "score", "version"]);
});

test("each student sees only their own part of the link", async () => {
  assert.equal((await as(ana, "select my_anonymous_alias($1) a", [threads[0]]))[0].a, 0);
  assert.equal((await as(ben, "select my_anonymous_alias($1) a", [threads[0]]))[0].a, 1);
  assert.equal((await as(eve, "select my_anonymous_alias($1) a", [threads[0]]))[0].a, null);
  assert.deepEqual(await as(eve, "select * from notifications"), []);
  const told = JSON.stringify((await as(ana, "select * from notifications")).map((r) => ({ ...r, user_id: null })));
  assert.ok(told.includes("anonymous_comment") && !told.includes(ben));
});

test("blocking people one by one does not find out who an alias is", async () => {
  const view = async () => JSON.stringify([
    await as(ana, "select * from my_alias_chats()"), await as(ana, "select * from notifications order by id")]);
  const before = await view();
  assert.ok(before.includes("incoming"));
  for (const suspect of [eve, ben]) {
    await as(ana, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [ana, suspect]);
    assert.equal(await view(), before);
    await as(ana, "delete from blocks where blocked_id = $1", [suspect]);
    assert.equal(await view(), before);
  }
  // Nor does asking back while the block stands.
  await as(ana, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [ana, ben]);
  await as(ana, "select request_alias_chat($1, 1)", [threads[0]]);
  assert.equal((await as(ana, "select * from my_alias_chats()"))[0].status, "open");
  await as(ana, "delete from blocks where blocked_id = $1", [ben]);
});

test("a moderator stops an alias without learning whose it is", async () => {
  await denied(as(eve, "select suspend_anonymous_participant($1, 1, 'eve', 'x')", [threads[1]]));
  const answer = await key("select suspend_anonymous_participant($1, 1, 'mod', 'abuse')", [threads[1]]);
  assert.deepEqual(answer, [{ suspend_anonymous_participant: "" }]);
  await denied(as(ben, "select add_anonymous_comment($1, 'again')", [threads[1]]));
  await assert.rejects(key("select suspend_anonymous_participant($1, 9, 'mod', 'abuse')", [threads[1]]), /participant not found$/);
  // Neither of these may say who it was.
  await denied(key("select id from profiles where suspended_at is not null"));
  await denied(as(eve, "select id from profiles where suspended_at is not null"));
  const [entry] = (await db.query<Row>("select * from private.moderation_log")).rows;
  assert.equal(entry.target, `${threads[1]}#1`);
  assert.ok(!JSON.stringify(entry).includes(ben));
});

test("the moderation log can only grow", async () => {
  for (const sql of ["update private.moderation_log set reason = ''", "delete from private.moderation_log", "truncate private.moderation_log"]) {
    await denied(db.exec(sql));
  }
  assert.equal((await db.query("select 1 from private.moderation_log")).rows.length, 1);
});
