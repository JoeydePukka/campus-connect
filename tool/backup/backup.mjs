// Encrypted copies of the live database. See docs/BACKUPS.md.
//
//   node backup.mjs save <folder>            needs PGPASSWORD
//   node backup.mjs open <file> <out.dump>   needs PGPASSWORD as it was then
//
// The database password is also the key of the copy, so there is one thing to
// keep safe. Nothing unencrypted is written to disk when saving.
import { spawn } from "node:child_process";
import { createCipheriv, createDecipheriv, randomBytes, scryptSync } from "node:crypto";
import { closeSync, existsSync, fsyncSync, openSync, readdirSync, readFileSync, renameSync, unlinkSync, writeFileSync, writeSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const MAGIC = Buffer.from("CCBACKUP1");
const KEEP = 14;
const NAME = /^campus-connect-\d{8}T\d{6}Z\.ccbackup$/;
const SCHEMAS = ["public", "private", "auth", "storage", "supabase_migrations"];
// Without these a copy is useless, so a copy that lacks them is a failure.
const NEEDED = ["auth.users", "public.profiles", "private.anonymous_participants"];

const bin = process.env.PG_BIN ?? "C:/Program Files/PostgreSQL/19/bin";
const here = dirname(fileURLToPath(import.meta.url)).replaceAll("\\", "/");
// The certificate proves that this is Supabase. It is the one they publish.
const target = process.env.BACKUP_TARGET ??
  "host=aws-1-ap-southeast-1.pooler.supabase.com port=5432 user=postgres.dikjcsbuhtyjzoqqxmxx dbname=postgres " +
  `connect_timeout=30 sslmode=verify-full sslrootcert='${here}/supabase-ca.crt'`;
const password = process.env.PGPASSWORD;

const keyFor = (salt) => scryptSync(password, salt, 32, { N: 2 ** 16, r: 8, p: 1, maxmem: 2 ** 27 });

function run(tool, args, input) {
  return new Promise((resolve, reject) => {
    const child = spawn(join(bin, tool), args, { windowsHide: true });
    const out = [];
    let err = "";
    child.stdout.on("data", (d) => out.push(d));
    child.stderr.on("data", (d) => (err += d));
    child.on("error", reject);
    child.on("close", (code) => code === 0 ? resolve(Buffer.concat(out)) : reject(new Error(`${tool}: ${err.trim().slice(0, 400)}`)));
    child.stdin.on("error", () => {});
    child.stdin.end(input);
  });
}

export function seal(plain) {
  const salt = randomBytes(16), iv = randomBytes(12);
  const cipher = createCipheriv("aes-256-gcm", keyFor(salt), iv);
  const body = Buffer.concat([cipher.update(plain), cipher.final()]);
  return Buffer.concat([MAGIC, salt, iv, cipher.getAuthTag(), body]);
}

export function unseal(file) {
  const at = MAGIC.length;
  if (!file.subarray(0, at).equals(MAGIC)) throw new Error("not a Campus Connect backup");
  const decipher = createDecipheriv("aes-256-gcm", keyFor(file.subarray(at, at + 16)), file.subarray(at + 16, at + 28));
  decipher.setAuthTag(file.subarray(at + 28, at + 44));
  try {
    return Buffer.concat([decipher.update(file.subarray(at + 44)), decipher.final()]);
  } catch {
    throw new Error("wrong password, or the file is damaged");
  }
}

async function rowsIn(dump) {
  const sql = (await run("pg_restore", ["--data-only", "-f", "-"], dump)).toString("utf8");
  const rows = {};
  let table = null;
  for (const line of sql.split("\n")) {
    if (table) {
      if (line.startsWith("\\.")) table = null;
      else rows[table]++;
    } else {
      const copy = /^COPY (\S+) .*FROM stdin;/.exec(line);
      if (copy) rows[(table = copy[1])] = 0;
    }
  }
  return rows;
}

async function save(folder) {
  const dump = await run("pg_dump", ["-w", "-Fc", "--no-owner", ...SCHEMAS.flatMap((s) => ["-n", s]), "-d", target]);
  const stamp = new Date().toISOString().replace(/[-:]|\.\d+/g, "");
  const path = join(folder, `campus-connect-${stamp}.ccbackup`);
  const fd = openSync(`${path}.part`, "wx");
  writeSync(fd, seal(dump));
  fsyncSync(fd);
  closeSync(fd);
  // Read back what is on the disk, not what is in memory.
  const rows = await rowsIn(unseal(readFileSync(`${path}.part`)));
  const missing = NEEDED.filter((t) => !rows[t]);
  if (missing.length) {
    unlinkSync(`${path}.part`);
    throw new Error(`the copy has nothing in ${missing.join(", ")}`);
  }
  renameSync(`${path}.part`, path);
  // Older copies go only after a good new one.
  const old = readdirSync(folder).filter((f) => NAME.test(f)).sort().slice(0, -KEEP);
  for (const f of old) unlinkSync(join(folder, f));
  const total = Object.values(rows).reduce((a, b) => a + b, 0);
  return `${rows["auth.users"]} accounts, ${total} rows, ${Math.ceil(dump.length / 1024)} KB`;
}

const [mode, a, b] = process.argv.slice(2);
if (!password || !(mode === "save" && a || mode === "open" && a && b)) {
  console.error("usage: backup.mjs save <folder> | open <file> <out.dump>, with PGPASSWORD set");
  process.exit(2);
}
try {
  if (mode === "open") {
    if (existsSync(b)) throw new Error(`${b} exists already`);
    writeFileSync(b, unseal(readFileSync(a)), { flag: "wx" });
    console.log("opened. This file is NOT encrypted: delete it when you are done.");
  } else {
    const what = await save(a);
    writeFileSync(join(a, "LAST BACKUP.txt"), `Last good backup: ${new Date().toString()}\r\n${what}\r\n`);
    console.log(`Backup saved and checked: ${what}`);
  }
} catch (e) {
  if (mode === "save") writeFileSync(join(a, "LAST PROBLEM.txt"), `${new Date().toString()}\r\n${e.message}\r\n`);
  console.error(`FAILED: ${e.message}`);
  process.exit(1);
}
