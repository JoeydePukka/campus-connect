// Groups: who gets in, and what the anonymous side gives away. On embedded
// Postgres. Two students at once are in race.test.ts.
import assert from "node:assert/strict";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";
import { migrations, supabase } from "./setup.ts";

const db = new PGlite();
type Row = Record<string, any>;
const id = (n: number) => `00000000-0000-4000-8000-0000000000${n}`;
const [ana, ben, cai, dee, eve, boss] = [10, 11, 12, 13, 14, 15].map(id);
const names: Record<string, string> = { ana, ben, cai, dee, eve, boss };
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
const create = async (u: string, name: string, restricted = false) =>
  (await as(u, "select create_group($1, '', $2) id", [name, restricted]))[0].id as string;
const join = (u: string, g: string) => as(u, "select join_group($1)", [g]);
const post = async (u: string, g: string, anonymous = true, body = "hello") =>
  (await as(u, "select add_group_post($1, $2, $3) id", [g, anonymous, body]))[0].id as string;
const comment = async (u: string, p: string, parent: string | null = null, body = "answer") =>
  (await as(u, "select add_group_comment($1, $2, $3) id", [p, body, parent]))[0].id as string;
const posts = (u: string, g: string, anonymous = true) => as(u, "select * from group_posts($1, $2)", [g, anonymous]);
const comments = (u: string, p: string) => as(u, "select * from group_comments($1)", [p]);
const allow = (u: string) => db.query("insert into private.restricted_group_creators (user_id) values ($1)", [u]);
// Moves the calendar for the aliases only.
const day = (d: number) => db.exec(`create or replace function private.campus_today() returns date
  language sql stable set search_path = '' as $$ select private.campus_day(now()) + ${d}; $$;`);
// Takes earlier writing out of the limits.
const later = () => db.exec(`update private.group_posts set created_at = created_at - interval '1 hour';
  update private.group_comments set created_at = created_at - interval '1 hour';
  update private.groups set created_at = created_at - interval '2 days';`);

before(async () => {
  await db.exec(supabase);
  for (const sql of migrations) await db.exec(sql);
  for (const [n, u] of Object.entries(names)) {
    await db.query("insert into auth.users (id, raw_user_meta_data, email) values ($1, $2, $3)",
      [u, { display_name: n[0].toUpperCase() + n.slice(1), username: `${n}_1` }, `${n}@example.test`]);
  }
  await db.query("insert into private.admins (user_id) values ($1)", [boss]);
  await allow(ana);
});

test("one alias per student, group and day, for posts and comments", async () => {
  await later();
  const [g, h] = [await create(ana, "Football"), await create(ana, "Books")];
  for (const x of [g, h]) for (const u of [ben, cai]) await join(u, x);
  const first = await post(ben, g);
  await post(ben, g);
  await comment(ben, first);
  await post(cai, g);
  await post(ben, h);

  const list = await posts(ana, g);
  const [c, b2, b1] = list.map((p) => p.alias);
  assert.equal(b1, b2);
  assert.match(b1, /^[A-Z][a-z]+ [1-9]\d{3}$/);
  assert.equal((await comments(ana, first))[0].alias, b1);
  assert.notEqual(c, b1, "someone else has another");
  assert.notEqual((await posts(ana, h))[0].alias, b1, "another group has another");
  assert.equal((await as(ben, "select my_group_alias($1) a", [g]))[0].a, b1);
  assert.equal((await as(ana, "select my_group_alias($1) a", [g]))[0].a, null, "none before writing");
});

