// The publishing step in tool/stamp_web_build.mjs. It is here because these
// tests run on every pull request.
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
// @ts-ignore: plain JavaScript
import { stamp, verify } from "../../tool/stamp_web_build.mjs";

const page = readFileSync(new URL("../../web/index.html", import.meta.url), "utf8");

test("every build gets its own addresses, and source maps are not published", () => {
  const make = (main: string, icon = "icons") => {
    const dir = mkdtempSync(join(tmpdir(), "build-"));
    mkdirSync(join(dir, "assets/fonts"), { recursive: true });
    const write = (name: string, text: string) => writeFileSync(join(dir, name), text);
    write("index.html", page);
    write("flutter_bootstrap.js", '{"builds":[{"mainJsPath":"main.dart.js"}]}');
    write("main.dart.js", main);
    write("main.dart.js.map", "source");
    write("assets/fonts/Icons.otf", icon);
    write("assets/NOTICES", "x".repeat(200_000));
    assert.throws(() => verify(dir), /not publishable/, "never without the stamp");
    const build = stamp(dir);
    const read = (name: string) => readFileSync(join(dir, name), "utf8");
    return { dir, build, index: read("index.html"), boot: read("flutter_bootstrap.js"), info: JSON.parse(read("build.json")) };
  };
  const one = make("one"), same = make("one"), two = make("two"), icons = make("one", "new icons");
  try {
    assert.match(one.build, /^[0-9a-f]{12}$/);
    assert.equal(one.build, same.build);
    assert.equal(new Set([one.build, two.build, icons.build]).size, 3);
    assert.ok(one.index.includes(`name="campus-build" content="${one.build}"`));
    for (const script of ["flutter_bootstrap.js", "update/update.js", "push/push.js", "photos/photos.js"]) {
      assert.ok(one.index.includes(`src="${script}?v=${one.build}"`), script);
    }
    assert.ok(one.boot.includes(`"mainJsPath":"main.dart.js?v=${one.build}"`));
    assert.deepEqual(one.info, { build: one.build, files: ["assets/fonts/Icons.otf"] });
    assert.ok(!existsSync(join(one.dir, "main.dart.js.map")) && existsSync(join(one.dir, ".nojekyll")));
    assert.throws(() => stamp(one.dir), /already stamped/);

    // Nothing incomplete passes the check that guards publishing.
    assert.equal(verify(one.dir), one.build);
    const spoil = (name: string, text: string) => {
      const file = join(one.dir, name), old = existsSync(file) ? readFileSync(file) : null;
      writeFileSync(file, text);
      assert.throws(() => verify(one.dir), /not publishable/, name);
      if (old) writeFileSync(file, old); else rmSync(file);
      assert.equal(verify(one.dir), one.build);
    };
    spoil("build.json", "{}");
    spoil("index.html", page);
    spoil("index.html", one.index.replace(`push/push.js?v=${one.build}`, "push/push.js"));
    spoil("flutter_bootstrap.js", '{"builds":[{"mainJsPath":"main.dart.js"}]}');
    spoil("main.dart.js.map", "source");
  } finally {
    for (const x of [one, same, two, icons]) rmSync(x.dir, { recursive: true });
  }
});

test("publishing refuses a checkout of another repository, and leaves it alone", () => {
  const site = mkdtempSync(join(tmpdir(), "site-"));
  const env = { ...process.env, GIT_AUTHOR_NAME: "t", GIT_AUTHOR_EMAIL: "t@example.invalid",
    GIT_COMMITTER_NAME: "t", GIT_COMMITTER_EMAIL: "t@example.invalid" };
  const git = (...args: string[]) => {
    const r = spawnSync("git", args, { cwd: site, env, encoding: "utf8" });
    assert.equal(r.status, 0, r.stderr);
    return r.stdout.trim();
  };
  const publish = () => {
    const r = spawnSync(process.execPath, [new URL("../../tool/publish_web.mjs", import.meta.url).pathname.replace(/^\/(\w:)/, "$1"), site],
      { env, encoding: "utf8", timeout: 20_000 });
    assert.notEqual(r.status, 0);
    return r.stderr;
  };
  const ours = "https://github.com/JoeydePukka/campus-connect.git";
  const wrong = /not a checkout of the Campus Connect repository/;
  try {
    git("init", "-q", "-b", "gh-pages");
    writeFileSync(join(site, "precious.txt"), "keep me");
    git("add", "-A");
    git("commit", "-qm", "someone else's site");
    const before = git("rev-parse", "HEAD");
    assert.match(publish(), /remote failed/, "no origin at all");
    git("remote", "add", "origin", ours);
    for (const url of ["https://github.com/JoeydePukka/another-site.git", "https://github.com/someone/campus-connect.git",
      "https://github.com/JoeydePukka/campus-connect-2.git", "https://example.com/JoeydePukka/campus-connect.git"]) {
      git("remote", "set-url", "origin", url);
      assert.match(publish(), wrong, url);
    }
    git("remote", "set-url", "origin", ours);
    git("remote", "set-url", "--push", "origin", "https://github.com/someone/else.git");
    assert.match(publish(), wrong, "a push would go elsewhere");
    assert.equal(git("rev-parse", "HEAD"), before);
    assert.equal(git("status", "--porcelain"), "");
    assert.equal(readFileSync(join(site, "precious.txt"), "utf8"), "keep me");

    // The right repository passes this check and is stopped by the next one.
    git("remote", "set-url", "--push", "origin", ours);
    writeFileSync(join(site, "unsaved.txt"), "work in progress");
    assert.match(publish(), /uncommitted changes/);
    assert.ok(existsSync(join(site, "unsaved.txt")));
  } finally {
    rmSync(site, { recursive: true, force: true });
  }
});
