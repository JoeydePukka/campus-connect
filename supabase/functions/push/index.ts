// Called by the database with the id of a job. Deployed without JWT checking:
// a job id is random, works once, and is the only thing that has any effect.
import { createClient } from "npm:@supabase/supabase-js@2";
import { type Job, newKeys, send } from "./core.ts";

const CONTACT = "https://joeydepukka.github.io/campus-connect/";
const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;

Deno.serve(async (req) => {
  const id = (await req.json().catch(() => null))?.job;
  if (typeof id !== "string" || !UUID.test(id)) return new Response(null, { status: 400 });
  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false } });
  try {
    const { data, error } = await db.rpc("claim_push_job", { p_job: id });
    if (error) throw new Error(error.code);
    const job = data as Job | null;
    if (job?.setup) {
      const keys = await newKeys();
      const { error } = await db.rpc("store_push_keys", { p_public: keys.publicKey, p_private: keys.privateKey });
      if (error) throw new Error(error.code);
    } else if (job) {
      const result = await send(job, CONTACT, async (sub) => {
        await db.rpc("drop_push_subscription", { p_id: sub });
      });
      // Counts only. Never log addresses, users or content.
      console.log(JSON.stringify(result));
    }
    // The same answer whether or not the job existed.
    return new Response(null, { status: 204 });
  } catch (e) {
    console.error("push failed:", (e as Error).message);
    return new Response(null, { status: 500 });
  }
});