test("at midnight in China names change, and old words keep theirs", async () => {
  await later();
  const g = await create(ana, "Night owls");
  await join(ben, g);
  const p = await post(ben, g);
  const c = await comment(ana, p);
  const old = (await posts(ana, g))[0].alias;
  const oldComment = (await comments(ben, p))[0].alias;
  try {
    await day(1);
    assert.equal((await as(ben, "select my_group_alias($1) a", [g]))[0].a, null, "no name before writing");
    await post(ben, g);
    await comment(ben, p);
    const [now, then] = await posts(ana, g);
    assert.equal(then.alias, old);
    assert.ok(![old, oldComment].includes(now.alias));
    assert.equal((await as(ben, "select my_group_alias($1) a", [g]))[0].a, now.alias);
    assert.deepEqual((await comments(ana, p)).map((x) => [x.alias, x.mine]), [[oldComment, true], [now.alias, false]]);
    assert.equal((await comments(ana, p))[0].id, c);
    assert.deepEqual((await posts(ben, g)).map((x) => x.mine), [true, true], "still theirs to delete");
    // Nothing that the others get says that the two are one person.
    const shared = (x: Row) => Object.keys(x).filter((k) => x[k] !== null && x[k] === then[k] && k !== "group_id");
    assert.deepEqual(shared(now).filter((k) => !["anonymous", "body", "mine"].includes(k)), []);
    await day(2);
    await post(ana, g);
    assert.deepEqual((await posts(ana, g)).slice(1).map((x) => x.alias), [now.alias, old]);
    assert.equal((await db.query("select 1 from private.group_aliases where group_id = $1 and day < private.campus_today() - 1", [g])).rows.length, 0,
      "the list of names is forgotten");
  } finally {
    await day(0);
  }
  const at = async (t: string) => (await one("select private.campus_day($1)::text d", [t])).d;
  assert.equal(await at("2027-01-02T15:59:59Z"), "2027-01-02");
  assert.equal(await at("2027-01-02T16:00:00Z"), "2027-01-03");
  await db.exec("set time zone 'America/New_York'");
  assert.equal(await at("2027-01-02T16:00:00Z"), "2027-01-03", "whatever the server's clock");
  await db.exec("set time zone 'UTC'");
});

test("a taken name is drawn again", async () => {
  await later();
  const original = (await one("select pg_get_functiondef('private.random_alias'::regproc) d")).d;
  const g = await create(ana, "Collisions");
  await join(ben, g);
  // The first four draws are the same name.
  await db.exec(`create sequence private.draws;
    create or replace function private.random_alias() returns text language sql volatile as
    $$ select 'Otter ' || (1000 + greatest(nextval('private.draws') - 4, 0)) $$;`);
  await post(ana, g);
  await post(ben, g);
  const [b, a] = (await posts(ana, g)).map((p) => p.alias);
  assert.equal(a, "Otter 1000");
  assert.notEqual(b, a);
  // Days later, the names that old entries show still go to nobody.
  try {
    await day(9);
    await db.exec("select setval('private.draws', 1)");
    await post(ben, g);
    const shown = (await posts(ana, g)).map((p) => p.alias);
    assert.equal(new Set(shown).size, 3, shown.join());
  } finally {
    await day(0);
  }
  await db.exec(original);
});

test("the official side shows usernames and the sides do not mix", async () => {
  await later();
  const g = await create(ana, "Chess");
  await join(ben, g);
  const named = await post(ben, g, false, "named");
  const hidden = await post(ben, g, true, "hidden");
  await comment(ana, named);
  const [o] = await posts(ana, g, false);
  assert.deepEqual([o.body, o.author_username, o.author_id, o.alias], ["named", "ben_1", ben, null]);
  assert.equal((await comments(ben, named))[0].author_username, "ana_1");
  assert.deepEqual((await posts(ana, g)).map((p) => p.body), ["hidden"]);
  const parent = await comment(ana, named);
  await code(comment(ana, hidden, parent), "23503");
});

