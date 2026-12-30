// Receives a photo, removes everything but the picture and stores it privately
// under a random name; with ?avatar, as the sender's profile picture;
// with ?voice, a voice message instead. Also clears out files that belong to nothing any more.
// Deployed without JWT checking because the hourly clean-up has no user; every
// upload is checked here.
import { createClient } from "npm:@supabase/supabase-js@2";
import { clean, MAX_BYTES, PhotoError, readUpTo } from "./core.ts";
import { secondsOf } from "./voice.ts";

const env = (name: string, fallback = "") => Deno.env.get(name) ?? fallback;
const CORS = {
  "Access-Control-Allow-Origin": env("ALLOWED_ORIGIN", "*"),
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const answer = (status: number, body: unknown) => Response.json(body, { status, headers: CORS });

function refused(code: string) {
  if (code === "P0429") return answer(429, { error: "rate_limited" });
  if (code === "P0507") return answer(507, { error: "full" });
  if (code === "42501") return answer(403, { error: "not_allowed" });
  if (code === "22023") return answer(415, { error: "unreadable" });
  throw new Error(code);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
  if (req.method !== "POST") return answer(405, { error: "method" });
  const db = createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"), { auth: { persistSession: false } });
  const query = new URL(req.url).searchParams;
  try {
    if (query.has("sweep")) {
      // Harmless for anyone to call: the database alone decides what is left over.
      for (const bucket of ["photos", "avatars", "voice"]) {
        const { data, error } = await db.rpc(`leftover_${bucket}`);
        if (error) throw new Error(error.code);
        const names = data as string[];
        if (names.length) {
          const { error } = await db.storage.from(bucket).remove(names);
          if (error) throw new Error("remove");
        }
      }
      return new Response(null, { status: 204 });
    }

    const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer /i, "");
    const { data: { user } } = await db.auth.getUser(token);
    if (!user) return answer(401, { error: "unauthorized" });
    const body = await readUpTo(req, MAX_BYTES);
    if (!body) return answer(413, { error: "too_large" });

    if (query.has("voice")) {
      const seconds = secondsOf(body);
      if (!seconds) return answer(415, { error: "unreadable" });
      const { data: id, error } = await db.rpc("claim_voice_upload", { p_user: user.id, p_seconds: seconds });
      if (error) return refused(error.code);
      const { error: failed } = await db.storage.from("voice").upload(`${id}.bin`, body,
        { contentType: "application/octet-stream", cacheControl: "604800" });
      if (failed) throw new Error("upload");
      return answer(200, { id });
    }

    const photo = clean(body);

    const avatar = query.has("avatar");
    const { data: id, error } = await db.rpc(avatar ? "claim_avatar_upload" : "claim_photo_upload",
      { p_user: user.id, p_width: photo.width, p_height: photo.height });
    if (error) return refused(error.code);
    const { error: failed } = await db.storage.from(avatar ? "avatars" : "photos").upload(`${id}.jpg`, photo.bytes,
      { contentType: "image/jpeg", cacheControl: "604800" });
    if (failed) throw new Error("upload");
    if (avatar) {
      const { error: notKept } = await db.rpc("keep_avatar", { p_user: user.id, p_file: id });
      if (notKept) throw new Error(notKept.code);
    }
    return answer(200, { id });
  } catch (e) {
    if (e instanceof PhotoError) return answer(415, { error: "unreadable" });
    // Never log names, users or content.
    console.error("photos failed:", (e as Error).message);
    return answer(500, { error: "unavailable" });
  }
});
