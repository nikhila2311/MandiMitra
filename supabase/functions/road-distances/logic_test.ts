// deno test supabase/functions/road-distances   (no network: ORS and DB are fakes)
import { assert, assertEquals, assertThrows } from "jsr:@std/assert@1";
import {
  CACHE_DAYS,
  type CacheRow,
  type Deps,
  handle,
  haversineKm,
  type MandiPoint,
  ORS_CALLS_PER_HOUR,
  originCell,
  orsMatrixBody,
  orsMatrixUrl,
  parseInput,
  parseOrsMatrix,
  orsMatrixViaFetch,
  OrsError,
  type LogFn,
} from "./logic.ts";

const NOW = new Date("2026-12-06T10:00:00Z");
const ORIGIN = { lat: 16.305, lng: 80.449 }; // near Guntur
const MANDIS: MandiPoint[] = [
  { id: 1, lat: 16.30, lng: 80.44 }, // Guntur
  { id: 2, lat: 16.51, lng: 80.62 }, // Vijayawada
  { id: 3, lat: 14.44, lng: 79.99 }, // Nellore
];

class Fake implements Deps {
  cache: (CacheRow & { cell: string })[] = [];
  calls: { userId: string; misses: number; at: Date }[] = [];
  orsRequests: { origin: [number, number]; dests: [number, number][] }[] = [];
  saved: unknown[] = [];
  ors: Deps["orsMatrix"] = (_o, dests) =>
    Promise.resolve({
      distancesKm: dests.map((_, i) => 30.04 + i * 100),
      durationsMin: dests.map((_, i) => 44.6 + i * 60),
    });
  now = () => NOW;
  countRecentOrsCalls = (u: string, since: Date) =>
    Promise.resolve(this.calls.filter((c) => c.userId === u && c.misses > 0 && c.at >= since).length);
  logCall = (u: string, misses: number) => {
    this.calls.push({ userId: u, misses, at: NOW });
    return Promise.resolve();
  };
  loadMandis = (ids: number[]) => Promise.resolve(MANDIS.filter((m) => ids.includes(m.id)));
  loadCache = (cell: string, ids: number[]) =>
    Promise.resolve(this.cache.filter((c) => c.cell === cell && ids.includes(c.mandi_id)));
  saveCache = (rows: Omit<CacheRow, "fetched_at">[], cell: string) => {
    for (const r of rows) {
      this.cache.push({ ...r, cell, fetched_at: NOW.toISOString() });
      this.saved.push(r);
    }
    return Promise.resolve();
  };
  orsMatrix: Deps["orsMatrix"] = (o, d) => {
    this.orsRequests.push({ origin: o, dests: d });
    return this.ors(o, d);
  };
}

const req = (ids: number[], extra: Record<string, unknown> = {}) => ({ ...ORIGIN, mandi_ids: ids, ...extra });
type Row = { mandi_id: number; distance_km: number | null; duration_min: number | null; provider: string | null; cached: boolean };
const rows = (body: Record<string, unknown>) => body.results as Row[];

Deno.test("origin cell matches the SQL origin_cell()", () => {
  assertEquals(originCell(16.305, 80.449), "1630:8044");
  assertEquals(originCell(17.0, 80.0), "1700:8000");
});

Deno.test("cache miss -> one ORS call for all misses, results saved", async () => {
  const f = new Fake();
  const r = await handle("u1", req([1, 2]), f);
  assertEquals(r.status, 200);
  assertEquals(f.orsRequests.length, 1);
  assertEquals(f.orsRequests[0].origin, [80.445, 16.305]); // cell centre, [lng, lat]
  assertEquals(f.orsRequests[0].dests, [[80.44, 16.30], [80.62, 16.51]]);
  assertEquals(rows(r.body).map((x) => [x.mandi_id, x.distance_km, x.duration_min, x.provider, x.cached]), [
    [1, 30, 45, "ors", false],
    [2, 130, 105, "ors", false],
  ]);
  assertEquals(f.saved.length, 2);
  assertEquals(f.calls.length, 1);
});

Deno.test("cache hit -> no ORS call, not counted against the limit", async () => {
  const f = new Fake();
  await handle("u1", req([1, 2]), f);
  const r = await handle("u2", { lat: 16.3051, lng: 80.4489, mandi_ids: [2, 1] }, f); // same cell
  assertEquals(f.orsRequests.length, 1);
  assertEquals(rows(r.body).map((x) => [x.mandi_id, x.provider, x.cached]), [[2, "ors", true], [1, "ors", true]]);
  assertEquals(f.calls.filter((c) => c.userId === "u2").length, 0);
});