test("nothing on the anonymous side points to an account", async () => {
  await later();
  const g = await create(ana, "Secrets");
  await join(ben, g);
  const p = await post(ben, g);
  await comment(ben, p);
  // Ana owns the group and still gets nothing.
  const personas = (await db.query<Row>("select id from private.group_personas")).rows.map((r) => r.id);
  for (const rows of [await posts(ana, g), await comments(ana, p), await as(ana, "select * from group_post($1)", [p])]) {
    const text = JSON.stringify(rows);
    for (const secret of [ben, "ben", "Ben", ...personas]) assert.ok(!text.includes(secret), secret);
    assert.equal(rows[0].mine, false);
    assert.equal(rows[0].author_id, null);
    assert.equal(new Date(rows[0].created_at).getTime() % 60000, 0, "to the minute");
  }
  for (const t of ["groups", "group_members", "group_invitations", "group_removed", "group_personas",
    "group_aliases", "group_posts", "group_comments", "group_log", "restricted_group_creators"]) {
    for (const [u, role] of [[ana, "authenticated"], [null, "anon"], [null, "service_role"]] as const) {
      await denied(as(u, `select * from private.${t}`, [], role));
    }
  }
  // No function takes an alias, and only known ones are open.
  const open = (await db.query<Row>(`select proname n, pg_get_function_arguments(p.oid) a from pg_proc p
    join pg_namespace s on s.oid = pronamespace where nspname = 'public' and proname like '%group%'
    and proname <> 'search_groups' -- checked in search.test.ts
    and has_function_privilege('authenticated', p.oid, 'execute')`)).rows;
  assert.equal(open.length, 24);
  assert.ok(open.every((f) => !/alias|persona/.test(f.a)));
  for (const f of ["visible_group_posts(uuid,boolean,uuid,uuid)", "my_alias(uuid,uuid)", "group_role(uuid)"]) {
    for (const r of ["anon", "authenticated", "service_role"]) {
      assert.equal((await one(`select has_function_privilege('${r}', 'private.${f}', 'execute') x`)).x, false, f);
    }
  }
});

test("only an account with the platform's permission creates a restricted group", async () => {
  await later();
  const may = async (u: string) => (await as(u, "select may_create_restricted_group() m"))[0].m;
  const count = async () => (await one("select count(*)::int n from private.groups where restricted")).n;
  const before = await count();
  // Neither owning a group, nor a role in one, nor being a platform admin gives it.
  const open = await create(ben, "Tea lovers");
  await join(cai, open);
  await as(ben, "select set_group_role($1, $2, 'admin')", [open, cai]);
  const closed = await create(ana, "Real class", true);
  await as(ana, "select * from invite_to_group($1, '{dee_1}')", [closed]);
  await join(dee, closed);
  await as(ana, "select set_group_role($1, $2, 'owner')", [closed, dee]);
  for (const u of [ben, cai, dee, boss]) {
    assert.equal(await may(u), false);
    await denied(create(u, "2024 Computer Science", true));
  }
  assert.equal(await count(), before + 1);
  // Nobody can give it to themselves, and editing does not turn a group into one.
  for (const [u, role] of [[ben, "authenticated"], [ana, "authenticated"], [null, "service_role"]] as const) {
    await denied(as(u, "insert into private.restricted_group_creators (user_id) values ($1)", [ben], role));
  }
  await as(ben, "select edit_group($1, 'Tea and cake', '')", [open]);
  assert.equal((await one("select restricted r from private.groups where id = $1", [open])).r, false);
  await denied(as(null, "select may_create_restricted_group()", [], "anon"));
  // The new owner still manages the group.
  await as(dee, "select * from invite_to_group($1, '{cai_1}')", [closed]);
  await as(dee, "select withdraw_group_invitation($1, 'cai_1')", [closed]);
  await as(dee, "select edit_group($1, 'Real class 2', '')", [closed]);

  await allow(ben);
  assert.equal(await may(ben), true);
  await create(ben, "Lab group", true);
  await db.query("delete from private.restricted_group_creators where user_id = $1", [ben]);
  await denied(create(ben, "Another", true));
});

