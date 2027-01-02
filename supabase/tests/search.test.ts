// Search: what it finds, and above all what it must never show.
import assert from "node:assert/strict";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";
import { migrations, supabase } from "./setup.ts";

const db = new PGlite();
type Row = Record<string, any>;
const id = (n: number) => `00000000-0000-4000-8000-0000000000${n}`;
const [ana, ben, cai, dee, eve, boss, far] = [10, 11, 12, 13, 14, 15, 16].map(id);
const people: [string, string, string | null][] = [
  [ana, "Ana", "ana_1"], [ben, "João Football", "joao_photos"], [cai, "王小明", "cai_1"],
  [dee, "Dee Foot", "dee_1"], [eve, "Eve", null], [boss, "Boss Foot", "boss_1"], [far, "Far Foot", "far_1"],
];
async function as(user: string | null, sql: string, params: unknown[] = [], role = "authenticated"): Promise<Row[]> {
  return db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [user ?? ""]);
    await tx.exec(`set local role ${role}`);
    return (await tx.query(sql, params)).rows as Row[];
  });
}
const denied = (p: Promise<unknown>) => assert.rejects(p, { code: "42501" });
const find = (kind: string, user: string, q: string | null, limit = 20, offset = 0) =>
  as(user, `select * from search_${kind}($1, $2, $3)`, [q, limit, offset]);
const names = async (user: string, q: string) => (await find("people", user, q)).map((p) => p.username);
const bodies = async (kind: string, user: string, q: string) => (await find(kind, user, q)).map((p) => p.body);
const create = async (u: string, name: string, restricted = false) =>
  (await as(u, "select create_group($1, 'for everyone', $2) id", [name, restricted]))[0].id as string;
const block = (a: string, b: string) => as(a, "insert into blocks (blocker_id, blocked_id) values ($1, $2)", [a, b]);
const unblock = () => db.exec("delete from public.blocks");
const all = ["people", "groups", "posts", "topics"];

before(async () => {
  await db.exec(supabase);
  for (const sql of migrations) await db.exec(sql);
  for (const [u, name, username] of people) {
    await db.query("insert into auth.users (id, raw_user_meta_data, email) values ($1, $2, $3)",
      [u, { display_name: name, username }, `${u}@example.test`]);
  }
  await db.query("insert into private.admins (user_id) values ($1)", [boss]);
  await db.query("insert into private.restricted_group_creators (user_id) values ($1)", [ana]);
  await db.exec("insert into public.campuses (code, name) values ('FAR', 'Elsewhere')");
  await db.query("update public.profiles set campus_id = (select id from public.campuses where code = 'FAR') where id = $1", [far]);
});

test("people by name or username, whatever the accents and capitals", async () => {
  assert.deepEqual(await names(ana, "JOAO"), ["joao_photos"]);
  assert.deepEqual(await names(ana, "joão foot"), ["joao_photos"]);
  assert.deepEqual(await names(ana, " @joao_ph "), ["joao_photos"]);
  assert.deepEqual(await names(ana, "王"), ["cai_1"]);
  assert.deepEqual(Object.keys((await find("people", ana, "dee"))[0]), ["id", "display_name", "username", "avatar"]);
  // Not oneself, an administrator, another campus or an account without a username.
  assert.deepEqual((await names(ana, "foot")).sort(), ["dee_1", "joao_photos"]);
  assert.deepEqual(await names(ana, "ana"), []);
  assert.deepEqual(await names(ana, "eve"), []);
});

test("too little, or a pattern, lists nobody", async () => {
  for (const q of ["", " ", "a", "@", "@ ", "%", "%%", "__", ".*", "\\", null]) {
    assert.deepEqual(await find("people", ana, q), [], `"${q}"`);
    assert.deepEqual(await find("posts", ana, q), [], `"${q}"`);
    assert.deepEqual(await find("topics", ana, q), [], `"${q}"`);
  }
});

