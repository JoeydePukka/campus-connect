import { createClient } from "npm:@supabase/supabase-js@2";
import { AzureEngine, type Engine, LibreTranslateEngine, type Store, translate, TranslateError } from "./core.ts";

const env = (name: string, fallback = "") => Deno.env.get(name) ?? fallback;
const CORS = {
  "Access-Control-Allow-Origin": env("ALLOWED_ORIGIN", "*"),
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function engine(): Engine {
  switch (env("TRANSLATION_ENGINE", "libretranslate")) {
    case "azure":
      return new AzureEngine(env("AZURE_TRANSLATOR_KEY"), env("AZURE_TRANSLATOR_REGION"));
    default:
      return new LibreTranslateEngine(env("LIBRETRANSLATE_URL"), env("LIBRETRANSLATE_API_KEY"),
        env("LIBRETRANSLATE_MODEL_VERSION", "1"));
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
  try {
    const authorization = req.headers.get("Authorization") ?? "";
    const url = env("SUPABASE_URL");
    const options = { auth: { persistSession: false } };
    const asUser = createClient(url, env("SUPABASE_ANON_KEY"),
      { ...options, global: { headers: { Authorization: authorization } } });
    const asServer = createClient(url, env("SUPABASE_SERVICE_ROLE_KEY"), options);

    const { data: { user } } = await asUser.auth.getUser(authorization.replace(/^Bearer /i, ""));
    if (!user) throw new TranslateError("unauthorized");

    const store: Store = {
      async source(type, id) {
        const { data, error } = await asUser.rpc("translation_source", { p_type: type, p_id: id });
        if (error) throw error;
        return data?.[0] ?? null;
      },
      async cached(type, id, version, target, engineId) {
        const { data } = await asServer.from("content_translations").select("body, source_lang")
          .match({ content_type: type, content_id: id, content_version: version, target_lang: target, engine: engineId })
          .maybeSingle();
        return data;
      },
      async claimQuota(characters) {
        const { data, error } = await asServer.rpc("claim_translation_quota", {
          p_user: user.id, p_characters: characters,
          p_daily_requests: Number(env("TRANSLATION_DAILY_REQUESTS", "100")),
          p_monthly_characters: Number(env("TRANSLATION_MONTHLY_CHARACTERS", "1500000")),
        });
        if (error) throw error;
        return data === true;
      },
      async save(type, id, version, r) {
        const { error } = await asServer.rpc("store_translation", {
          p_type: type, p_id: id, p_version: version, p_target: r.target,
          p_engine: r.engine, p_source: r.source, p_body: r.text,
        });
        if (error) throw error;
      },
    };
    const body = await req.json().catch(() => null);
    return Response.json(
      await translate(body, store, engine(), env("ALLOW_EXTERNAL_PRIVATE_MESSAGES") === "true"),
      { headers: CORS });
  } catch (e) {
    const known = e instanceof TranslateError ? e : null;
    // Never log content or user ids.
    if (!known) console.error("translate failed:", (e as Error)?.message ?? "unknown");
    return Response.json({ error: known?.code ?? "unavailable" }, { status: known?.status ?? 500, headers: CORS });
  }
});