test("a restricted group does not exist for others, on any path", async () => {
  await later();
  const g = await create(ana, "2024 Computer Science", true);
  const p = await post(ana, g);
  const c = await comment(ana, p);
  const nowhere = id(99);
  for (const u of [eve, boss]) {
    await denied(join(u, g));
    for (const [sql, args] of [
      ["select * from group_posts($1, true)", [g]], ["select * from group_posts($1, false)", [g]],
      ["select * from group_post($1)", [p]], ["select * from group_comments($1)", [p]],
      ["select add_group_post($1, true, 'x')", [g]], ["select add_group_comment($1, 'x')", [p]],
      ["select add_group_comment($1, 'x', $2)", [p, c]], ["select * from group_members($1)", [g]],
      ["select * from group_invited($1)", [g]], ["select * from invite_to_group($1, '{eve_1}')", [g]],
      ["select remove_group_content('group_post', $1)", [p]], ["select remove_group_content('group_comment', $1)", [c]],
      ["select my_group_alias($1)", [g]], ["select leave_group($1)", [g]], ["select delete_group($1)", [g]],
      ["select edit_group($1, 'Mine now', '')", [g]], ["select remove_group_member($1, $2)", [g, ana]],
      ["select set_group_role($1, $2, 'member')", [g, ana]], ["select withdraw_group_invitation($1, 'eve_1')", [g]],
    ] as [string, unknown[]][]) await denied(as(u, sql, args));
    // The same answer as for something that is not there.
    assert.deepEqual(await as(u, "select * from group_details($1)", [g]), await as(u, "select * from group_details($1)", [nowhere]));
    assert.ok(!(await as(u, "select * from discover_groups('')")).some((x) => x.id === g));
    assert.deepEqual(await as(u, "select * from discover_groups('2024')"), []);
  }
  for (const [kind, item] of [["group_post", p], ["group_comment", c], ["group_post", nowhere]]) {
    await code(as(eve, "insert into reports (content_type, content_id, reason) values ($1, $2, 'spam')", [kind, item]), "23503");
  }
  await denied(as(null, "select * from group_posts($1, true)", [g], "anon"));
  await denied(as(null, "select * from discover_groups('')", [], "anon"));
});

test("an invitation works for the chosen account only, and once", async () => {
  await later();
  const g = await create(ana, "Lab partners", true);
  const invited = await as(ana, "select * from invite_to_group($1, $2)", [g, ["@Ben_1", "nobody_x", "ana_1", "boss_1", " "]]);
  assert.deepEqual(Object.fromEntries(invited.map((r) => [r.username, r.result])),
    { ben_1: "invited", nobody_x: "unknown", ana_1: "member", boss_1: "unknown" });
  await denied(join(cai, g)); // Ben forwarded the address.
  assert.equal((await as(ben, "select * from my_group_invitations()"))[0].name, "Lab partners");
  assert.deepEqual(await as(cai, "select * from my_group_invitations()"), []);
  const [d] = await as(ben, "select * from group_details($1)", [g]);
  assert.deepEqual([d.role, d.invited], [null, true]);
  await denied(posts(ben, g)); // Not before accepting.
  await join(ben, g);
  assert.equal((await posts(ben, g)).length, 0);
  assert.ok(!JSON.stringify(await as(ana, "select * from group_members($1)", [g])).includes("@example"));
  await as(ben, "select leave_group($1)", [g]);
  await denied(join(ben, g)); // Used up.
  await denied(posts(ben, g));

  await as(ana, "select * from invite_to_group($1, '{cai_1}')", [g]);
  await as(ana, "select withdraw_group_invitation($1, 'cai_1')", [g]);
  await denied(join(cai, g));
});