test("someone who chose not to be found is not, and nobody can see the choice", async () => {
  await as(dee, "update user_settings set findable = false where user_id = $1", [dee]);
  assert.deepEqual(await names(ana, "dee"), []);
  assert.deepEqual(await names(ana, "dee_1"), [], "not by the exact username either");
  assert.deepEqual(await as(ana, "select * from user_settings where user_id = $1", [dee]), []);
  await as(ana, "update user_settings set findable = true where user_id = $1", [dee]);
  assert.deepEqual(await names(ana, "dee"), [], "only they can change it");
  await as(dee, "update user_settings set findable = true where user_id = $1", [dee]);
  assert.deepEqual(await names(ana, "dee"), ["dee_1"]);
  // An account whose settings were never saved counts as the default.
  await db.query("delete from public.user_settings where user_id = $1", [dee]);
  assert.deepEqual(await names(ana, "dee"), ["dee_1"]);
});

test("a block hides people, posts and named topics, in both directions", async () => {
  const g = await create(ana, "Blocked words");
  await as(ben, "select join_group($1)", [g]);
  await as(ben, "select create_post('zebra on the square')");
  await as(ben, "select add_group_post($1, false, 'zebra named')", [g]);
  await as(ben, "select add_group_post($1, true, 'zebra hidden')", [g]);
  const seen = async () => [await names(ana, "joao"), await bodies("posts", ana, "zebra"), (await bodies("topics", ana, "zebra")).sort()];
  const open = [["joao_photos"], ["zebra on the square"], ["zebra hidden", "zebra named"]];
  assert.deepEqual(await seen(), open);
  for (const [a, b] of [[ana, ben], [ben, ana]]) {
    await block(a, b);
    // The anonymous one stays: if it vanished, it would be clear whose it is.
    assert.deepEqual(await seen(), [[], [], ["zebra hidden"]]);
    await unblock();
  }
  assert.deepEqual(await seen(), open);
});

test("a suspended account is not found and cannot search", async () => {
  await db.query("update public.profiles set suspended_at = now() where id = $1", [dee]);
  assert.deepEqual(await names(ana, "dee"), []);
  for (const kind of all) await denied(find(kind, dee, "foot"));
  await db.query("update public.profiles set suspended_at = null where id = $1", [dee]);
});

test("visitors cannot search", async () => {
  for (const kind of all) {
    await denied(as(null, `select * from search_${kind}('foot')`, [], "anon"));
    await denied(as(null, `select * from search_${kind}('foot')`));
  }
});

test("private groups are never found, not even by members; public ones by name or description", async () => {
  const open = await create(ana, "Sunday Football");
  const closed = await create(ana, "Secret Football", true);
  await as(ana, "select * from invite_to_group($1, '{joao_photos}')", [closed]);
  for (const u of [ana, ben, cai]) {
    assert.deepEqual((await find("groups", u, "football")).map((g) => g.name), ["Sunday Football"]);
    assert.ok((await find("groups", u, "")).every((g) => !g.restricted));
  }
  const [mine] = await find("groups", ana, "football");
  assert.deepEqual([mine.id, mine.role, Number(mine.members)], [open, "owner", 1]);
  assert.equal((await find("groups", cai, "sunday"))[0].role, null);
  assert.ok((await find("groups", cai, "everyone")).length > 0);
  assert.deepEqual(await find("groups", far, "football"), [], "another campus");
  await as(cai, "select join_group($1)", [open]);
  await as(ana, "select remove_group_member($1, $2)", [open, cai]);
  assert.deepEqual(await find("groups", cai, "football"), [], "someone who was removed");
  await as(ana, "select delete_group($1)", [open]);
  assert.deepEqual(await find("groups", ben, "football"), []);
});

test("topics only for members, for as long as they are", async () => {
  const g = await create(ana, "Private class", true);
  await as(ana, "select * from invite_to_group($1, '{joao_photos}')", [g]);
  await as(ana, "select add_group_post($1, false, 'giraffe exam on Monday')", [g]);
  assert.deepEqual(await bodies("topics", ben, "giraffe"), [], "invited is not in");
  await as(ben, "select join_group($1)", [g]);
  const [t] = await find("topics", ben, "giraffe");
  assert.deepEqual([t.group_id, t.group_name, t.anonymous, t.author_username, t.alias], [g, "Private class", false, "ana_1", null]);
  await as(ana, "select remove_group_member($1, $2)", [g, ben]);
  assert.deepEqual(await bodies("topics", ben, "giraffe"), []);
  await as(ana, "select remove_group_content('group_post', $1)", [t.id]);
  assert.deepEqual(await bodies("topics", ana, "giraffe"), []);
});

