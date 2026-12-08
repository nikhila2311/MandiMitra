// deno test supabase/functions/voice-intent   (no network: Gemini and DB are fakes)
import { assert, assertEquals, assertRejects } from "jsr:@std/assert@1";
import {
  CALLS_PER_DAY,
  canonicalCrop,
  DEFAULT_MODEL,
  errorDetail,
  type Deps,
  GeminiError,
  geminiRequestBody,
  geminiViaFetch,
  handle,
  type GeminiCall,
  type IntentResult,
  parseGeminiResponse,
  parseInput,
  sanitize,
  validModelName,
} from "./logic.ts";

const NOW = new Date("2026-12-08T10:00:00Z");

class Fake implements Deps {
  calls: { userId: string; intent: string; latencyMs: number; status: string; at: Date }[] = [];
  geminiInputs: unknown[] = [];
  logs: { level: string; msg: string; fields: Record<string, unknown> }[] = [];
  reply: () => Promise<unknown> = () =>
    Promise.resolve({
      intent: "where_to_sell", crop: "red_chilli", variety: null, quantity_q: 50, mandi: null,
      offer_price: null, horizon_days: null, screen: null, confidence: 0.92,
    });
  now = () => NOW;
  countCalls = (u: string, since: Date) =>
    Promise.resolve(this.calls.filter((c) => c.userId === u && c.at >= since).length);
  logCall = (userId: string, intent: string, latencyMs: number, status: string) => {
    this.calls.push({ userId, intent, latencyMs, status, at: NOW });
    return Promise.resolve();
  };
  gemini: GeminiCall = (input) => {
    this.geminiInputs.push(input);
    return this.reply().then((value) => ({ value, model: "fake-model" }));
  };
  log = (level: "info" | "error", msg: string, fields: Record<string, unknown>) => {
    this.logs.push({ level, msg, fields });
  };
}

const BODY = { transcript: "Naa daggara 50 quintals mirchi undi. Ekkada ammithe ekkuva labham?", language: "te", crops: ["red_chilli", "cotton", "x"] };

Deno.test("valid JSON from Gemini -> sanitized result, source gemini", async () => {
  const f = new Fake();
  const r = await handle("u1", BODY, f);
  assertEquals(r.status, 200);
  const b = r.body as IntentResult;
  assertEquals(b.intent, "where_to_sell");
  assertEquals(b.crop, "red_chilli");
  assertEquals(b.quantity_q, 50);
  assertEquals(b.confidence, 0.92);
  assertEquals(b.source, "gemini");
  // only the transcript, language and canonical crop names go to the model
  assertEquals(f.geminiInputs[0], { transcript: BODY.transcript, language: "te", crops: ["red_chilli", "cotton"] });
});

Deno.test("logs and stores only intent + latency, never the transcript", async () => {
  const f = new Fake();
  await handle("u1", BODY, f);
  assertEquals(f.calls.length, 1);
  assertEquals(f.calls[0].intent, "where_to_sell");
  assertEquals(f.calls[0].status, "ok");
  const all = JSON.stringify(f.logs) + JSON.stringify(f.calls);
  assert(!all.includes("mirchi"), "transcript leaked into logs");
  assert(!all.includes("daggara"));
});

Deno.test("invalid JSON from Gemini -> unknown/error", async () => {
  const f = new Fake();
  f.reply = () => Promise.reject(new GeminiError("bad_json"));
  const r = await handle("u1", BODY, f);
  assertEquals(r.status, 200);
  assertEquals((r.body as IntentResult).intent, "unknown");
  assertEquals((r.body as IntentResult).source, "error");
  assertEquals(f.calls[0].status, "bad_json");
});

Deno.test("parseGeminiResponse: JSON text, fenced JSON, thoughts skipped, garbage rejected", () => {
  const wrap = (parts: unknown[]) => ({ candidates: [{ content: { parts } }] });
  assertEquals(parseGeminiResponse(wrap([{ text: '{"intent":"help"}' }])), { intent: "help" });
  assertEquals(parseGeminiResponse(wrap([{ text: "```json\n{\"intent\":\"help\"}\n```" }])), { intent: "help" });
  assertEquals(parseGeminiResponse(wrap([{ text: "thinking...", thought: true }, { text: '{"a":1}' }])), { a: 1 });
  let code = "";
  try {
    parseGeminiResponse(wrap([{ text: "Sure! The intent is help." }]));
  } catch (e) {
    code = (e as GeminiError).code;
  }
  assertEquals(code, "bad_json");
  try {
    parseGeminiResponse({ error: "x" });
  } catch (e) {
    code = (e as GeminiError).code;
  }
  assertEquals(code, "bad_response");
});

