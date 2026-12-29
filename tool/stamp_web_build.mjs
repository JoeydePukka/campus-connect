// Prepares a finished web build for publishing. Used by tool/publish_web.mjs.
//
// Browsers may reuse a file for ten minutes under the same address, so students
// could keep running an old version. This gives every build its own addresses and
// writes build.json, which open apps read to offer the new version.
import { createHash } from "node:crypto";
import { existsSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs";
import { join, relative } from "node:path";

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

/** Throws unless the folder may be published. Returns the version. */
export function verify(folder) {
  const read = (name) => {
    if (!existsSync(join(folder, name))) throw new Error(`not publishable: ${name} is missing`);
    return readFileSync(join(folder, name), "utf8");
  };
  const { build } = JSON.parse(read("build.json"));
  if (!/^[0-9a-f]{12}$/.test(build ?? "")) throw new Error("not publishable: no version in build.json");
  const index = read("index.html");
  const local = [...index.matchAll(/<script src="([^"]+)"/g)].map((m) => m[1]);
  for (const [ok, what] of [
    [index.includes(`name="campus-build" content="${build}"`), "version in index.html"],
    [local.some((src) => src.startsWith("flutter_bootstrap.js?")), "bootstrap script"],
    [local.every((src) => src.endsWith(`.js?v=${build}`)), "version on every script"],
    [read("flutter_bootstrap.js").includes(`"mainJsPath":"main.dart.js?v=${build}"`), "version on the app itself"],
    [read("main.dart.js").length > 0, "app"],
    [existsSync(join(folder, ".nojekyll")), ".nojekyll"],
    [!readdirSync(folder, { recursive: true }).some((f) => /\.(map|symbols)$/.test(f)), "removal of source maps"],
  ]) if (!ok) throw new Error(`not publishable: check the ${what}`);
  return build;
}
