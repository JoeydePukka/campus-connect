// web/keyboard/keyboard.js, against a stand-in for the browser. Here because
// these tests run on every pull request.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import { runInNewContext } from "node:vm";

const script = readFileSync(new URL("../../web/keyboard/keyboard.js", import.meta.url), "utf8");
const IPHONE = { userAgent: "Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X)", platform: "iPhone", maxTouchPoints: 5 };

function browser(navigator: object) {
  const on: Record<string, () => void> = {}, timers: (() => void)[] = [];
  const listen = (from: string) => ({ addEventListener: (type: string, f: () => void) => { on[`${from} ${type}`] = f; } });
  const view = { ...listen("view"), offsetTop: 0, scale: 1 };
  const window = {
    ...listen("window"), visualViewport: view, scrollY: 0,
    scrollTo(_: number, y: number) { window.scrollY = y; view.offsetTop = y; },
  };
  runInNewContext(script, { window, navigator, document: listen("document"), setTimeout: (f: () => void) => timers.push(f) });
  return { on, timers, window, view };
}

test("a page pushed up by the keyboard goes back", () => {
  for (const event of ["window scroll", "view scroll", "view resize"]) {
    const b = browser(IPHONE);
    b.window.scrollY = 300;
    b.on[event]();
    assert.equal(b.window.scrollY, 0, event);
    b.view.offsetTop = 300;
    b.on[event]();
    assert.equal(b.view.offsetTop, 0, event);
  }
});

test("also when the push is not announced", () => {
  const b = browser(IPHONE);
  b.on["document focusin"]();
  b.view.offsetTop = 300;
  b.timers.forEach((f) => f());
  assert.equal(b.view.offsetTop, 0);
});

test("a page someone zoomed into is left alone", () => {
  const b = browser(IPHONE);
  Object.assign(b.view, { scale: 2, offsetTop: 300 });
  b.on["view scroll"]();
  assert.equal(b.view.offsetTop, 300);
});

test("iPads too, but no other device", () => {
  assert.ok(browser({ userAgent: "Macintosh", platform: "MacIntel", maxTouchPoints: 5 }).on["view scroll"]);
  for (const other of [
    { userAgent: "Macintosh", platform: "MacIntel", maxTouchPoints: 0 },
    { userAgent: "Mozilla/5.0 (Linux; Android 16)", platform: "Linux armv8l", maxTouchPoints: 5 },
  ]) assert.deepEqual(browser(other).on, {});
});
