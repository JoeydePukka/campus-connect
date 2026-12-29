// Pure logic with no Deno or Supabase imports, so it can be tested anywhere.

export const LANGUAGES = ["en", "fr", "ar", "zh-Hans", "es", "pt"] as const;
export type Lang = (typeof LANGUAGES)[number];
export const CONTENT_TYPES = [
  "post", "comment", "anonymous_thread", "anonymous_comment", "message", "biography",
] as const;
export type ContentType = (typeof CONTENT_TYPES)[number];

export interface Source { body: string; version: number; lang: string | null }
export interface Result { text: string; source: string; target: Lang; engine: string; cached: boolean }

/** Implement this to add an engine. Nothing else needs to change. */
export interface Engine {
  /** Name and model version. Part of the cache key, so bump it on upgrades. */
  readonly id: string;
  /** True when text leaves servers we control. */
  readonly external: boolean;
  translate(text: string, source: Lang | null, target: Lang): Promise<{ text: string; source: string }>;
}

export interface Store {
  /** Reads the original with the *caller's* permissions. Null if not visible. */
  source(type: ContentType, id: string): Promise<Source | null>;
  cached(type: ContentType, id: string, version: number, target: Lang, engine: string):
    Promise<{ body: string; source_lang: string } | null>;
  claimQuota(characters: number): Promise<boolean>;
  save(type: ContentType, id: string, version: number, r: Result): Promise<void>;
}

export type ErrorCode =
  | "bad_request" | "unauthorized" | "not_found" | "rate_limited" | "too_long" | "unavailable";
const STATUS: Record<ErrorCode, number> = {
  bad_request: 400, unauthorized: 401, not_found: 404,
  rate_limited: 429, too_long: 413, unavailable: 503,
};
export class TranslateError extends Error {
  readonly code: ErrorCode;
  constructor(code: ErrorCode) { super(code); this.code = code; }
  get status() { return STATUS[this.code]; }
}

const MAX_CHARACTERS = 2000;
const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

export function normalizeLang(code: string): string {
  const base = code.toLowerCase().split(/[-_]/)[0];
  return base === "zh" ? "zh-Hans" : base;
}
const isSupported = (code: string | null): code is Lang =>
  (LANGUAGES as readonly string[]).includes(code ?? "");

export async function translate(
  input: unknown, store: Store, engine: Engine, allowExternalPrivate = false,
): Promise<Result> {
  const { content_type: type, content_id: id, target } =
    (input ?? {}) as Record<string, unknown>;
  if (typeof id !== "string" || !UUID.test(id) || typeof target !== "string" ||
      !isSupported(target) || !(CONTENT_TYPES as readonly unknown[]).includes(type)) {
    throw new TranslateError("bad_request");
  }
  const kind = type as ContentType;

  const original = await store.source(kind, id);
  // Missing and forbidden look the same, so ids cannot be probed.
  if (!original) throw new TranslateError("not_found");
  if ([...original.body].length > MAX_CHARACTERS) throw new TranslateError("too_long");
  if (original.lang === target) {
    return { text: original.body, source: target, target, engine: "none", cached: true };
  }

  const hit = await store.cached(kind, id, original.version, target, engine.id);
  if (hit) return { text: hit.body, source: hit.source_lang, target, engine: engine.id, cached: true };

  if (kind === "message" && engine.external && !allowExternalPrivate) {
    throw new TranslateError("unavailable");
  }
  if (!(await store.claimQuota([...original.body].length))) throw new TranslateError("rate_limited");

  let out: { text: string; source: string };
  try {
    out = await engine.translate(original.body, isSupported(original.lang) ? original.lang : null, target);
  } catch {
    throw new TranslateError("unavailable");
  }
  if (!out.text.trim()) throw new TranslateError("unavailable");
  const source = normalizeLang(out.source);
  const result: Result = {
    text: source === target ? original.body : out.text, source, target, engine: engine.id, cached: false,
  };
  // A failed save must not cost the reader their translation.
  await store.save(kind, id, original.version, result).catch(() => {});
  return result;
}

type Fetch = typeof fetch;
const TIMEOUT_MS = 20_000;

/** Self-hosted LibreTranslate. Free, and text stays on our own server. */
export class LibreTranslateEngine implements Engine {
  readonly external = false;
  readonly id: string;
  private url: string; private key: string; private http: Fetch;
  constructor(url: string, key = "", version = "1", http: Fetch = fetch) {
    this.url = url.replace(/\/$/, ""); this.key = key; this.http = http;
    this.id = `libretranslate/${version}`;
  }
  async translate(text: string, source: Lang | null, target: Lang) {
    const res = await this.http(`${this.url}/translate`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ q: text, source: source ?? "auto", target, format: "text",
        ...(this.key ? { api_key: this.key } : {}) }),
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    if (!res.ok) throw new Error(`libretranslate ${res.status}`);
    const data = await res.json();
    return { text: String(data.translatedText ?? ""), source: source ?? String(data.detectedLanguage?.language ?? "und") };
  }
}

/** Azure Translator. The F0 tier is free up to 2M characters a month. */
export class AzureEngine implements Engine {
  readonly external = true;
  readonly id = "azure/3.0";
  private key: string; private region: string; private http: Fetch;
  constructor(key: string, region: string, http: Fetch = fetch) {
    this.key = key; this.region = region; this.http = http;
  }
  async translate(text: string, source: Lang | null, target: Lang) {
    const query = new URLSearchParams({ "api-version": "3.0", to: target, ...(source ? { from: source } : {}) });
    const res = await this.http(`https://api.cognitive.microsofttranslator.com/translate?${query}`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "Ocp-Apim-Subscription-Key": this.key,
        "Ocp-Apim-Subscription-Region": this.region },
      body: JSON.stringify([{ Text: text }]),
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    if (!res.ok) throw new Error(`azure ${res.status}`);
    const [item] = await res.json();
    return { text: String(item?.translations?.[0]?.text ?? ""), source: source ?? String(item?.detectedLanguage?.language ?? "und") };
  }
}
