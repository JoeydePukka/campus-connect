import assert from "node:assert/strict";
import { test } from "node:test";
import {
  AzureEngine, type Engine, LibreTranslateEngine, normalizeLang, type Result, type Source, type Store, translate,
} from "../functions/translate/core.ts";

const ID = "11111111-1111-4111-8111-111111111111";
const ask = (target = "fr", content_type = "post") => ({ content_type, content_id: ID, target });

function setup(source: Source | null = { body: "Hello", version: 1, lang: null }) {
  const cache = new Map<string, { body: string; source_lang: string }>();
  const s = { source, quota: true, calls: 0, saveFails: false, text: "Bonjour", detected: "en" };
  const store: Store = {
    source: async () => s.source,
    cached: async (t, id, v, l, e) => cache.get([t, id, v, l, e].join()) ?? null,
    claimQuota: async () => s.quota,
    save: async (t, id, v, r: Result) => {
      if (s.saveFails) throw new Error("db");
      cache.set([t, id, v, r.target, r.engine].join(), { body: r.text, source_lang: r.source });
    },
  };
  const engine = { id: "fake/1", external: false, async translate() {
    s.calls++;
    if (s.text === "BOOM") throw new Error("down");
    return { text: s.text, source: s.detected };
  } };
  return { s, store, engine: engine as Engine & { external: boolean; id: string } };
}
const fails = (p: Promise<unknown>, code: string) => assert.rejects(p, { code });

test("second reader gets the cached result", async () => {
  const { s, store, engine } = setup();
  assert.equal((await translate(ask(), store, engine)).cached, false);
  s.quota = false; // cache hits need no quota
  const again = await translate(ask(), store, engine);
  assert.deepEqual([again.cached, again.text, s.calls], [true, "Bonjour", 1]);
});

test("edited content or a new engine version misses the cache", async () => {
  const { s, store, engine } = setup();
  await translate(ask(), store, engine);
  s.source = { body: "Hello again", version: 2, lang: null };
  await translate(ask(), store, engine);
  (engine as { id: string }).id = "fake/2";
  await translate(ask(), store, engine);
  assert.equal(s.calls, 3);
});

test("content the reader cannot see is not found and never sent", async () => {
  const { s, store, engine } = setup(null);
  await fails(translate(ask(), store, engine), "not_found");
  assert.equal(s.calls, 0);
});

test("invalid requests are rejected", async () => {
  const { store, engine } = setup();
  for (const bad of [null, {}, ask("de"), ask("fr", "users"), { ...ask(), content_id: "1 or 1=1" }]) {
    await fails(translate(bad, store, engine), "bad_request");
  }
});

test("same language costs nothing", async () => {
  const { s, store, engine } = setup({ body: "Bonjour", version: 1, lang: "fr" });
  assert.equal((await translate(ask(), store, engine)).source, "fr");
  assert.equal(s.calls, 0);
});

test("quota, length, engine and empty-result failures", async () => {
  const a = setup(); a.s.quota = false;
  await fails(translate(ask(), a.store, a.engine), "rate_limited");
  const b = setup({ body: "x".repeat(2001), version: 1, lang: null });
  await fails(translate(ask(), b.store, b.engine), "too_long");
  for (const text of ["BOOM", "  "]) {
    const c = setup(); c.s.text = text;
    await fails(translate(ask(), c.store, c.engine), "unavailable");
  }
});

test("a failed cache write still returns the translation", async () => {
  const { s, store, engine } = setup(); s.saveFails = true;
  assert.equal((await translate(ask(), store, engine)).text, "Bonjour");
});

test("private messages never reach an external engine by default", async () => {
  const { s, store, engine } = setup();
  (engine as { external: boolean }).external = true;
  await fails(translate(ask("fr", "message"), store, engine), "unavailable");
  assert.equal(s.calls, 0);
  await translate(ask("fr", "post"), store, engine);
  await translate(ask("fr", "message"), store, engine, true);
  assert.equal(s.calls, 2);
});

test("engines send and read the documented formats", async () => {
  let sent: { url: string; init: RequestInit } | undefined;
  const http = (reply: unknown) => (async (url: string, init: RequestInit) => {
    sent = { url, init };
    return Response.json(reply);
  }) as unknown as typeof fetch;
  const libre = new LibreTranslateEngine("http://mt:5000/", "", "1",
    http({ translatedText: "你好", detectedLanguage: { language: "ar", confidence: 90 } }));
  assert.deepEqual(await libre.translate("مرحبا", null, "zh-Hans"), { text: "你好", source: "ar" });
  assert.equal(sent!.url, "http://mt:5000/translate");
  assert.deepEqual(JSON.parse(sent!.init.body as string),
    { q: "مرحبا", source: "auto", target: "zh-Hans", format: "text" });
  const azure = new AzureEngine("k", "eastasia",
    http([{ detectedLanguage: { language: "en" }, translations: [{ text: "Olá", to: "pt" }] }]));
  assert.deepEqual(await azure.translate("Hi", null, "pt"), { text: "Olá", source: "en" });
  assert.equal(normalizeLang("zh_CN"), "zh-Hans");
  assert.equal(normalizeLang("pt-BR"), "pt");
});