Deno.test("schema violations are clamped to null / defaults", () => {
  const r = sanitize({
    intent: "sell_everything", // not an intent
    crop: "mango",
    variety: "x".repeat(200),
    quantity_q: -5,
    mandi: "<script>",
    offer_price: 99_999_999,
    horizon_days: 4,
    screen: "admin",
    confidence: 7,
  });
  assertEquals(r.intent, "unknown");
  assertEquals(r.crop, null);
  assertEquals(r.variety, null);
  assertEquals(r.quantity_q, null);
  assertEquals(r.mandi, "script");
  assertEquals(r.offer_price, null);
  assertEquals(r.horizon_days, null);
  assertEquals(r.screen, null);
  assertEquals(r.confidence, 1);

  const ok = sanitize({
    intent: "check_offer", crop: "Chilli", variety: " Teja ", quantity_q: "40", mandi: "Guntur",
    offer_price: "26,500", horizon_days: 7, screen: "compare", confidence: -1,
  });
  assertEquals(ok.crop, "red_chilli");
  assertEquals(ok.variety, "Teja");
  assertEquals(ok.quantity_q, 40);
  assertEquals(ok.offer_price, 26500);
  assertEquals(ok.horizon_days, 7);
  assertEquals(ok.screen, null, "screen only kept for open_screen");
  assertEquals(ok.confidence, 0);

  assertEquals(sanitize({ intent: "open_screen", screen: "sales" }).screen, "sales");
  assertEquals(sanitize(null).intent, "unknown");
  assertEquals(sanitize([1, 2]).intent, "unknown");
  assertEquals(sanitize({ intent: "help", quantity_q: 10000 }).quantity_q, null);
  assertEquals(sanitize({ intent: "help", mandi: "null" }).mandi, null);
});

Deno.test("canonicalCrop aliases", () => {
  assertEquals(canonicalCrop("rice"), "paddy");
  assertEquals(canonicalCrop("Red Chilli"), "red_chilli");
  assertEquals(canonicalCrop("ullipaya"), "onion");
  assertEquals(canonicalCrop(5), null);
});

Deno.test("rate limit: 30 calls per user per day, then 429 rate_limited without calling Gemini", async () => {
  const f = new Fake();
  for (let i = 0; i < CALLS_PER_DAY; i++) {
    assertEquals((await handle("u1", BODY, f)).status, 200);
  }
  const before = f.geminiInputs.length;
  const r = await handle("u1", BODY, f);
  assertEquals(r.status, 429);
  assertEquals((r.body as IntentResult).source, "rate_limited");
  assertEquals(f.geminiInputs.length, before);
  // another user is not affected
  assertEquals((await handle("u2", BODY, f)).status, 200);
});

Deno.test("calls older than 24 h don't count", async () => {
  const f = new Fake();
  for (let i = 0; i < CALLS_PER_DAY; i++) {
    f.calls.push({ userId: "u1", intent: "help", latencyMs: 1, status: "ok", at: new Date(NOW.getTime() - 25 * 3600e3) });
  }
  assertEquals((await handle("u1", BODY, f)).status, 200);
});

Deno.test("missing key -> unknown/error (and still answers 200)", async () => {
  const f = new Fake();
  f.gemini = geminiViaFetch(() => Promise.reject(new Error("must not fetch")), undefined, DEFAULT_MODEL);
  const r = await handle("u1", BODY, f);
  assertEquals(r.status, 200);
  assertEquals((r.body as IntentResult).source, "error");
  assertEquals(f.calls[0].status, "no_key");
});

Deno.test("timeout -> unknown/error", async () => {
  const slowFetch = (_u: string | URL | Request, init?: RequestInit) =>
    new Promise<Response>((_res, rej) => {
      init?.signal?.addEventListener("abort", () => rej(new DOMException("aborted", "AbortError")));
    });
  const call = geminiViaFetch(slowFetch as typeof fetch, "k", DEFAULT_MODEL, 20);
  await assertRejects(() => call({ transcript: "x", language: "en", crops: [] }), GeminiError, "timeout");
  const f = new Fake();
  f.gemini = call;
  const r = await handle("u1", BODY, f);
  assertEquals((r.body as IntentResult).source, "error");
  assertEquals(f.calls[0].status, "timeout");
});

Deno.test("HTTP error from Gemini -> http_<status>; key sent in a header, not the URL", async () => {
  let url = "", key = "";
  const fakeFetch = (u: string | URL | Request, init?: RequestInit) => {
    url = String(u);
    key = new Headers(init?.headers).get("x-goog-api-key") ?? "";
    return Promise.resolve(new Response("quota", { status: 429 }));
  };
  const call = geminiViaFetch(fakeFetch as typeof fetch, "SECRET123", "gemini-x");
  await assertRejects(() => call({ transcript: "x", language: "en", crops: [] }), GeminiError, "http_429");
  assert(url.endsWith("/gemini-x:generateContent"));
  assert(!url.includes("SECRET123"));
  assertEquals(key, "SECRET123");
});