test("saying no, and blocks, are not shown to the group", async () => {
  await later();
  const g = await create(ana, "Persistent", true);
  await db.query("insert into public.blocks values ($1, $2)", [dee, ana]);
  const r = await as(ana, "select * from invite_to_group($1, '{dee_1,cai_1}')", [g]);
  assert.deepEqual(r.map((x) => x.result), ["invited", "invited"]);
  assert.deepEqual(await as(dee, "select * from my_group_invitations()"), []);
  await denied(join(dee, g));
  await as(cai, "select decline_group_invitation($1)", [g]);
  await as(ana, "select * from invite_to_group($1, '{cai_1}')", [g]);
  assert.deepEqual(await as(cai, "select * from my_group_invitations()"), [], "left alone for a week");
  assert.equal((await as(ana, "select * from group_invited($1)", [g])).length, 2);

  // By name a block hides, on the anonymous side it must not, or it would tell.
  const open = await create(cai, "Open space");
  for (const u of [ana, dee]) await join(u, open);
  await post(ana, open, false);
  const hidden = await post(ana, open, true);
  assert.equal((await posts(dee, open, false)).length, 0);
  assert.equal((await posts(dee, open, true)).length, 1);
  await comment(dee, hidden);
  await db.query("delete from public.blocks");
});

test("roles end at the group and at the rank", async () => {
  await later();
  const [g, other] = [await create(ana, "Ranks"), await create(eve, "Elsewhere")];
  for (const u of [ben, cai, dee]) await join(u, g);
  const role = (by: string, whom: string, r: string) => as(by, "select set_group_role($1, $2, $3)", [g, whom, r]);
  const remove = (by: string, whom: string) => as(by, "select remove_group_member($1, $2)", [g, whom]);
  await role(ana, ben, "admin");
  await role(ana, cai, "moderator");
  for (const u of [ben, cai, dee]) {
    await denied(role(u, dee, "moderator"));
    await denied(as(u, "select delete_group($1)", [g]));
  }
  await denied(role(ana, ana, "member"));
  await denied(role(ana, eve, "admin")); // Not a member.
  for (const u of [cai, dee]) {
    await denied(as(u, "select * from invite_to_group($1, '{eve_1}')", [g]));
    await denied(remove(u, dee));
  }
  await denied(remove(ben, ana));
  await denied(as(ana, "select * from group_posts($1, true)", [other]));
  assert.equal((await as(ana, "select am_admin() a"))[0].a, false);

  const words = await post(dee, g);
  await denied(as(eve, "select remove_group_content('group_post', $1)", [words]));
  await remove(ben, dee);
  await denied(posts(dee, g));
  await denied(join(dee, g)); // Also in an open group.
  assert.ok(!(await as(dee, "select * from discover_groups('Ranks')")).length);
  assert.ok((await posts(ana, g))[0].alias, "their anonymous words do not go with them");
  await as(cai, "select remove_group_content('group_post', $1)", [words]);
  assert.equal((await posts(ana, g)).length, 0);
  const log = await one("select * from private.group_log where action = 'remove_group_post' and target = $1", [words]);
  assert.ok(!JSON.stringify(log).includes(dee));
  await as(ben, "select * from invite_to_group($1, '{dee_1}')", [g]);
  await join(dee, g);

  await role(ana, cai, "owner");
  const roles = Object.fromEntries((await as(dee, "select * from group_members($1)", [g])).map((m) => [m.username, m.role]));
  assert.deepEqual(roles, { cai_1: "owner", ana_1: "admin", ben_1: "admin", dee_1: "member" });
  await as(cai, "select leave_group($1)", [g]);
  assert.equal((await as(ana, "select role from group_details($1)", [g]))[0].role, "owner", "the next in rank");
});

