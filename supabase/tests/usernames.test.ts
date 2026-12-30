// Usernames and profile pictures, on the real migrations.
import assert from "node:assert/strict";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";
import { migrations, supabase } from "./setup.ts";

const db = new PGlite();
type Row = Record<string, any>;
const id = (n: number) => `00000000-0000-4000-8000-0000000000${n}`;
const [old1, old2, ana, ben, far] = [10, 11, 12, 13, 14].map(id);

async function as(user: string | null, sql: string, params: unknown[] = [], role = "authenticated", headers = ""): Promise<Row[]> {
  return db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true), set_config('request.headers', $2, true)", [user ?? "", headers]);
    await tx.exec(`set local role ${role}`);
    return (await tx.query(sql, params)).rows as Row[];
  });
}
const server = (sql: string, params: unknown[] = []) => as(null, sql, params, "service_role");
const denied = (p: Promise<unknown>, code = "42501") => assert.rejects(p, { code });
const signUp = (user: string, username?: string, name = "Same Name") => db.query("insert into auth.users values ($1, $2)",
  [user, { display_name: name, ...(username !== undefined && { username }) }]);
const username = async (user: string) =>
  (await db.query<Row>("select username u from profiles where id = $1", [user])).rows[0]?.u;
const status = async (name: string | null, ip = "1.1.1.1") =>
  (await as(null, "select username_status($1) s", [name], "anon", JSON.stringify({ "cf-connecting-ip": ip })))[0].s;

before(async () => {
  await db.exec(supabase);
  for (const sql of migrations.slice(0, -1)) await db.exec(sql);
  // Accounts and a post from before usernames.
  await signUp(old1, undefined, "Old Student");
  await signUp(old2, undefined, "Old Student");
  await as(old1, "insert into posts (body) values ('from before')");
  await db.exec(migrations.at(-1)!);
  await signUp(ana, "  Ana_01 ");
  await signUp(ben, "ben");
  await signUp(far, "far");
  await db.exec("insert into campuses (code, name) values ('OTHER', 'Other')");
  await db.query("update profiles set campus_id = (select id from campuses where code = 'OTHER') where id = $1", [far]);
});

test("existing accounts keep everything, have no username, and claim one once", async () => {
  assert.deepEqual([await username(old1), await username(old2)], [null, null]);
  const [p] = await as(ben, "select author_name n, author_username u from post_feed where body = 'from before'");
  assert.deepEqual([p.n, p.u], ["Old Student", null], "no name is made up");

  await denied(as(old1, "select choose_username('Ana_01')"), "23505");
  await denied(as(old1, "select choose_username('no spaces')"), "22023");
  await denied(as(old1, "select choose_username(null)"), "22023");
  await denied(as(old1, "update profiles set username = 'direct' where id = $1", [old1]));
  assert.equal(await username(old1), null, "a refused choice is not used up");
  assert.equal((await as(old1, "select choose_username(' Old_One ') u"))[0].u, "old_one");
  await denied(as(old1, "select choose_username('second')"));
  assert.equal(await username(old1), "old_one");
  assert.equal((await as(ben, "select author_username u from post_feed where body = 'from before'"))[0].u, "old_one");
});

test("a username comes with the account, or there is no account", async () => {
  assert.equal(await username(ana), "ana_01", "trimmed and lowercase");
  const nobody = id(20);
  for (const [name, code] of [["ANA_01", "23505"], ["ab", "22023"], ["usx3", "22023"]] as const) {
    await denied(signUp(nobody, name), code);
    assert.equal((await db.query("select 1 from auth.users where id = $1", [nobody])).rows.length, 0);
  }
  // An older copy of the app sends none.
  await signUp(nobody, undefined);
  assert.equal(await username(nobody), null, "to be claimed before going on");
});

test("which usernames are allowed", async () => {
  for (const ok of ["abc", "a_1", "a".repeat(20), "usxfan", "modest", "helpful", "ANA_02"]) {
    assert.equal(await status(ok), "available", ok);
  }
  for (const bad of [null, "", "ab", "a".repeat(21), "1abc", "_abc", "a b", "a.b", "@abc", "lín", "аbc", "abc\n",
    "usx", "usx0", "USX12", "usx_3", "admin", "Moderator_1", "campus_connect", "campusconnect", "support"]) {
    assert.equal(await status(bad), "invalid", String(bad));
  }
});

