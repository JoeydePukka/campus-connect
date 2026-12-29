// Prepares a finished web build for publishing: node tool/stamp_web_build.mjs <folder>
//
// Browsers may reuse a file for ten minutes under the same address, so students
// could keep running an old version. This gives every build its own addresses and
// writes build.json, which open apps read to offer the new version.
import { createHash } from "node:crypto";
import { readdirSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs";
import { join, relative } from "node:path";
import { pathToFileURL } from "node:url";

const SMALL = 100_000;

export function stamp(folder) {
  const path = (name) => join(folder, name);
  const files = readdirSync(folder, { recursive: true, withFileTypes: true })
    .filter((f) => f.isFile()).map((f) => join(f.parentPath, f.name));
  // Everything that decides how the app behaves, so a change in any gives a new number.
  const hash = createHash("sha256");
  const parts = files.filter((f) => /\.(js|html|json|bin|otf)$/.test(f)
    && !/build\.json$|version\.json$|service_worker\.js$/.test(f)
    && !/[\\/](canvaskit|translator[\\/].*models)[\\/]/.test(f)).sort();
  const index = readFileSync(path("index.html"), "utf8");
  if (!index.includes('name="campus-build" content=""')) throw new Error("already stamped, or not a build");
  for (const f of parts) hash.update(relative(folder, f).replaceAll("\\", "/")).update(readFileSync(f));
  const build = hash.digest("hex").slice(0, 12);

  let scripts = 0;
  writeFileSync(path("index.html"), index
    .replace('name="campus-build" content=""', `name="campus-build" content="${build}"`)
    .replace(/<script src="([\w./-]+\.js)"/g, (_, src) => { scripts++; return `<script src="${src}?v=${build}"`; }));
  const boot = readFileSync(path("flutter_bootstrap.js"), "utf8");
  const versioned = boot.replaceAll('"mainJsPath":"main.dart.js"', `"mainJsPath":"main.dart.js?v=${build}"`);
  if (scripts < 2 || versioned === boot) throw new Error("the build looks different than expected");
  writeFileSync(path("flutter_bootstrap.js"), versioned);
  writeFileSync(path("build.json"), JSON.stringify({
    build,
    files: files.filter((f) => relative(folder, f).startsWith("assets") && statSync(f).size < SMALL)
      .map((f) => relative(folder, f).replaceAll("\\", "/")).sort(),
  }));
  // Never published: they contain the readable source.
  for (const f of files) if (/\.(map|symbols)$/.test(f)) rmSync(f);
  writeFileSync(path(".nojekyll"), "");
  return build;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  console.log(stamp(process.argv[2]));
}