Deno.test("mixed: only the misses go to ORS", async () => {
  const f = new Fake();
  await handle("u1", req([1]), f);
  await handle("u1", req([1, 3]), f);
  assertEquals(f.orsRequests[1].dests, [[79.99, 14.44]]);
});

Deno.test("stale cache (> CACHE_DAYS) is refreshed", async () => {
  const f = new Fake();
  const old = new Date(NOW.getTime() - (CACHE_DAYS + 1) * 864e5).toISOString();
  f.cache.push({ cell: "1630:8044", mandi_id: 1, distance_km: 99, duration_min: 99, provider: "ors", fetched_at: old });
  const r = await handle("u1", req([1]), f);
  assertEquals(f.orsRequests.length, 1);
  assertEquals(rows(r.body)[0].distance_km, 30);
});

Deno.test("ORS failure -> straight line x 1.3 estimate, nothing cached", async () => {
  const f = new Fake();
  f.ors = () => Promise.reject(new Error("ORS HTTP 503"));
  const r = await handle("u1", req([2]), f);
  assertEquals(r.status, 200);
  const x = rows(r.body)[0];
  const expected = Math.round(haversineKm(ORIGIN.lat, ORIGIN.lng, 16.51, 80.62) * 1.3 * 10) / 10;
  assertEquals([x.provider, x.distance_km, x.cached], ["estimate", expected, false]);
  assertEquals(x.duration_min, Math.round((expected / 40) * 60));
  assertEquals(r.body.fallback_reason, "routing service unavailable");
  assertEquals(f.saved.length, 0);
});

Deno.test("ORS 'no route' (null) for one mandi -> estimate for that one only", async () => {
  const f = new Fake();
  f.ors = () => Promise.resolve({ distancesKm: [12, null], durationsMin: [20, null] });
  const r = await handle("u1", req([1, 2]), f);
  assertEquals(rows(r.body).map((x) => x.provider), ["ors", "estimate"]);
  assertEquals(f.saved.length, 1);
});

Deno.test("ORS wrong-length answer is treated as a failure", async () => {
  const f = new Fake();
  f.ors = () => Promise.resolve({ distancesKm: [12], durationsMin: [20] });
  const r = await handle("u1", req([1, 2]), f);
  assertEquals(rows(r.body).map((x) => x.provider), ["estimate", "estimate"]);
});

Deno.test(`rate limit: ${ORS_CALLS_PER_HOUR} ORS calls per user per hour, then estimates`, async () => {
  const f = new Fake();
  for (let i = 0; i < ORS_CALLS_PER_HOUR; i++) f.calls.push({ userId: "u1", misses: 1, at: NOW });
  f.calls.push({ userId: "u1", misses: 1, at: new Date(NOW.getTime() - 3601e3) }); // older than 1 h
  const r = await handle("u1", req([1]), f);
  assertEquals(f.orsRequests.length, 0);
  assertEquals(r.body.rate_limited, true);
  assertEquals(rows(r.body)[0].provider, "estimate");
  // another user is not affected
  const r2 = await handle("u2", req([1]), f);
  assertEquals([r2.body.rate_limited, rows(r2.body)[0].provider], [false, "ors"]);
  // the limited user still gets cache hits
  const r3 = await handle("u1", req([1]), f);
  assertEquals([r3.body.rate_limited, rows(r3.body)[0].cached], [false, true]);
});

Deno.test("unknown mandi id -> null row, no ORS call for it", async () => {
  const f = new Fake();
  const r = await handle("u1", req([999]), f);
  assertEquals(f.orsRequests.length, 0);
  assertEquals(rows(r.body)[0], { mandi_id: 999, distance_km: null, duration_min: null, provider: null, cached: false });
});

Deno.test("not signed in -> 401", async () => {
  const f = new Fake();
  assertEquals((await handle(null, req([1]), f)).status, 401);
  assertEquals(f.orsRequests.length, 0);
});

Deno.test("bad input -> 400 with a reason, never reaches ORS", async () => {
  const f = new Fake();
  const bad: unknown[] = [
    null,
    [1, 2],
    "x",
    { lng: 80, mandi_ids: [1] },
    { lat: "16", lng: 80, mandi_ids: [1] },
    { lat: NaN, lng: 80, mandi_ids: [1] },
    { lat: 28.6, lng: 77.2, mandi_ids: [1] }, // Delhi
    { lat: 16, lng: 80, mandi_ids: [] },
    { lat: 16, lng: 80, mandi_ids: Array.from({ length: 26 }, (_, i) => i + 1) },
    { lat: 16, lng: 80, mandi_ids: [1.5] },
    { lat: 16, lng: 80, mandi_ids: [-1] },
    { lat: 16, lng: 80, mandi_ids: ["1"] },
    { lat: 16, lng: 80 },
  ];
  for (const b of bad) {
    const r = await handle("u1", b, f);
    assertEquals(r.status, 400, JSON.stringify(b));
    assert(typeof r.body.error === "string");
  }
  assertEquals(f.orsRequests.length, 0);
});

