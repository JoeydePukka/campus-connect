// web/keyboard/keyboard.js, against a stand-in for the browser. Here because
// these tests run on every pull request.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import { runInNewContext } from "node:vm";

const script = readFileSync(new URL("../../web/keyboard/keyboard.js", import.meta.url), "utf8");
const IPHONE = { userAgent: "Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X)", platform: "iPhone", maxTouchPoints: 5 };

function browser(navigator: object) {
  const on: Record<string, (event?: object) => void> = {};
  let timers: { id: number; at: number; f: () => void }[] = [], now = 0, last = 0;
  const listen = (from: string) => ({ addEventListener: (type: string, f: () => void) => { on[`${from} ${type}`] = f; } });
  const view = { ...listen("view"), offsetTop: 0, scale: 1 };
  const window = {
    ...listen("window"), visualViewport: view, scrollY: 0,
    scrollTo(_: number, y: number) { window.scrollY = y; view.offsetTop = y; },
  };
  runInNewContext(script, {
    window, navigator, document: listen("document"),
    setTimeout: (f: () => void, ms: number) => { timers.push({ id: ++last, at: now + ms, f }); return last; },
    clearTimeout: (id: number) => { timers = timers.filter((t) => t.id !== id); },
  });
  const pass = (ms: number) => {
    now += ms;
    const due = timers.filter((t) => t.at <= now).sort((a, b) => a.at - b.at);
    timers = timers.filter((t) => t.at > now);
    due.forEach((t) => t.f());
  };
  const focus = (type: "focusin" | "focusout", tagName = "TEXTAREA") => on[`document ${type}`]({ composedPath: () => [{ tagName }] });
  return { on, pass, focus, window, view };
}

test("a page pushed up by the keyboard goes back", () => {
  for (const event of ["window scroll", "view scroll", "view resize"]) {
    const b = browser(IPHONE);
    b.focus("focusin");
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
  b.focus("focusin", "INPUT");
  b.view.offsetTop = 300;
  b.pass(300);
  assert.equal(b.view.offsetTop, 0);
});

test("scrolling a long page is left alone, before and after typing", () => {
  const b = browser(IPHONE);
  const scrolls = (when: string) => {
    for (const y of [40, 400, 4000]) {
      b.window.scrollY = b.view.offsetTop = y;
      for (const event of ["window scroll", "view scroll", "view resize"]) b.on[event]();
      b.pass(1000);
      assert.deepEqual([b.window.scrollY, b.view.offsetTop], [y, y], when);
    }
    b.window.scrollY = b.view.offsetTop = 0;
  };
  scrolls("before typing");
  b.focus("focusin", "FLUTTER-VIEW");
  scrolls("something else has the focus");
  b.focus("focusin");
  b.window.scrollY = 300;
  b.on["window scroll"]();
  assert.equal(b.window.scrollY, 0, "while typing");
  b.focus("focusout");
  b.window.scrollY = 300;
  b.pass(500);
  assert.equal(b.window.scrollY, 0, "while the keyboard closes");
  b.pass(500);
  scrolls("after typing");
});

test("moving from one field to the next keeps it working", () => {
  const b = browser(IPHONE);
  b.focus("focusin");
  b.focus("focusout");
  b.pass(100);
  b.focus("focusin");
  b.pass(2000);
  b.window.scrollY = 300;
  b.on["window scroll"]();
  assert.equal(b.window.scrollY, 0);
});

test("a page someone zoomed into is left alone", () => {
  const b = browser(IPHONE);
  b.focus("focusin");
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
