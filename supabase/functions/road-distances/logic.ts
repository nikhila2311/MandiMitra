// Pure request logic for the road-distances Edge Function. All I/O is injected
// (Deps), so logic_test.ts can run it with fakes and a mocked ORS response.

export const MAX_MANDIS = 25;
export const ORS_CALLS_PER_HOUR = 30; // per user; cache hits don't count
export const CACHE_DAYS = 180;
export const ESTIMATE_FACTOR = 1.3; // straight line -> road
export const ESTIMATE_KMPH = 40;
// Generous box around Andhra Pradesh + Telangana (same as the data pipeline).
export const BBOX = { latMin: 12.6, latMax: 19.95, lngMin: 76.7, lngMax: 84.8 };

// OpenRouteService is served from HeiGIT's host (api.openrouteservice.org is
// being retired). Override with the ORS_BASE_URL secret if it moves again.
export const DEFAULT_ORS_BASE_URL = "https://api.heigit.org/openrouteservice";

/** Matrix endpoint for driving-car from a base URL (trailing slashes ignored). */
export function orsMatrixUrl(base?: string | null): string {
  const b = (base ?? "").trim() || DEFAULT_ORS_BASE_URL;
  const u = new URL(b); // throws on a malformed override
  if (u.protocol !== "https:") throw new Error("ORS_BASE_URL must use https");
  return `${b.replace(/\/+$/, "")}/v2/matrix/driving-car`;
}

/** ORS Matrix request body: one source (origin), every mandi a destination. */
export function orsMatrixBody(origin: [number, number], dests: [number, number][]) {
  return {
    locations: [origin, ...dests],
    sources: [0],
    destinations: dests.map((_, i) => i + 1),
    metrics: ["distance", "duration"],
    units: "km",
  };
}

/** Parses an ORS Matrix answer: km per destination, seconds -> minutes. */
export function parseOrsMatrix(j: unknown, n: number): { distancesKm: (number | null)[]; durationsMin: (number | null)[] } {
  const o = j as { distances?: unknown[][]; durations?: unknown[][] } | null;
  const d = o?.distances?.[0], t = o?.durations?.[0];
  if (!Array.isArray(d) || !Array.isArray(t) || d.length !== n || t.length !== n) {
    throw new Error("ORS response without a matrix of the right size");
  }
  const num = (x: unknown) => (typeof x === "number" && Number.isFinite(x) ? x : null);
  return { distancesKm: d.map(num), durationsMin: t.map((s) => { const v = num(s); return v == null ? null : v / 60; }) };
}

/** Why an ORS call failed. [code] goes back to the app as `ors_status`; the body
 *  snippet only goes to the function log (never contains the key). */
export class OrsError extends Error {
  constructor(
    readonly code: string, // no_key | http_<status> | timeout | network_error | bad_response
    readonly httpStatus?: number,
    readonly bodySnippet?: string,
  ) {
    super(`ORS ${code}${httpStatus ? ` (HTTP ${httpStatus})` : ""}`);
  }
}

/** Never let the key reach a log line or a response. */
export function redact(text: string, secret: string | null | undefined): string {
  return secret ? text.split(secret).join("[key]") : text;
}

type OrsResult = { distancesKm: (number | null)[]; durationsMin: (number | null)[] };

/** The real ORS Matrix call (fetch injected for tests). Throws [OrsError]. */
export function orsMatrixViaFetch(fetchImpl: typeof fetch, url: string, key: string | null | undefined, timeoutMs = 10_000) {
  return async (origin: [number, number], dests: [number, number][]): Promise<OrsResult> => {
    if (!key) throw new OrsError("no_key");
    let res: Response;
    try {
      res = await fetchImpl(url, {
        method: "POST",
        headers: { Authorization: key, "Content-Type": "application/json", Accept: "application/json" },
        body: JSON.stringify(orsMatrixBody(origin, dests)),
        signal: AbortSignal.timeout(timeoutMs),
      });
    } catch (e) {
      const name = e instanceof Error ? e.name : "";
      throw new OrsError(name === "TimeoutError" ? "timeout" : "network_error", undefined,
        redact(String(e), key).slice(0, 300));
    }
    const text = await res.text().catch(() => "");
    const snippet = redact(text, key).slice(0, 300);
    if (!res.ok) throw new OrsError(`http_${res.status}`, res.status, snippet);
    try {
      return parseOrsMatrix(JSON.parse(text), dests.length);
    } catch {
      throw new OrsError("bad_response", res.status, snippet);
    }
  };
}