test("an anonymous topic shows its alias and nothing about the account", async () => {
  await db.exec("update private.group_posts set created_at = created_at - interval '1 hour'");
  const g = await create(ana, "Hidden voices");
  await as(ben, "select join_group($1)", [g]);
  await as(ben, "select add_group_post($1, true, 'penguin confession')", [g]);
  // For the owner of the group and for the author alike.
  for (const u of [ana, ben]) {
    const [t] = await find("topics", u, "penguin");
    assert.equal(t.anonymous, true);
    assert.match(t.alias, /^[A-Z][a-z]+ \d{4}$/);
    assert.deepEqual([t.author_id, t.author_name, t.author_username, t.author_avatar], [null, null, null, null]);
    assert.equal(new Date(t.created_at).getTime() % 60000, 0, "to the minute");
    assert.ok(!JSON.stringify(t).includes(ben) && !JSON.stringify(t).includes("joao"));
    // Neither the alias nor the author's real name leads to it.
    assert.deepEqual(await bodies("topics", u, t.alias), []);
    assert.deepEqual(await bodies("topics", u, "joao"), []);
  }
});

test("posts by what they say; private messages and anonymous discussions never", async () => {
  await as(ana, "select create_post('Café élan near the gate')");
  await as(ana, "select create_anonymous_thread('elan in secret')");
  const chat = (await as(ana, "select request_conversation($1) id", [ben]))[0].id;
  await as(ben, "select accept_conversation($1)", [chat]);
  await db.query("insert into public.messages (conversation_id, sender_id, body) values ($1, $2, 'elan between us')", [chat, ana]);
  for (const u of [ana, ben]) {
    const found = (await Promise.all(all.map((k) => find(k, u, "elan")))).flat();
    assert.deepEqual(found.map((x) => x.body), ["Café élan near the gate"]);
  }
  assert.deepEqual(await bodies("posts", ben, "gate cafe"), ["Café élan near the gate"], "words in any order");
  assert.deepEqual(await bodies("posts", ben, "gate zoo"), [], "but all of them");
  assert.deepEqual(await bodies("posts", far, "cafe"), [], "another campus");
});

test("friends come first, an exact username before them, and pages do not overlap", async () => {
  await db.query("insert into public.friend_requests (requester_id, recipient_id, status, responded_at) values ($1, $2, 'accepted', now())", [dee, ana]);
  for (let n = 20; n < 60; n++) {
    await db.query("insert into auth.users (id, raw_user_meta_data, email) values ($1, $2, $3)",
      [id(n), { display_name: "Aa Foot", username: `foot_${n}` }, `${n}@example.test`]);
  }
  const first = await find("people", ana, "foot", 100);
  assert.equal(first.length, 30, "never more than 30");
  assert.equal(first[0].username, "dee_1");
  assert.equal((await find("people", ana, "foot_33"))[0].username, "foot_33");
  const rest = await find("people", ana, "foot", 30, 30);
  assert.equal(new Set([...first, ...rest].map((p) => p.id)).size, 42);
  assert.deepEqual(await find("people", ana, "foot", -5, -5), []);
});

test("the app can only hand over words and a page", async () => {
  const open = (await db.query<Row>(`select proname n, proargnames[1:pronargs] a, prosecdef d from pg_proc
    where pronamespace = 'public'::regnamespace and proname like '%search%'
      and has_function_privilege('authenticated', oid, 'execute') order by 1`)).rows;
  assert.deepEqual(open.map((f) => [f.n, f.d]),
    [["search_groups", true], ["search_people", true], ["search_posts", false], ["search_topics", true]]);
  // No way to search as, or for the writing of, somebody else.
  for (const f of open) assert.deepEqual(f.a, ["p_query", "p_limit", "p_offset"]);
});
