// voice-intent Edge Function: understands a farmer's spoken/typed question
// (intent + slots as JSON). The app answers with its own data; the model never
// writes numbers or advice.
//
// Secrets (`supabase secrets set`): GEMINI_API_KEY, optional GEMINI_MODEL
// (default gemini-3.5-flash-lite), optional GEMINI_FALLBACK_MODEL (default gemini-3.8-flash,
// tried when the main model is overloaded: 429 / 5xx). SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY are provided.
// Only the transcript text goes to Gemini; only intent + latency are logged.
import { createClient } from "npm:@supabase/supabase-js@2";
import { DEFAULT_FALLBACK_MODEL, type Deps, geminiViaFetch, handle, validModelName } from "./logic.ts";

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false, autoRefreshToken: false } },
);

const MODEL = validModelName(Deno.env.get("GEMINI_MODEL"));
const FALLBACK = validModelName(Deno.env.get("GEMINI_FALLBACK_MODEL"), DEFAULT_FALLBACK_MODEL);

const deps: Deps = {
  now: () => new Date(),
  async countCalls(userId, since) {
    const r = await admin.from("voice_intent_calls").select("id", { count: "exact", head: true })
      .eq("user_id", userId).gte("called_at", since.toISOString());
    if (r.error) throw new Error(r.error.message);
    return r.count ?? 0;
  },
  async logCall(userId, intent, latencyMs, status) {
    const r = await admin.from("voice_intent_calls")
      .insert({ user_id: userId, intent, latency_ms: latencyMs, status });
    if (r.error) throw new Error(r.error.message);
  },
  gemini: geminiViaFetch(fetch, Deno.env.get("GEMINI_API_KEY"), [MODEL, FALLBACK]),
  log: (level, msg, fields) => {
    const line = JSON.stringify({ fn: "voice-intent", msg, ...fields });
    if (level === "error") console.error(line);
    else console.log(line);
  },
};

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "POST only" });
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  let userId: string | null = null;
  if (token) {
    const { data } = await admin.auth.getUser(token);
    userId = data.user?.id ?? null;
  }
  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return json(400, { error: "body must be JSON" });
  }
  try {
    const r = await handle(userId, body, deps);
    return json(r.status, r.body);
  } catch (e) {
    console.error(JSON.stringify({ fn: "voice-intent", msg: "failed", error: e instanceof Error ? e.message : String(e) }));
    return json(500, { intent: "unknown", source: "error" });
  }
});
