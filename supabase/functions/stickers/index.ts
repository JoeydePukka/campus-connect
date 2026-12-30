// Stores the pictures students add as stickers, and opens them: their own, or
// the one in a comment they can read. A comment never says which picture it
// shows, because the same id in two places would link an alias to a name.
// Deployed without JWT checking because the hourly clean-up has no user;
// everything else is checked here.
import { createClient } from "npm:@supabase/supabase-js@2";
import { PhotoError, readUpTo } from "../photos/core.ts";
import { clean, MAX_BYTES, wanted } from "./core.ts";

const env = (name: string, fallback = "") => Deno.env.get(name) ?? fallback;
const CORS = {
  "Access-Control-Allow-Origin": env("ALLOWED_ORIGIN", "*"),
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const answer = (status: number, body: unknown) => Response.json(body, { status, headers: CORS });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
  if (req.method !== "GET" && req.method !== "POST") return answer(405, { error: "method" });
  const options = { auth: { persistSession: false } };
  const db = createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"), options);
  const files = db.storage.from("stickers");
  const query = new URL(req.url).searchParams;
  try {
    if (req.method === "POST" && query.has("sweep")) {
      // Harmless for anyone to call: the database alone decides what is left over.
      const { data, error } = await db.rpc("leftover_stickers");
      if (error) throw new Error(error.code);
      const names = data as string[];
      if (names.length) {
        const { error } = await files.remove(names);
        if (error) throw new Error("remove");
      }
      return new Response(null, { status: 204 });
    }

    const authorization = req.headers.get("Authorization") ?? "";
    const { data: { user } } = await db.auth.getUser(authorization.replace(/^Bearer /i, ""));
    if (!user) return answer(401, { error: "unauthorized" });

    if (req.method === "GET") {
      const item = wanted(query);
      if (!item) return answer(400, { error: "bad_request" });
      let file;
      if (item.type === "own") {
        file = await db.rpc("own_sticker_file", { p_user: user.id, p_id: item.id });
      } else {
        // Asked as the reader, so campus, blocks and deletion count as for the text.
        const reader = createClient(env("SUPABASE_URL"), env("SUPABASE_ANON_KEY"),
          { ...options, global: { headers: { Authorization: authorization } } });
        const table = item.type === "comment" ? "post_comments" : "anonymous_comments";
        const { data, error } = await reader.from(table).select("id").eq("id", item.id).maybeSingle();
        if (error) throw new Error(error.code);
        if (!data) return answer(404, { error: "gone" });
        file = await db.rpc("sent_sticker_file", { p_type: item.type, p_id: item.id });
      }
      if (file.error) throw new Error(file.error.code);
      if (!file.data) return answer(404, { error: "gone" });
      const { data: picture, error } = await files.download(file.data as string);
      if (error) throw new Error("download");
      return new Response(await picture.arrayBuffer(), {
        headers: {
          ...CORS,
          "Content-Type": "application/octet-stream",
          "Cache-Control": "private, no-store",
          "X-Content-Type-Options": "nosniff",
        },
      });
    }

    const body = await readUpTo(req, MAX_BYTES);
    if (!body) return answer(413, { error: "too_large" });
    const sticker = clean(body);
    const { data: id, error } = await db.rpc("claim_sticker_upload",
      { p_user: user.id, p_width: sticker.width, p_height: sticker.height });
    if (error) {
      if (error.code === "P0429") return answer(429, { error: "rate_limited" });
      if (error.code === "P0414") return answer(409, { error: "collection_full" });
      if (error.code === "P0507") return answer(507, { error: "full" });
      if (error.code === "42501") return answer(403, { error: "not_allowed" });
      throw new Error(error.code);
    }
    const { error: failed } = await files.upload(id, sticker.bytes, { contentType: sticker.type });
    if (failed) throw new Error("upload");
    const { error: notKept } = await db.rpc("keep_sticker", { p_user: user.id, p_file: id });
    if (notKept) throw new Error(notKept.code);
    return answer(200, { id, width: sticker.width, height: sticker.height });
  } catch (e) {
    if (e instanceof PhotoError) return answer(415, { error: "unreadable" });
    // Never log names, users or content.
    console.error("stickers failed:", (e as Error).message);
    return answer(500, { error: "unavailable" });
  }
});