Deno.test("full fetch path: Gemini answer parsed and validated", async () => {
  const fakeFetch = () =>
    Promise.resolve(Response.json({
      candidates: [{ content: { parts: [{ text: JSON.stringify({ intent: "price_at_mandi", crop: "red_chilli", mandi: "Guntur", confidence: 0.8 }) }] } }],
    }));
  const f = new Fake();
  f.gemini = geminiViaFetch(fakeFetch as typeof fetch, "k", DEFAULT_MODEL);
  const b = (await handle("u1", { transcript: "గుంటూరులో మిర్చి ధర ఎంత?", language: "te" }, f)).body as IntentResult;
  assertEquals(b.intent, "price_at_mandi");
  assertEquals(b.mandi, "Guntur");
  assertEquals(b.quantity_q, null);
});

Deno.test("input validation: auth, empty, too long, language default", async () => {
  const f = new Fake();
  assertEquals((await handle(null, BODY, f)).status, 401);
  assertEquals((await handle("u1", { transcript: "   " }, f)).status, 400);
  assertEquals((await handle("u1", { transcript: "అ".repeat(301) }, f)).status, 400);
  assertEquals((await handle("u1", { transcript: "అ".repeat(300) }, f)).status, 200);
  assertEquals(parseInput({ transcript: "hi", language: "fr" }).language, "en");
  assertEquals(f.geminiInputs.length, 1);
});

Deno.test("request body: structured output schema, temperature 0, crops in the prompt", () => {
  const b = geminiRequestBody({ transcript: "q", language: "en", crops: ["paddy"] });
  assertEquals(b.generationConfig.responseMimeType, "application/json");
  assertEquals(b.generationConfig.temperature, 0);
  assert(b.systemInstruction.parts[0].text.endsWith("paddy"));
  assert(b.generationConfig.responseJsonSchema.required.includes("intent"));
});

Deno.test("model name from secret is validated", () => {
  assertEquals(validModelName(undefined), DEFAULT_MODEL);
  assertEquals(validModelName(" gemini-3.5-flash-lite "), "gemini-3.5-flash-lite");
  assertEquals(validModelName("../../evil?x=1"), DEFAULT_MODEL);
});

Deno.test("503 from the main model -> fallback model answers; logged with its name", async () => {
  const urls: string[] = [];
  const fakeFetch = (u: string | URL | Request) => {
    urls.push(String(u));
    if (String(u).includes("main-model")) {
      return Promise.resolve(Response.json({ error: { code: 503, message: "The model is overloaded." } }, { status: 503 }));
    }
    return Promise.resolve(Response.json({
      candidates: [{ content: { parts: [{ text: JSON.stringify({ intent: "help", confidence: 0.9 }) }] } }],
    }));
  };
  const f = new Fake();
  f.gemini = geminiViaFetch(fakeFetch as typeof fetch, "k", ["main-model", "lite-model"]);
  const r = await handle("u1", BODY, f);
  assertEquals((r.body as IntentResult).intent, "help");
  assertEquals(urls.length, 2);
  assertEquals(f.logs.at(-1)!.fields.model, "lite-model");
  assertEquals(f.calls[0].status, "ok");
});

Deno.test("400 is not retried; both models overloaded -> error with Google's message (no key, no transcript)", async () => {
  let n = 0;
  const bad = () => {
    n++;
    return Promise.resolve(Response.json({ error: { message: "Invalid JSON payload SECRETKEY" } }, { status: 400 }));
  };
  const f = new Fake();
  f.gemini = geminiViaFetch(bad as typeof fetch, "SECRETKEY", ["a", "b"]);
  await handle("u1", BODY, f);
  assertEquals(n, 1);
  assertEquals(f.calls[0].status, "http_400");

  const busy = () => Promise.resolve(new Response("overloaded", { status: 503 }));
  const g = new Fake();
  g.gemini = geminiViaFetch(busy as typeof fetch, "SECRETKEY", ["a", "b"]);
  await handle("u1", BODY, g);
  assertEquals(g.calls[0].status, "http_503");
  const line = JSON.stringify(g.logs.at(-1));
  assert(line.includes("overloaded"));
  assert(!line.includes("SECRETKEY"));
  assert(!line.includes("mirchi"));
  assertEquals(errorDetail('{"error":{"message":"bad SECRETKEY here"}}', "SECRETKEY"), "bad [key] here");
});
