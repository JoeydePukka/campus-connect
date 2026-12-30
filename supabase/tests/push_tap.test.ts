// web/push/sw.js and web/push/push.js: what a tap on a notification does.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import { runInNewContext } from "node:vm";

const read = (file: string) => readFileSync(new URL(`../../web/push/${file}`, import.meta.url), "utf8");
const APP = "https://example.invalid/campus-connect/";
const A = "00000000-0000-4000-8000-00000000000a", B = "00000000-0000-4000-8000-00000000000b";

/** Shows what [data] says, taps it, and tells what happened. */
async function tap(data: unknown, pages: string[]) {
  const on: Record<string, (event: object) => void> = {};
  const did: unknown[] = [];
  let shown: { title: string; options: { data?: unknown } } | undefined;
  runInNewContext(read("sw.js"), { URL, self: {
    addEventListener: (type: string, f: (event: object) => void) => { on[type] = f; },
    registration: { scope: `${APP}push/`, showNotification: (title: string, options: object) => { shown = { title, options }; } },
    clients: {
      matchAll: async () => pages.map((url) => ({ url,
        postMessage: (m: { opened: string }) => did.push(["message", m.opened]), focus: () => did.push("focus") })),
      openWindow: async (url: string) => { did.push(["window", url]); },
    },
  } });
  on.push({ data: { json: () => { if (data === null) throw new Error("not JSON"); return data; } }, waitUntil() {} });
  let done: Promise<void> | undefined;
  on.notificationclick({ notification: { data: shown!.options.data, close: () => did.push("close") },
    waitUntil: (p: Promise<void>) => { done = p; } });
  await done;
  return { shown: shown!, did };
}

test("a tap passes on only the notification's id", async () => {
  const data = { body: "New message", tag: "message", lang: "en", id: A };
  assert.deepEqual((await tap(data, [])).did, ["close", ["window", `${APP}#/home/notifications?open=${A}`]]);
  assert.deepEqual((await tap(data, ["https://example.invalid/other/", `${APP}#/messages`])).did, ["close", ["message", A], "focus"]);
  assert.ok(!JSON.stringify([(await tap(data, [])).shown.title, data.body]).includes(A), "never visible");
});

test("without a proper id the list opens", async () => {
  const bad = [null, {}, { id: null }, { id: 7 }, { id: "mention" }, { id: `${A}&x=1` }, { id: "../../evil" }, { id: "https://example.com/aaaaaaaaaaaaaaaa" }];
  for (const data of bad) {
    assert.deepEqual((await tap(data, [])).did, ["close", ["window", `${APP}#/home/notifications`]], JSON.stringify(data));
    assert.deepEqual((await tap(data, [`${APP}#/home`])).did, ["close", ["message", ""], "focus"], JSON.stringify(data));
  }
});

test("the open app follows each tap once, and nothing else", () => {
  let receive = (_: object) => {}, now = 1_000_000;
  const location = { hash: "" };
  runInNewContext(read("push.js"), { URL, location, window: {}, document: { baseURI: APP }, Date: { now: () => now },
    navigator: { serviceWorker: {
      addEventListener: (_: string, f: typeof receive) => { receive = f; }, startMessages() {}, getRegistration: async () => undefined } } });
  const after = (data: unknown) => { location.hash = "#/messages"; receive({ data }); return location.hash; };
  assert.equal(after({ opened: A }), `/home/notifications?open=${A}`);
  assert.equal(after({ opened: A }), "#/messages", "the same tap twice");
  assert.equal(after({ opened: B }), `/home/notifications?open=${B}`);
  now += 5000;
  assert.equal(after({ opened: B }), `/home/notifications?open=${B}`, "a later tap on the same entry");
  assert.equal(after({ opened: "" }), "/home/notifications");
  for (const bad of [null, "open-mention", {}, { opened: 7 }, { opened: "//example.com" }, { opened: `${A}/../x` }]) {
    assert.equal(after(bad), "#/messages", JSON.stringify(bad));
  }
});
