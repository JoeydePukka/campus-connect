// Saves and restores a database with the commands in docs/BACKUPS.md, on a
// temporary Postgres of its own. Skipped only on computers without Postgres.
import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, before, test } from "node:test";
import { fileURLToPath } from "node:url";
import { migrations, supabase } from "./setup.ts";

const exe = process.platform === "win32" ? ".exe" : "";
const bin = ["C:/Program Files/PostgreSQL", "/usr/lib/postgresql"]
  .flatMap((d) => existsSync(d) ? readdirSync(d).sort((a, b) => Number(b) - Number(a)).map((v) => join(d, v, "bin")) : [])
  .find((d) => existsSync(join(d, `initdb${exe}`)));
if (!bin && process.env.CI) throw new Error("the checks need Postgres for this test");

const tool = fileURLToPath(new URL("../../tool/backup/backup.mjs", import.meta.url));
const port = String(20000 + (process.pid % 20000));
const work = mkdtempSync(join(tmpdir(), "campus-backup-"));
const copies = mkdtempSync(join(tmpdir(), "campus-copies-"));
const at = (db: string) => `host=127.0.0.1 port=${port} user=postgres dbname=${db}`;
const sql = (db: string, text: string) => execFileSync(join(bin!, "psql"),
  ["-XqAt", "-v", "ON_ERROR_STOP=1", "-d", at(db), "-f", "-"], { input: text, encoding: "utf8", stdio: ["pipe", "pipe", "pipe"] }).replaceAll("\r", "").trim();
const run = (args: string[], env: Record<string, string> = {}) => {
  const r = spawnSync(process.execPath, [tool, ...args], {
    encoding: "utf8", env: { ...process.env, PG_BIN: bin!, PGPASSWORD: "invented", BACKUP_TARGET: at("live"), ...env },
  });
  return { code: r.status, text: r.stdout + r.stderr };
};
const restore = (db: string, env = {}) => run(["restore", copy], { RESTORE_TARGET: at(db), RESTORE_PASSWORD: "x", ...env });
// A fingerprint and a count of every table that is restored.
const contents = (db: string) => sql(db, `
  select format('%I.%I ', schemaname, tablename) || (xpath('/row/c/text()', query_to_xml(format(
    'select md5(coalesce(string_agg(x::text, ''|'' order by x::text), '''')) || count(*) c from %I.%I x', schemaname, tablename), false, true, '')))[1]::text
  from pg_tables where schemaname in ('public', 'private', 'auth') order by 1`);
let copy: string;

const skip = bin ? false : "no Postgres on this computer";
before(() => {
  if (!bin) return;
  execFileSync(join(bin, "initdb"), ["--no-sync", "-D", work, "-U", "postgres", "-A", "trust", "-E", "UTF8", "--locale=C"], { stdio: "ignore" });
  const options = `-p ${port} -c listen_addresses=127.0.0.1 -c fsync=off` + (exe ? "" : ` -k ${work}`);
  execFileSync(join(bin, "pg_ctl"), ["-D", work, "-o", options, "-l", join(work, "log"), "-w", "start"], { stdio: "ignore" });
  sql("postgres", "create database live;");
  sql("live", [supabase, ...migrations].join("\n"));
  for (const db of ["fresh", "used", "older"]) sql("postgres", `create database ${db} template live;`);
  sql("live", String.raw`
    insert into auth.users select gen_random_uuid(), json_build_object('display_name', 'Élève 学生 ' || i)::jsonb from generate_series(1, 20) i;
    do $$ declare u uuid; t uuid; begin
      for u in select id from auth.users loop
        perform set_config('request.jwt.claim.sub', u::text, true);
        if t is null then t := public.create_anonymous_thread(E'line one\nline\ttwo \\ "quoted" مرحبا');
        else perform public.add_anonymous_comment(t, 'hello'); end if;
        perform public.create_post('a post');
      end loop; end $$;`);
  const saved = run(["save", copies]);
  assert.equal(saved.code, 0, saved.text);
  copy = join(copies, readdirSync(copies).find((f) => f.endsWith(".ccbackup"))!);
});
after(() => {
  if (bin) spawnSync(join(bin, "pg_ctl"), ["-D", work, "-m", "immediate", "-w", "stop"], { stdio: "ignore" });
  for (const d of [work, copies]) rmSync(d, { recursive: true, force: true, maxRetries: 10, retryDelay: 200 });
});

test("the documented command restores every table", { skip }, () => {
  const r = restore("fresh");
  assert.equal(r.code, 0, r.text);
  assert.match(r.text, /Restored and checked: 20 accounts/);
  assert.equal(contents("fresh"), contents("live"));
  // Checks and triggers work again, and the app's functions too.
  assert.equal(sql("fresh", `begin; select set_config('request.jwt.claim.sub', (select id::text from auth.users limit 1), true) <> '';
    select public.create_post('after') is not null; rollback;`), "t\nt");
  assert.throws(() => sql("fresh", "delete from private.moderation_log;"), /only grow/);
});

test("a copy is unreadable without its password", { skip }, () => {
  const file = readFileSync(copy);
  for (const text of ["line one", "Élève", "display_name", "PGDMP"]) assert.ok(!file.includes(text), text);
  const empty = contents("used");
  assert.match(restore("used", { PGPASSWORD: "wrong" }).text, /wrong password/);
  assert.equal(contents("used"), empty);
});

test("a target with accounts and the live project are refused", { skip }, () => {
  sql("used", "insert into auth.users values (gen_random_uuid(), '{\"display_name\":\"Someone\"}');");
  const before = contents("used");
  const r = restore("used");
  assert.notEqual(r.code, 0);
  assert.match(r.text, /already has accounts/);
  assert.equal(contents("used"), before);
  assert.match(run(["restore", copy], { RESTORE_TARGET: "host=x user=postgres.dikjcsbuhtyjzoqqxmxx" }).text, /live project/);
});

test("a failure halfway leaves the target as it was", { skip }, () => {
  // Loaded after many other tables, and its rows do not fit.
  sql("older", "alter table public.user_settings drop column preferred_language;");
  const before = contents("older");
  const r = restore("older");
  assert.notEqual(r.code, 0);
  assert.match(r.text, /preferred_language/);
  assert.equal(contents("older"), before);
});

test("a source without accounts is no backup, and removes none", { skip }, () => {
  for (let i = 1; i <= 15; i++) writeFileSync(join(copies, `campus-connect-202601${String(i).padStart(2, "0")}T000000Z.ccbackup`), "");
  writeFileSync(join(copies, "something else.txt"), "");
  const count = () => readdirSync(copies).filter((f) => f.endsWith(".ccbackup")).length;
  const r = run(["save", copies], { BACKUP_TARGET: at("older") });
  assert.notEqual(r.code, 0);
  assert.match(r.text, /nothing in auth\.users/);
  assert.equal(count(), 16);
  // A good one keeps the newest 14, and touches nothing else.
  assert.equal(run(["save", copies]).code, 0);
  assert.equal(count(), 14);
  assert.ok(existsSync(copy) && existsSync(join(copies, "something else.txt")));
});