Deno.test("duplicate ids are de-duplicated", () => {
  assertEquals(parseInput({ lat: 16, lng: 80, mandi_ids: [3, 1, 3] }).mandiIds, [3, 1]);
});

Deno.test("ORS URL: HeiGIT host by default, overridable, https only", () => {
  const def = "https://api.heigit.org/openrouteservice/v2/matrix/driving-car";
  assertEquals(orsMatrixUrl(undefined), def);
  assertEquals(orsMatrixUrl(""), def);
  assertEquals(orsMatrixUrl("  "), def);
  assertEquals(orsMatrixUrl("https://ors.example.org/ors/"), "https://ors.example.org/ors/v2/matrix/driving-car");
  assertThrows(() => orsMatrixUrl("http://api.heigit.org/openrouteservice"));
  assertThrows(() => orsMatrixUrl("not a url"));
});

Deno.test("ORS request body: origin is the only source", () => {
  assertEquals(orsMatrixBody([80.445, 16.305], [[80.44, 16.3], [80.62, 16.51]]), {
    locations: [[80.445, 16.305], [80.44, 16.3], [80.62, 16.51]],
    sources: [0],
    destinations: [1, 2],
    metrics: ["distance", "duration"],
    units: "km",
  });
});

Deno.test("ORS response parsing (mocked HeiGIT answer)", () => {
  const mocked = { distances: [[12.34, null]], durations: [[1500, null]], metadata: { service: "matrix" } };
  assertEquals(parseOrsMatrix(mocked, 2), { distancesKm: [12.34, null], durationsMin: [25, null] });
  assertThrows(() => parseOrsMatrix({ distances: [[1]], durations: [[1]] }, 2));
  assertThrows(() => parseOrsMatrix({ error: { code: 2003 } }, 1));
});

// ---------------------------------------------------------------- real ORS call path (mocked fetch)

const KEY = "test-ors-key-SECRET-123";
const URL_ = "https://api.heigit.org/openrouteservice/v2/matrix/driving-car";
type Seen = { url: string; init: RequestInit };

function mockFetch(status: number, body: string, seen: Seen[] = []): typeof fetch {
  return ((url: string, init: RequestInit) => {
    seen.push({ url, init });
    return Promise.resolve(new Response(body, { status, headers: { "Content-Type": "application/json" } }));
  }) as unknown as typeof fetch;
}

function withLog(f: Fake) {
  const lines: { level: string; msg: string; fields: Record<string, unknown> }[] = [];
  const log: LogFn = (level, msg, fields) => lines.push({ level, msg, fields });
  Object.assign(f, { log, orsPath: "api.heigit.org/openrouteservice/v2/matrix/driving-car" });
  return lines;
}

Deno.test("ORS request: HeiGIT URL, raw key in Authorization, [lng, lat] order", async () => {
  const seen: Seen[] = [];
  const call = orsMatrixViaFetch(mockFetch(200, JSON.stringify({ distances: [[12.3]], durations: [[900]] }), seen), URL_, KEY);
  const r = await call([80.445, 16.305], [[80.62, 16.51]]);
  assertEquals(r, { distancesKm: [12.3], durationsMin: [15] });
  assertEquals(seen[0].url, URL_);
  assertEquals((seen[0].init.headers as Record<string, string>).Authorization, KEY);
  assertEquals(seen[0].init.method, "POST");
  const body = JSON.parse(seen[0].init.body as string);
  assertEquals(body.locations, [[80.445, 16.305], [80.62, 16.51]]); // lng first
  assert(body.locations.every(([lng, lat]: number[]) => lng > 76 && lat < 20));
});