test("nobody can change a username, not even the server", async () => {
  await denied(as(ana, "update profiles set username = 'other' where id = $1", [ana]));
  await denied(server("update profiles set username = 'other' where id = $1", [ana]));
  await denied(as(ana, "select choose_username('other')"));
  await denied(as(null, "select choose_username('other')", [], "anon"));
  // The name shown above it can still change.
  await as(ana, "update profiles set display_name = 'Ana B' where id = $1", [ana]);
  await as(ana, "update profiles set display_name = 'Hacked' where id = $1", [ben]);
  assert.equal((await as(ana, "select display_name n from profiles where id = $1", [ben]))[0].n, "Same Name");
  await denied(as(ana, "update profiles set display_name = '   ' where id = $1", [ana]), "23514");
});

test("availability says nothing about who, and is limited", async () => {
  assert.equal(await status("Ben"), "taken");
  assert.equal(await status("free_name"), "available");
  for (let i = 0; i < 130; i++) await status("ben", "2.2.2.2");
  assert.equal(await status("ben", "2.2.2.2"), "busy");
  assert.equal(await status("ben", "3.3.3.3"), "taken", "others are not affected");
  const kept = (await db.query<Row>("select * from private.username_checks")).rows;
  assert.ok(!JSON.stringify(kept).includes("2.2.2.2"));
  await db.exec("update private.username_checks set minute = minute - interval '11 minutes'");
  await status("ben", "4.4.4.4");
  assert.equal((await db.query("select 1 from private.username_checks")).rows.length, 1);
  await denied(as(ana, "select * from private.username_checks"));
  await denied(as(ana, "select * from private.retired_usernames"));
});

test("the username of a deleted account is never given to someone else", async () => {
  await signUp(id(23), undefined);
  await db.query("delete from auth.users where id = $1", [id(23)]); // Never claimed one.
  const gone = id(21);
  await signUp(gone, "gone_girl");
  await db.query("delete from auth.users where id = $1", [gone]);
  assert.equal(await status("gone_girl"), "taken");
  await denied(signUp(id(22), "gone_girl"), "23505");
  await denied(as(old2, "select choose_username('gone_girl')"), "23505");
  assert.deepEqual((await db.query<Row>("select column_name c from information_schema.columns where table_name = 'retired_usernames'")).rows, [{ c: "username" }]);
});

test("suspended students cannot claim one", async () => {
  await db.query("update profiles set suspended_at = now() where id = $1", [old2]);
  await denied(as(old2, "select choose_username('late')"));
  await db.query("update profiles set suspended_at = null where id = $1", [old2]);
});

const upload = async (user: string) => {
  const file = (await server("select claim_avatar_upload($1, 512, 512) id", [user]))[0].id as string;
  await server("insert into storage.objects (bucket_id, name, metadata) values ('avatars', $1, '{\"size\": 1000}')", [`${file}.jpg`]);
  await server("select keep_avatar($1, $2)", [user, file]);
  return file;
};
const opens = async (user: string | null, file: string) =>
  (await as(user, "select 1 from storage.objects where bucket_id = 'avatars' and name = $1", [`${file}.jpg`])).length === 1;