export type LogFn = (level: "info" | "error", msg: string, fields: Record<string, unknown>) => void;

export type Provider = "ors" | "manual" | "estimate";

export interface ResultRow {
  mandi_id: number;
  distance_km: number | null;
  duration_min: number | null;
  provider: Provider | null; // null = unknown mandi
  cached: boolean;
}

export interface CacheRow {
  mandi_id: number;
  distance_km: number;
  duration_min: number;
  provider: "ors" | "manual";
  fetched_at: string;
}

export interface MandiPoint {
  id: number;
  lat: number;
  lng: number;
}

export interface Deps {
  now(): Date;
  countRecentOrsCalls(userId: string, since: Date): Promise<number>;
  logCall(userId: string, misses: number): Promise<void>;
  loadMandis(ids: number[]): Promise<MandiPoint[]>;
  loadCache(cell: string, ids: number[]): Promise<CacheRow[]>;
  saveCache(rows: Omit<CacheRow, "fetched_at">[] , cell: string): Promise<void>;
  /** One ORS Matrix call (driving-car). Points are [lng, lat]. Throws on any failure
   *  (an [OrsError] says why). Returns km and minutes per destination (null = no route). */
  orsMatrix(origin: [number, number], dests: [number, number][]): Promise<{
    distancesKm: (number | null)[];
    durationsMin: (number | null)[];
  }>;
  /** Path of the ORS endpoint for log lines (no key, no host secrets). */
  orsPath?: string;
  log?: LogFn;
}

export interface Input {
  lat: number;
  lng: number;
  mandiIds: number[];
}

export class BadInput extends Error {}

/** Validates the JSON body: {lat, lng, mandi_ids: [1..25 positive integers]}. */
export function parseInput(body: unknown): Input {
  if (typeof body !== "object" || body === null || Array.isArray(body)) {
    throw new BadInput("body must be a JSON object");
  }
  const b = body as Record<string, unknown>;
  const lat = b.lat, lng = b.lng, ids = b.mandi_ids;
  if (typeof lat !== "number" || typeof lng !== "number" || !Number.isFinite(lat) || !Number.isFinite(lng)) {
    throw new BadInput("lat and lng must be numbers");
  }
  if (lat < BBOX.latMin || lat > BBOX.latMax || lng < BBOX.lngMin || lng > BBOX.lngMax) {
    throw new BadInput("origin must be in Andhra Pradesh or Telangana");
  }
  if (!Array.isArray(ids) || ids.length === 0 || ids.length > MAX_MANDIS) {
    throw new BadInput(`mandi_ids must be a list of 1 to ${MAX_MANDIS} ids`);
  }
  if (!ids.every((i) => Number.isSafeInteger(i) && (i as number) > 0)) {
    throw new BadInput("mandi_ids must be positive integers");
  }
  return { lat, lng, mandiIds: [...new Set(ids as number[])] };
}

/** ~1 km grid cell; must match public.origin_cell() in 006_compare.sql. */
export function originCell(lat: number, lng: number): string {
  return `${Math.floor(lat * 100)}:${Math.floor(lng * 100)}`;
}

/** Centre of the cell: every user in the cell gets the same cached answer. */
export function cellCentre(lat: number, lng: number): [number, number] {
  return [(Math.floor(lat * 100) + 0.5) / 100, (Math.floor(lng * 100) + 0.5) / 100];
}

export function haversineKm(lat1: number, lng1: number, lat2: number, lng2: number): number {
  const r = (d: number) => (d * Math.PI) / 180;
  const h = Math.sin(r(lat2 - lat1) / 2) ** 2 +
    Math.cos(r(lat1)) * Math.cos(r(lat2)) * Math.sin(r(lng2 - lng1) / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.min(1, Math.sqrt(h)));
}

const round1 = (x: number) => Math.round(x * 10) / 10;

export function estimate(lat: number, lng: number, m: MandiPoint): ResultRow {
  const km = round1(haversineKm(lat, lng, m.lat, m.lng) * ESTIMATE_FACTOR);
  return {
    mandi_id: m.id,
    distance_km: km,
    duration_min: Math.round((km / ESTIMATE_KMPH) * 60),
    provider: "estimate",
    cached: false,
  };
}

export interface HandlerResponse {
  status: number;
  body: Record<string, unknown>;
}