Deno.test("ORS 403 (key refused): ors_status, log has path + status + body, never the key", async () => {
  const f = new Fake();
  const lines = withLog(f);
  const errBody = JSON.stringify({ error: `Access to this API has been disallowed for ${KEY}` });
  f.ors = orsMatrixViaFetch(mockFetch(403, errBody), URL_, KEY);
  const r = await handle("u1", req([1, 2]), f);
  assertEquals(r.status, 200);
  assertEquals(r.body.ors_status, "http_403");
  assertEquals(rows(r.body).map((x) => x.provider), ["estimate", "estimate"]);
  const e = lines.find((l) => l.msg === "ors call failed")!;
  assertEquals(e.level, "error");
  assertEquals(e.fields.status, "http_403");
  assertEquals(e.fields.http_status, 403);
  assertEquals(e.fields.path, "api.heigit.org/openrouteservice/v2/matrix/driving-car");
  assert(String(e.fields.body).includes("Access to this API has been disallowed"));
  const everything = JSON.stringify(lines) + JSON.stringify(r.body);
  assert(!everything.includes(KEY), "key leaked into a log or the response");
});

Deno.test("ORS failure codes: no key, timeout, network error, non-JSON / wrong shape", async () => {
  const cases: [typeof fetch, string | null, string][] = [
    [mockFetch(200, "{}"), null, "no_key"],
    [(() => Promise.reject(new DOMException("timed out", "TimeoutError"))) as unknown as typeof fetch, KEY, "timeout"],
    [(() => Promise.reject(new TypeError("dns error"))) as unknown as typeof fetch, KEY, "network_error"],
    [mockFetch(200, "<html>gateway</html>"), KEY, "bad_response"],
    [mockFetch(200, JSON.stringify({ distances: [[1, 2]], durations: [[1, 2]] })), KEY, "bad_response"],
    [mockFetch(404, JSON.stringify({ error: { code: 6010, message: "no routable point" } })), KEY, "http_404"],
  ];
  for (const [fetchImpl, key, code] of cases) {
    const f = new Fake();
    withLog(f);
    f.ors = orsMatrixViaFetch(fetchImpl, URL_, key);
    const r = await handle("u1", req([1]), f);
    assertEquals(r.body.ors_status, code);
    assertEquals(rows(r.body)[0].provider, "estimate");
  }
  assert(new OrsError("http_403", 403).message.includes("403"));
});

Deno.test("ors_status: ok after a good call, not_needed when all cached, rate_limited when over the limit", async () => {
  const f = new Fake();
  withLog(f);
  assertEquals((await handle("u1", req([1]), f)).body.ors_status, "ok");
  assertEquals((await handle("u1", req([1]), f)).body.ors_status, "not_needed");
  for (let i = 0; i < ORS_CALLS_PER_HOUR; i++) f.calls.push({ userId: "u9", misses: 1, at: NOW });
  assertEquals((await handle("u9", req([2]), f)).body.ors_status, "rate_limited");
});

Deno.test("cache write failure keeps the good ORS distances (was: all fell back to estimates)", async () => {
  const f = new Fake();
  const lines = withLog(f);
  f.saveCache = () => Promise.reject(new Error('permission denied for table road_distances'));
  const r = await handle("u1", req([1, 2]), f);
  assertEquals(r.body.ors_status, "ok");
  assertEquals(r.body.cache_saved, false);
  assertEquals(rows(r.body).map((x) => [x.provider, x.distance_km]), [["ors", 30], ["ors", 130]]);
  assert(lines.some((l) => l.level === "error" && l.msg === "road_distances cache write failed" &&
    String(l.fields.error).includes("permission denied")));
});

// Found on the live project (2026-12): the ORS_API_KEY secret was missing. Each call
// silently fell back to estimates; now it says so in the log and in ors_status, and
// never makes a key-less request to ORS.
Deno.test("missing ORS_API_KEY secret: no request sent, ors_status no_key, logged, estimates returned", async () => {
  const f = new Fake();
  const lines = withLog(f);
  const seen: Seen[] = [];
  f.ors = orsMatrixViaFetch(mockFetch(200, "{}", seen), URL_, undefined);
  const r = await handle("u1", req([1, 2]), f);
  assertEquals(seen.length, 0, "no key-less request to ORS");
  assertEquals(r.status, 200);
  assertEquals(r.body.ors_status, "no_key");
  assertEquals(r.body.fallback_reason, "routing service unavailable");
  assertEquals(rows(r.body).map((x) => x.provider), ["estimate", "estimate"]);
  assertEquals(f.saved.length, 0); // estimates are never cached
  const e = lines.find((l) => l.msg === "ors call failed")!;
  assertEquals([e.level, e.fields.status, e.fields.path], ["error", "no_key", "api.heigit.org/openrouteservice/v2/matrix/driving-car"]);
  // empty-string secret behaves the same
  const f2 = new Fake();
  f2.ors = orsMatrixViaFetch(mockFetch(200, "{}", seen), URL_, "");
  assertEquals((await handle("u1", req([1]), f2)).body.ors_status, "no_key");
  assertEquals(seen.length, 0);
});