test("deleting, reporting and the last one out", async () => {
  await later();
  const g = await create(ana, "Short lived");
  for (const u of [ben, cai]) await join(u, g);
  const p = await post(ben, g);
  const c = await comment(cai, p);
  await comment(ben, p, c);
  await denied(as(cai, "select remove_group_content('group_post', $1)", [p]));
  await as(cai, "select remove_group_content('group_comment', $1)", [c]);
  const [gone, answer] = await comments(ana, p);
  assert.deepEqual([gone.removed, gone.body, gone.alias, gone.mine, answer.parent_id], [true, "", null, false, c]);

  const report = (u: string, item: string) =>
    as(u, "insert into reports (content_type, content_id, reason) values ('group_post', $1, 'harassment')", [item]);
  await report(cai, p);
  await code(as(ben, "select remove_group_content('group_post', $1)", [p]), "P0423");
  await as(ana, "select remove_group_content('group_post', $1)", [p]); // Hidden at once, and kept.
  assert.equal((await posts(cai, g)).length, 0);
  await denied(comments(cai, p));
  assert.equal((await one("select body from private.group_posts where id = $1", [p])).body, "hello");
  await as(ana, "select delete_group($1)", [g]);
  assert.deepEqual(await as(ben, "select * from my_groups() where id = $1", [g]), []);
  await denied(posts(ben, g));
  assert.ok((await one("select deleted_at from private.groups where id = $1", [g])).deleted_at);

  const h = await create(ana, "Just me");
  await post(ana, h);
  await comment(ana, await post(ana, h, false));
  await as(ana, "select leave_group($1)", [h]);
  assert.equal((await one("select count(*)::int n from private.groups where id = $1", [h])).n, 0);
});

test("limits on writing and on what may be written", async () => {
  await later();
  const g = await create(ana, "Busy");
  for (let i = 0; i < 5; i++) await post(ana, g, i % 2 === 0);
  await code(post(ana, g), "P0429");
  await code(post(ana, g, false), "P0429");
  await later();
  await code(post(ana, g, true, "  "), "22023");
  await code(post(ana, g, true, "x".repeat(2001)), "23514");
  await code(create(ana, "ab"), "23514");
  await denied(create(boss, "Hidden admin"));
  await db.query("update public.profiles set suspended_at = now() where id = $1", [ana]);
  await denied(posts(ana, g));
  await denied(post(ana, g));
  await db.query("update public.profiles set suspended_at = null where id = $1", [ana]);
});

test("pages continue where the last one ended", async () => {
  await later();
  const g = await create(ana, "Long");
  for (let i = 0; i < 8; i++) { await later(); for (let j = 0; j < 4; j++) await post(ana, g, true, `${i}-${j}`); }
  const first = await posts(ana, g);
  const rest = await as(ana, "select * from group_posts($1, true, $2)", [g, first.at(-1)!.id]);
  assert.deepEqual([first.length, rest.length], [30, 2]);
  assert.equal(new Set([...first, ...rest].map((p) => p.id)).size, 32);
});

test("a deleted account leaves its anonymous words without a link", async () => {
  await later();
  const g = await create(eve, "Goodbye");
  await join(ana, g);
  const hidden = await post(eve, g, true, "stays");
  await post(eve, g, false, "goes");
  await comment(eve, hidden);
  await db.query("delete from auth.users where id = $1", [eve]);
  const [p] = await posts(ana, g);
  assert.equal(p.body, "stays");
  assert.ok(p.alias);
  assert.equal(p.mine, false);
  assert.equal((await comments(ana, hidden)).length, 1);
  assert.equal((await posts(ana, g, false)).length, 0);
  assert.equal((await one("select user_id from private.group_personas where group_id = $1", [g])).user_id, null);
  assert.equal((await as(ana, "select role from group_details($1)", [g]))[0].role, "owner");
});

// ---------------------------------------------------------------- notifications

const notices = (u: string) => as(u, "select * from notifications order by created_at, kind");
const kinds = async (u: string) => (await notices(u)).map((n) => n.kind);
const invite = (u: string, g: string, who: string) => as(u, "select * from invite_to_group($1, $2)", [g, [`${who}_1`]]);
const quiet = async () => { await later(); await db.exec("delete from public.notifications; delete from private.group_invite_notices"); };