export async function handle(userId: string | null, body: unknown, deps: Deps): Promise<HandlerResponse> {
  if (!userId) return { status: 401, body: { error: "sign in required" } };
  let input: Input;
  try {
    input = parseInput(body);
  } catch (e) {
    if (e instanceof BadInput) return { status: 400, body: { error: e.message } };
    throw e;
  }
  const { lat, lng, mandiIds } = input;
  const cell = originCell(lat, lng);
  const now = deps.now();

  const mandis = await deps.loadMandis(mandiIds);
  const byId = new Map(mandis.map((m) => [m.id, m]));
  const fresh = new Date(now.getTime() - CACHE_DAYS * 864e5);
  const cache = new Map(
    (await deps.loadCache(cell, mandiIds))
      .filter((c) => new Date(c.fetched_at) >= fresh)
      .map((c) => [c.mandi_id, c]),
  );

  const out = new Map<number, ResultRow>();
  const misses: MandiPoint[] = [];
  for (const id of mandiIds) {
    const c = cache.get(id);
    const m = byId.get(id);
    if (c) {
      out.set(id, {
        mandi_id: id,
        distance_km: Number(c.distance_km),
        duration_min: Number(c.duration_min),
        provider: c.provider,
        cached: true,
      });
    } else if (!m) {
      out.set(id, { mandi_id: id, distance_km: null, duration_min: null, provider: null, cached: false });
    } else {
      misses.push(m);
    }
  }

  let rateLimited = false;
  // not_needed (all cached) | ok | rate_limited | no_key | http_<status> | timeout | network_error | bad_response | error
  let orsStatus = "not_needed";
  let cacheSaved: boolean | null = null;
  const log: LogFn = deps.log ?? (() => {});
  if (misses.length > 0) {
    const used = await deps.countRecentOrsCalls(userId, new Date(now.getTime() - 3600e3));
    if (used >= ORS_CALLS_PER_HOUR) {
      rateLimited = true;
      orsStatus = "rate_limited";
      log("info", "ors skipped: rate limited", { used, misses: misses.length });
    } else {
      await deps.logCall(userId, misses.length);
      const [cLat, cLng] = cellCentre(lat, lng);
      const t0 = Date.now();
      let r: OrsResult | null = null;
      try {
        r = await deps.orsMatrix([cLng, cLat], misses.map((m) => [m.lng, m.lat]));
        if (r.distancesKm.length !== misses.length || r.durationsMin.length !== misses.length) {
          throw new OrsError("bad_response");
        }
        orsStatus = "ok";
      } catch (e) {
        r = null;
        orsStatus = e instanceof OrsError ? e.code : "error";
        log("error", "ors call failed", {
          path: deps.orsPath,
          status: orsStatus,
          http_status: e instanceof OrsError ? e.httpStatus : undefined,
          body: e instanceof OrsError ? e.bodySnippet : String(e).slice(0, 300),
          destinations: misses.length,
          ms: Date.now() - t0,
        });
      }
      if (r) {
        const save: Omit<CacheRow, "fetched_at">[] = [];
        let noRoute = 0;
        misses.forEach((m, i) => {
          const km = r!.distancesKm[i], min = r!.durationsMin[i];
          if (km == null || min == null || !Number.isFinite(km) || !Number.isFinite(min)) {
            noRoute++;
            return;
          }
          const row = { mandi_id: m.id, distance_km: round1(km), duration_min: Math.round(min), provider: "ors" as const };
          save.push(row);
          out.set(m.id, { ...row, cached: false });
        });
        log("info", "ors call ok", {
          path: deps.orsPath, destinations: misses.length, routed: save.length, no_route: noRoute, ms: Date.now() - t0,
        });
        // a cache write problem must not throw away good distances
        if (save.length) {
          try {
            await deps.saveCache(save, cell);
            cacheSaved = true;
          } catch (e) {
            cacheSaved = false;
            log("error", "road_distances cache write failed", { error: String(e instanceof Error ? e.message : e).slice(0, 300) });
          }
        }
      }
    }
  }
  // anything still missing (rate limited, ORS down, no route) -> straight line x 1.3
  for (const m of misses) if (!out.has(m.id)) out.set(m.id, estimate(lat, lng, m));

  return {
    status: 200,
    body: {
      origin_cell: cell,
      results: mandiIds.map((id) => out.get(id)!),
      rate_limited: rateLimited,
      ors_status: orsStatus,
      cache_saved: cacheSaved,
      ...(orsStatus !== "ok" && orsStatus !== "not_needed" ? { fallback_reason: "routing service unavailable" } : {}),
    },
  };
}
