// The browser script that starts and stops the on-device translator, run with
// a stand-in worker. It lives here because these tests already run in Node.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import vm from "node:vm";

const script = readFileSync(new URL("../../web/translator/translator.js", import.meta.url), "utf8");

function setUp(answer = (text: string) => ({ text: `ok ${text}` }) as object | null) {
  const seen = { live: 0, mostLive: 0, mostModels: 0, busy: 0, mostBusy: 0, started: 0 };
  const timers = new Map<number, { run: () => void; ms: number }>();
  let timerId = 0;
  class FakeWorker {
    // Like the real worker, keeps every model until it is terminated.
    models = new Set<string>();
    ended = false;
    onmessage: (event: object) => void = () => {};
    constructor() {
      seen.started++;
      seen.mostLive = Math.max(seen.mostLive, ++seen.live);
    }
    postMessage({ text, pairs }: { text: string; pairs: string[] }) {
      pairs.forEach((pair) => this.models.add(pair));
      seen.mostModels = Math.max(seen.mostModels, this.models.size);
      seen.mostBusy = Math.max(seen.mostBusy, ++seen.busy);
      setTimeout(() => {
        const data = answer(text);
        if (this.ended || !data) return;
        seen.busy--;
        this.onmessage({ data });
      }, 2);
    }
    terminate() {
      this.ended = true;
      seen.live--;
    }
  }
  const context: Record<string, any> = {
    Worker: FakeWorker,
    URL,
    document: { baseURI: "https://example.org/campus-connect/" },
    setTimeout: (run: () => void, ms: number) => (timers.set(++timerId, { run, ms }), timerId),
    clearTimeout: (id: number) => timers.delete(id),
  };
  vm.runInNewContext(script, context);
  const fire = (ms: number) => [...timers.values()].filter((t) => t.ms === ms).forEach((t) => t.run());
  return { translate: context.campusConnectTranslate, seen, fire };
}

test("many simultaneous translations never hold more than two models", async () => {
  const { translate, seen } = setUp();
  const languages = ["en", "fr", "ar", "zh", "es", "pt"];
  const requests = languages.flatMap((from) =>
    languages.filter((to) => to !== from).map((to) => [`${from}-${to}`, from, to]),
  );
  const results = await Promise.all(requests.map((r) => translate(...r)));
  assert.deepEqual(results, requests.map(([text]) => `ok ${text}`));
  assert.equal(seen.mostModels, 2);
  assert.equal(seen.mostLive, 1);
  assert.equal(seen.mostBusy, 1);
});

test("the worker is reused for the same languages and freed when idle", async () => {
  const { translate, seen, fire } = setUp();
  await translate("a", "en", "fr");
  await translate("b", "fr", "en");
  assert.equal(seen.started, 1);
  fire(120000);
  assert.equal(seen.live, 0);
  assert.equal(await translate("c", "en", "fr"), "ok c");
});

test("a failed or stuck translation does not block the next one", async () => {
  const { translate, fire } = setUp((text) =>
    text === "bad" ? { error: "no network" } : text === "stuck" ? null : { text: "ok" },
  );
  const bad = assert.rejects(translate("bad", "en", "fr"), /no network/);
  const stuck = assert.rejects(translate("stuck", "en", "zh"), /too slow/);
  const good = translate("good", "ar", "en");
  await bad;
  await new Promise((resolve) => setTimeout(resolve, 20));
  fire(600000);
  await stuck;
  assert.equal(await good, "ok");
});