test("notifications: an invitation tells the one invited, and goes when it is settled", async () => {
  await quiet();
  const g = await create(ana, "Invited", true);
  await invite(ana, g, "ben");
  const [n, ...more] = await notices(ben);
  assert.equal(more.length, 0);
  assert.deepEqual([n.kind, n.actor_id, n.group_id, n.group_name], ["group_invite", ana, g, "Invited"]);
  for (const u of [ana, cai, boss]) assert.deepEqual(await notices(u), [], "nobody else");
  await invite(ana, g, "ben");
  assert.equal((await notices(ben)).length, 1, "asking again changes nothing");

  await join(ben, g);
  assert.deepEqual(await kinds(ben), [], "accepted");
  await invite(ana, g, "cai");
  await as(cai, "select decline_group_invitation($1)", [g]);
  assert.deepEqual(await kinds(cai), [], "declined");
  await invite(ana, g, "dee");
  await as(ana, "select withdraw_group_invitation($1, 'dee_1')", [g]);
  assert.deepEqual(await kinds(dee), [], "withdrawn");
});

test("notifications: invitations cannot be used to ring all day, or past a block", async () => {
  await quiet();
  const g = await create(ana, "Again", true);
  for (let i = 0; i < 3; i++) {
    await invite(ana, g, "dee");
    assert.equal((await kinds(dee)).length, i === 0 ? 1 : 0, "once a day for one group");
    assert.equal((await as(dee, "select * from my_group_invitations()")).length, 1, "the invitation itself is there");
    await as(ana, "select withdraw_group_invitation($1, 'dee_1')", [g]);
  }
  // Making new groups for it does not help either.
  let told = 0;
  for (let i = 0; i < 7; i++) {
    await db.exec("update private.groups set created_at = created_at - interval '2 days'");
    const other = await create(ana, `Round ${i}`);
    await invite(ana, other, "dee");
    told += (await kinds(dee)).length;
    await as(ana, "select delete_group($1)", [other]);
    assert.deepEqual(await kinds(dee), [], "a deleted group takes its notification along");
  }
  assert.equal(told, 4, "five a day from one person, with the one before");

  await as(cai, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [cai, ana]);
  await invite(ana, g, "cai");
  assert.equal((await one("select withheld w from private.group_invitations where group_id = $1 and user_id = $2", [g, cai])).w, true);
  assert.deepEqual(await kinds(cai), []);
  await as(cai, "delete from blocks where blocked_id = $1", [ana]);
  assert.deepEqual(await kinds(cai), [], "nor afterwards");
});

test("notifications: the official side names who wrote, one entry per post", async () => {
  await quiet();
  const g = await create(ana, "Official");
  for (const u of [ben, cai, dee]) await join(u, g);
  const p = await post(ana, g, false);
  const c = await comment(ben, p);
  await comment(ana, p);
  assert.deepEqual((await notices(ana)).map((n) => [n.kind, n.actor_id, n.group_comment_id, n.group_alias]),
    [["group_comment", ben, c, null]], "never about oneself");
  await as(ana, "select mark_notifications_read()");
  const r = await comment(cai, p, c);
  const mine = await notices(ana);
  assert.deepEqual(mine.map((n) => [n.kind, n.actor_id, n.group_comment_id, n.read_at]),
    [["group_comment", cai, r, null]], "the latest, unread again");
  assert.deepEqual((await notices(ben)).map((n) => [n.kind, n.actor_id]), [["group_reply", cai]]);
  // Answering the post's author is one entry, and says that it is an answer.
  const own = await comment(ana, p);
  await comment(ben, p, own);
  assert.deepEqual(await kinds(ana), ["group_reply"]);

  // A block stops it, and hides what was there.
  await as(ben, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [ben, cai]);
  assert.deepEqual(await kinds(ben), []);
  await db.exec("delete from public.notifications");
  await comment(cai, p, c);
  assert.deepEqual(await kinds(ben), []);
  await as(ben, "delete from blocks where blocked_id = $1", [cai]);
  assert.deepEqual(await kinds(ben), []);
});