test("a picture opens for those who can read the profile, and only the owner changes it", async () => {
  const first = await upload(ana);
  assert.ok(await opens(ben, first) && await opens(ana, first));
  assert.equal(await opens(far, first), false, "another campus");
  assert.equal(await opens(null, first), false);
  await denied(as(null, "select 1 from storage.objects", [], "anon"));

  await denied(as(ben, "update profiles set avatar = $1 where id = $2", [first, ben]));
  await denied(as(ben, "select claim_avatar_upload($1, 512, 512)", [ana]));
  await denied(as(ben, "select keep_avatar($1, $2)", [ana, first]));
  await denied(server("select keep_avatar($1, $2)", [ben, first]), "42501");
  await as(ben, "select remove_avatar()");
  assert.ok(await opens(ben, first), "removing one's own leaves others alone");

  const second = await upload(ana);
  assert.equal(await opens(ben, first), false, "the replaced one is closed at once");
  assert.ok(await opens(ben, second));
  await as(ana, "insert into posts (body) values ('with a face')");
  assert.equal((await as(ben, "select author_avatar a from post_feed where body = 'with a face'"))[0].a, second);
  await as(ana, "select remove_avatar()");
  assert.equal(await opens(ana, second), false);

  await db.exec("update storage.objects set created_at = now() - interval '2 hours'");
  const third = await upload(ana);
  const left = (await server("select leftover_avatars() n")).map((r) => r.n).sort();
  assert.deepEqual(left, [`${first}.jpg`, `${second}.jpg`].sort());
  assert.ok(!left.includes(`${third}.jpg`));
  await db.exec("insert into private.push_config (function_url) values ('https://x.test/functions/v1/push') on conflict do nothing");
  await db.exec("update private.push_config set function_url = 'https://x.test/functions/v1/push'");
  await db.exec("select private.sweep_photos()");
  assert.deepEqual((await db.query<Row>("select url from net.calls")).rows.at(-1), { url: "https://x.test/functions/v1/photos?sweep=1" });
});

test("pictures are small squares, ten a day, and not photos of posts", async () => {
  for (const [w, h] of [[512, 400], [600, 600], [8, 8]]) {
    await denied(server("select claim_avatar_upload($1, $2, $3)", [ben, w, h]), "22023");
  }
  const photo = (await server("select claim_photo_upload($1, 512, 512) id", [ben]))[0].id;
  await denied(server("select keep_avatar($1, $2)", [ben, photo]));
  const file = await upload(ben);
  await denied(as(ben, "select create_post('x', $1)", [[file]]), "P0410");
  for (let i = 0; i < 9; i++) await server("select claim_avatar_upload($1, 512, 512)", [ben]);
  await denied(server("select claim_avatar_upload($1, 512, 512)", [ben]), "P0429");
});

test("a deleted comment shows no name, username or picture", async () => {
  const p = (await as(ana, "select id from posts where author_id = $1 limit 1", [ana]))[0].id;
  const c = (await as(ana, "select add_comment(p_post => $1, p_body => 'parent') id", [p]))[0].id;
  await as(ben, "select add_comment(p_post => $1, p_body => 'child', p_parent => $2)", [p, c]);
  await as(ana, "select delete_content('comment', $1)", [c]);
  const [row] = await as(ben, "select author_name, author_username, author_avatar from comment_feed where id = $1", [c]);
  assert.deepEqual(row, { author_name: "", author_username: null, author_avatar: null });
});

test("anonymous data has exactly the fields it had, none of them about a person", async () => {
  const columns = async (view: string) => (await db.query<Row>(
    "select column_name c from information_schema.columns where table_schema = 'public' and table_name = $1 order by 1", [view])).rows.map((r) => r.c);
  assert.deepEqual(await columns("anonymous_feed"), ["body", "comment_count", "created_at", "edit_seconds", "edited", "id", "lang", "mine", "my_vote", "photos", "score", "version"]);
  assert.deepEqual(await columns("anonymous_comment_feed"), ["alias_no", "body", "created_at", "deleted", "edit_seconds", "edited", "id", "lang", "mentions", "my_vote", "parent_id", "photos", "score", "sticker", "thread_id", "version"]);

  const t = (await as(ana, "select create_anonymous_thread('secret') id"))[0].id;
  await as(ben, "select add_anonymous_comment(p_thread => $1, p_body => 'answer')", [t]);
  const seen = JSON.stringify([await as(old1, "select * from anonymous_feed"), await as(old1, "select * from anonymous_comment_feed"),
    await as(old1, "select * from anonymous_threads"), await as(old1, "select * from anonymous_comments"),
    await as(ana, "select * from my_alias_chats()"), await as(ana, "select kind, thread_id, alias_no, actor_id from notifications where thread_id is not null")]);
  assert.ok(seen.includes(t), "the author was told, by alias");
  const people = (await db.query<Row>("select id, username, avatar from profiles")).rows;
  for (const x of people.flatMap((r) => [r.id, r.username, r.avatar]).filter(Boolean)) {
    assert.ok(!seen.includes(`"${x}"`), `anonymous data mentions ${x}`);
  }
});
