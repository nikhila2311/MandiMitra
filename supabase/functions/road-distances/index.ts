// road-distances Edge Function: road km + minutes from a farmer's location to
// mandis. Cache first (public.road_distances), then one OpenRouteService Matrix
// call for the misses; straight line x 1.3 ("estimate") if ORS is unavailable.
//
// Secrets (Supabase dashboard / `supabase secrets set`): ORS_API_KEY, optional ORS_BASE_URL.
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by Supabase.
// The ORS key never leaves the server.
import { createClient } from "npm:@supabase/supabase-js@2";
import { type CacheRow, type Deps, handle, orsMatrixUrl, orsMatrixViaFetch } from "./logic.ts";

// Default https://api.heigit.org/openrouteservice; optional secret ORS_BASE_URL overrides it.
const ORS_URL = orsMatrixUrl(Deno.env.get("ORS_BASE_URL"));

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false, autoRefreshToken: false } },
);

function check<T>(r: { data: T; error: { message: string } | null }): T {
  if (r.error) throw new Error(r.error.message);
  return r.data;
}

const deps: Deps = {
  now: () => new Date(),
  async countRecentOrsCalls(userId, since) {
    const r = await admin.from("road_distance_calls").select("id", { count: "exact", head: true })
      .eq("user_id", userId).gt("misses", 0).gte("called_at", since.toISOString());
    if (r.error) throw new Error(r.error.message);
    return r.count ?? 0;
  },
  async logCall(userId, misses) {
    check(await admin.from("road_distance_calls").insert({ user_id: userId, misses }));
  },
  async loadMandis(ids) {
    return check(
      await admin.from("mandis").select("id, lat, lng").in("id", ids)
        .not("lat", "is", null).not("lng", "is", null),
    ) as { id: number; lat: number; lng: number }[];
  },
  async loadCache(cell, ids) {
    return check(
      await admin.from("road_distances")
        .select("mandi_id, distance_km, duration_min, provider, fetched_at")
        .eq("origin_cell", cell).in("mandi_id", ids),
    ) as CacheRow[];
  },
  async saveCache(rows, cell) {
    const now = new Date().toISOString();
    check(
      await admin.from("road_distances").upsert(
        rows.map((r) => ({ ...r, origin_cell: cell, fetched_at: now })),
        { onConflict: "origin_cell,mandi_id" },
      ),
    );
  },
  orsMatrix: orsMatrixViaFetch(fetch, ORS_URL, Deno.env.get("ORS_API_KEY")),
  orsPath: new URL(ORS_URL).host + new URL(ORS_URL).pathname,
  // one JSON line per event: Dashboard > Edge Functions > road-distances > Logs
  log: (level, msg, fields) => {
    const line = JSON.stringify({ fn: "road-distances", msg, ...fields });
    if (level === "error") console.error(line);
    else console.log(line);
  },
};

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "POST only" });
  // Only signed-in users: verify the caller's JWT (the anon key alone is refused).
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
    console.error("road-distances failed:", e instanceof Error ? e.message : e);
    return json(500, { error: "internal error" });
  }
});