test("notifications: the anonymous side gives an alias, never an account, block or not", async () => {
  await quiet();
  const g = await create(ana, "Masks");
  for (const u of [ben, cai]) await join(u, g);
  const p = await post(ben, g);
  const c = await comment(cai, p);
  const alias = (await as(cai, "select my_group_alias($1) a", [g]))[0].a;
  const [n] = await notices(ben);
  assert.deepEqual([n.kind, n.actor_id, n.group_alias, n.group_comment_id], ["group_anonymous_comment", null, alias, c]);
  const shown = JSON.stringify(n);
  for (const secret of [cai, "cai_1", "Cai"]) assert.ok(!shown.includes(secret), secret);
  const persona = (await one("select id from private.group_personas where group_id = $1 and user_id = $2", [g, cai])).id;
  assert.ok(!shown.includes(persona));
  // The group's owner learns nothing from it.
  assert.deepEqual(await notices(ana), []);

  // The same with a block as without one.
  const without = Object.keys(n).filter((k) => n[k] !== null);
  await db.exec("delete from public.notifications");
  await as(ben, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [ben, cai]);
  await comment(cai, p);
  const [b] = await notices(ben);
  assert.deepEqual([b.kind, b.group_alias], ["group_anonymous_comment", alias]);
  assert.deepEqual(Object.keys(b).filter((k) => b[k] !== null), without);
  await as(ben, "delete from blocks where blocked_id = $1", [cai]);

  await comment(ben, p, c);
  assert.deepEqual((await notices(cai)).map((x) => [x.kind, x.actor_id, x.group_alias]),
    [["group_anonymous_reply", null, (await posts(ben, g))[0].alias]]);
});

test("notifications: removed, left and closed leave nothing behind", async () => {
  await quiet();
  const g = await create(ana, "Gone");
  for (const u of [ben, cai]) await join(u, g);
  const p = await post(ben, g);
  const c = await comment(cai, p);
  assert.equal((await kinds(ben)).length, 1);
  await as(ana, "select remove_group_content('group_comment', $1)", [c]);
  assert.deepEqual(await kinds(ben), [], "a removed comment");

  await comment(cai, p);
  await as(cai, "insert into reports (content_type, content_id, reason) values ('group_post', $1, 'spam')", [p]);
  await as(ana, "select remove_group_content('group_post', $1)", [p]);
  assert.deepEqual(await kinds(ben), [], "a removed post that stays stored");

  const q = await post(ben, g, false);
  await comment(cai, q);
  assert.equal((await kinds(ben)).length, 1);
  await as(ben, "select leave_group($1)", [g]);
  assert.deepEqual(await kinds(ben), [], "after leaving");
  await comment(cai, q);
  assert.deepEqual(await kinds(ben), [], "nothing more from a group one has left");

  const r = await post(ana, g, false);
  await comment(cai, r);
  assert.equal((await kinds(ana)).length, 1);
  await as(ana, "select delete_group($1)", [g]);
  assert.equal((await one("select count(*)::int n from private.groups where id = $1", [g])).n, 1, "kept for the report");
  assert.deepEqual(await kinds(ana), [], "a closed group");
});

test("notifications: nobody can write, forge or read the record of them", async () => {
  await quiet();
  const g = await create(ana, "Forged");
  await denied(as(ana, "insert into notifications (user_id, actor_id, kind, group_id, group_name) values ($1, $2, 'group_invite', $3, 'x')", [ben, ana, g]));
  await denied(as(ana, "select * from private.group_invite_notices"));
  // Not even the server can store an account next to an alias.
  await code(db.query(`insert into notifications (user_id, actor_id, kind, group_id, group_name, group_post_id, group_comment_id, group_alias)
    values ($1, $2, 'group_anonymous_comment', $3, 'x', gen_random_uuid(), gen_random_uuid(), 'Owl 1234')`, [ben, ana, g]), "23514");
});
