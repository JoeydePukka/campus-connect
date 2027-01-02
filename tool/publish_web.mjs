// The only way to publish the web app:
//
//   node tool/publish_web.mjs <folder with a checkout of gh-pages>
//
// Builds, stamps and checks, then commits to that checkout. It stops before
// changing anything there if a step fails. Pushing the commit is what publishes.
import { spawnSync } from "node:child_process";
import { cpSync, existsSync, readdirSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { isAbsolute, join, relative, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";
import { stamp, verify } from "./stamp_web_build.mjs";

const project = fileURLToPath(new URL("..", import.meta.url));
const output = join(project, "build", "web-pages");
const site = process.argv[2] && resolve(process.argv[2]);

function run(command, args, options = {}) {
  const result = spawnSync(command, args, { cwd: project, encoding: "utf8", ...options });
  if (result.error || result.status !== 0) {
    throw new Error(`${command} ${args[0]} failed: ${result.error ?? result.stderr ?? ""}`);
  }
  return result.stdout?.trim();
}
const git = (folder, ...args) => run("git", args, { cwd: folder });

// Where a push would go, too: it can be set apart from where the files came from.
const isCampusConnect = (folder) => [[], ["--push"]].every((kind) =>
  git(folder, "remote", "get-url", "--all", ...kind, "origin").split(/\r?\n/).every((url) =>
    /^(https:\/\/([^/@]+@)?github\.com\/|git@github\.com:|ssh:\/\/git@github\.com\/)JoeydePukka\/campus-connect(\.git)?\/?$/i.test(url)));

// Everything in the folder is replaced, so be sure it is the right one.
if (site && existsSync(site)) {
  // The real places, whatever links or spelling led there.
  const [target, source] = [site, project].map((folder) => realpathSync.native(folder));
  const holds = (outer, inner) => {
    const way = relative(outer, inner);
    return way !== ".." && !way.startsWith(`..${sep}`) && !isAbsolute(way);
  };
  if (holds(target, source) || holds(source, target)) {
    throw new Error("the gh-pages checkout must be outside the project folder, and not contain it");
  }
}
if (!site || !existsSync(join(site, ".git")) || git(site, "branch", "--show-current") !== "gh-pages") {
  throw new Error("give the folder of a gh-pages checkout");
}
for (const folder of [site, project]) {
  if (!isCampusConnect(folder)) throw new Error(`${folder} is not a checkout of the Campus Connect repository`);
}
git(site, "var", "GIT_AUTHOR_IDENT"); // Fails now, not after the build, if no author is set.
if (git(site, "status", "--porcelain")) throw new Error("the gh-pages checkout has uncommitted changes");
if (git(project, "status", "--porcelain")) throw new Error("commit the project first: the site must match a commit");

rmSync(output, { recursive: true, force: true });
run(process.platform === "win32" ? "flutter.bat" : "flutter", [
  "build", "web", "--release", "--no-web-resources-cdn", "--no-wasm-dry-run", "--base-href", "/",
  "--dart-define-from-file=config/supabase.local.json", "-o", "build/web-pages",
], { stdio: ["ignore", "inherit", "inherit"], shell: process.platform === "win32" });
stamp(output);
const build = verify(output);

for (const name of readdirSync(site)) if (name !== ".git") rmSync(join(site, name), { recursive: true });
cpSync(output, site, { recursive: true });
writeFileSync(join(site, "CNAME"), "mycampusconnect.app\n");
verify(site);
git(site, "add", "-A");
git(site, "commit", "-m", `Publish ${build} from ${git(project, "rev-parse", "--short", "HEAD")}`);
console.log(`Ready: version ${build}. Publish it with: git -C "${site}" push`);
