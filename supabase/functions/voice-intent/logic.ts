// Pure request logic for the voice-intent Edge Function. All I/O is injected
// (Deps) so logic_test.ts runs it with a mocked Gemini.
//
// The model ONLY classifies the question and pulls out slots. It never writes
// prices, amounts or advice: the app answers from its own data. Everything the
// model returns is validated and clamped here.

export const MAX_TRANSCRIPT = 300;
export const CALLS_PER_DAY = 30; // per user, rolling 24 h
// The app waits 4 s and then uses its own parser; answering later is wasted work.
export const GEMINI_TIMEOUT_MS = 3_800;
// Lite first: intent classification is small, and lite answers fast on the free tier.
export const DEFAULT_MODEL = "gemini-3.5-flash-lite";
export const DEFAULT_FALLBACK_MODEL = "gemini-3.8-flash";
export const GEMINI_BASE = "https://generativelanguage.googleapis.com/v1beta/models";

export const INTENTS = [
  "where_to_sell",
  "price_at_mandi",
  "check_offer",
  "sell_or_wait",
  "my_dues",
  "open_screen",
  "help",
  "unknown",
] as const;
export type Intent = (typeof INTENTS)[number];

export const CROPS = ["red_chilli", "cotton", "paddy", "groundnut", "tomato", "onion"] as const;
export const SCREENS = ["home", "compare", "mandis", "pooling", "sales", "check_offer", "alerts", "settings"] as const;
export const HORIZONS = [1, 3, 5, 7] as const;

/** Extra spellings the model might return for a canonical crop. */
const CROP_ALIASES: Record<string, string> = {
  chilli: "red_chilli", chili: "red_chilli", red_chili: "red_chilli", mirchi: "red_chilli", dry_chillies: "red_chilli",
  rice: "paddy", vadlu: "paddy", vari: "paddy",
  peanut: "groundnut", verusenaga: "groundnut",
  tomatoes: "tomato", tamata: "tomato",
  onions: "onion", ullipaya: "onion", ulli: "onion",
  patti: "cotton", kapas: "cotton",
};

export interface IntentResult {
  intent: Intent;
  crop: string | null;
  variety: string | null;
  quantity_q: number | null;
  mandi: string | null;
  offer_price: number | null;
  horizon_days: number | null;
  screen: string | null;
  confidence: number;
  source: "gemini" | "error" | "rate_limited";
}

export const UNKNOWN = (source: IntentResult["source"]): IntentResult => ({
  intent: "unknown", crop: null, variety: null, quantity_q: null, mandi: null,
  offer_price: null, horizon_days: null, screen: null, confidence: 0, source,
});

// ------------------------------------------------------------------ input

export class BadInput extends Error {}

export interface Input {
  transcript: string;
  language: "te" | "en";
  crops: string[];
}

export function parseInput(body: unknown): Input {
  const b = (body ?? {}) as Record<string, unknown>;
  const t = typeof b.transcript === "string" ? b.transcript.replace(/\s+/g, " ").trim() : "";
  if (!t) throw new BadInput("transcript required");
  if ([...t].length > MAX_TRANSCRIPT) throw new BadInput(`transcript over ${MAX_TRANSCRIPT} characters`);
  const language = b.language === "te" ? "te" : "en";
  const crops = Array.isArray(b.crops)
    ? [...new Set(b.crops.filter((c): c is string => typeof c === "string" && (CROPS as readonly string[]).includes(c)))]
    : [];
  return { transcript: t, language, crops };
}

// ------------------------------------------------------------------ validation

const num = (v: unknown): number | null => {
  const n = typeof v === "number" ? v : typeof v === "string" ? Number(v.replace(/,/g, "")) : NaN;
  return Number.isFinite(n) ? n : null;
};

/** Short free text from the model: trimmed, no control chars, length-capped; else null. */
function shortText(v: unknown, max: number): string | null {
  if (typeof v !== "string") return null;
  const s = v.replace(/[\u0000-\u001f<>{}]/g, " ").replace(/\s+/g, " ").trim();
  if (!s || s.length > max || /^(null|none|unknown|n\/a)$/i.test(s)) return null;
  return s;
}

export function canonicalCrop(v: unknown): string | null {
  if (typeof v !== "string") return null;
  const k = v.trim().toLowerCase().replace(/[\s-]+/g, "_");
  if ((CROPS as readonly string[]).includes(k)) return k;
  return CROP_ALIASES[k] ?? null;
}

/** Validates/clamps whatever the model returned. Unknown values become null; never throws. */
export function sanitize(raw: unknown): IntentResult {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return UNKNOWN("error");
  const o = raw as Record<string, unknown>;
  const intent = (INTENTS as readonly string[]).includes(o.intent as string) ? (o.intent as Intent) : "unknown";
  const q = num(o.quantity_q);
  const price = num(o.offer_price);
  const h = num(o.horizon_days);
  const c = num(o.confidence);
  const screen = typeof o.screen === "string" && (SCREENS as readonly string[]).includes(o.screen) ? o.screen : null;
  return {
    intent,
    crop: canonicalCrop(o.crop),
    variety: shortText(o.variety, 40),
    quantity_q: q != null && q > 0 && q <= 9999 ? Math.round(q * 100) / 100 : null,
    mandi: shortText(o.mandi, 60),
    // ₹/quintal for our crops lies far inside this
    offer_price: price != null && price >= 100 && price <= 200_000 ? Math.round(price) : null,
    horizon_days: h != null && (HORIZONS as readonly number[]).includes(h) ? h : null,
    screen: intent === "open_screen" ? screen : null,
    confidence: c == null ? 0 : Math.min(1, Math.max(0, c)),
    source: "gemini",
  };
}

// ------------------------------------------------------------------ Gemini

export const RESPONSE_SCHEMA = {
  type: "object",
  properties: {
    intent: { type: "string", enum: [...INTENTS] },
    crop: { type: ["string", "null"], enum: [...CROPS, null] },
    variety: { type: ["string", "null"] },
    quantity_q: { type: ["number", "null"] },
    mandi: { type: ["string", "null"] },
    offer_price: { type: ["number", "null"] },
    horizon_days: { type: ["integer", "null"], enum: [...HORIZONS, null] },
    screen: { type: ["string", "null"], enum: [...SCREENS, null] },
    confidence: { type: "number", minimum: 0, maximum: 1 },
  },
  required: ["intent", "crop", "variety", "quantity_q", "mandi", "offer_price", "horizon_days", "screen", "confidence"],
};

export const SYSTEM_PROMPT = `You classify one question from a farmer in Andhra Pradesh / Telangana (India) using a crop-selling app.
The question may be Telugu script, romanised Telugu, English, or mixed. Return ONLY the JSON object of the schema.
You never answer the question and never invent prices: only extract what the farmer said.

intent:
- where_to_sell: which mandi/market gives the most money / best profit (e.g. "ekkada ammithe ekkuva labham", "ఎక్కడ అమ్మితే").
- price_at_mandi: today's price/rate of a crop (at a mandi) ("ధర ఎంత", "rate entha").
- check_offer: a trader/buyer offers a price, is it fair? ("ఇస్తున్నారు", "offering", "ఆఫర్").
- sell_or_wait: sell now or wait / will price go up ("ఆగాలా", "wait cheyala", "price peruguthunda").
- my_dues: money traders still owe me / pending payments ("బాకీ", "baki", "dues").
- open_screen: open a part of the app (screen: home, compare, mandis, pooling (shared truck), sales (My Sales), check_offer, alerts, settings).
- help: what can you do / how to use.
- unknown: anything else or unclear.
crop: one of red_chilli (mirchi, మిర్చి, chilli), cotton (patti, పత్తి), paddy (vadlu, వడ్లు, vari, వరి, rice), groundnut (verusenaga, వేరుశెనగ), tomato (టమాటా), onion (ullipaya, ఉల్లిపాయ); else null.
variety: only if a variety is named (e.g. "Teja", "334", "BPT 5204"), else null.
quantity_q: quantity in quintals as a number (convert Telugu/English number words; "50 bastalu" = bags, not quintals -> null unless quintals are said; 1 tonne = 10 quintals).
mandi: market/town name if said, written in English letters without Telugu case endings (గుంటూరులో -> "Guntur"), else null.
offer_price: the rupees per quintal a trader offers, as a number, else null.
horizon_days: 1, 3, 5 or 7 if the farmer says how many days they could wait (a week = 7), else null.
confidence: 0..1, how sure you are of the intent.
The farmer's profile crops (use only to disambiguate): `;

/** The model's parsed JSON, plus which model answered (main or fallback). */
export type GeminiCall = (input: Input) => Promise<{ value: unknown; model: string }>;

export class GeminiError extends Error {
  constructor(
    readonly code: string, // no_key | timeout | http_<status> | bad_json | bad_response | network_error
    readonly model?: string,
    readonly detail?: string, // Google's error message (no input, no key)
  ) {
    super(`gemini ${code}`);
  }
}

export function validModelName(m: string | null | undefined, fallback = DEFAULT_MODEL): string {
  const s = (m ?? "").trim();
  return /^[a-z0-9][a-z0-9.\-]{1,60}$/.test(s) ? s : fallback;
}

export function geminiRequestBody(input: Input) {
  return {
    systemInstruction: { parts: [{ text: SYSTEM_PROMPT + (input.crops.join(", ") || "none") }] },
    contents: [{
      role: "user",
      parts: [{ text: JSON.stringify({ app_language: input.language, question: input.transcript }) }],
    }],
    generationConfig: {
      temperature: 0,
      maxOutputTokens: 400,
      responseMimeType: "application/json",
      responseJsonSchema: RESPONSE_SCHEMA,
    },
  };
}

/** Text of the first candidate (thought parts skipped), parsed as JSON. */
export function parseGeminiResponse(j: unknown): unknown {
  const parts = (j as { candidates?: { content?: { parts?: { text?: string; thought?: boolean }[] } }[] })
    ?.candidates?.[0]?.content?.parts;
  if (!Array.isArray(parts)) throw new GeminiError("bad_response");
  const text = parts.filter((p) => !p.thought && typeof p.text === "string").map((p) => p.text).join("").trim();
  const stripped = text.replace(/^```(?:json)?\s*/i, "").replace(/```$/, "").trim();
  try {
    return JSON.parse(stripped);
  } catch {
    throw new GeminiError("bad_json");
  }
}

/** Google's short error message (never contains our input), key removed, capped. */
export function errorDetail(body: string, key: string): string {
  let msg = body;
  try {
    msg = (JSON.parse(body) as { error?: { message?: string } })?.error?.message ?? body;
  } catch { /* plain text */ }
  return msg.split(key).join("[key]").replace(/\s+/g, " ").slice(0, 160);
}

/** Worth trying the next model: overloaded / quota / server error. */
const retryable = (status: number) => status === 429 || status >= 500;

/** Real Gemini call (key in a header, never in the URL or a log). [models]: the main
 *  model, then fallbacks tried on 429/5xx, all within one overall [timeoutMs]. */
export function geminiViaFetch(
  fetchImpl: typeof fetch,
  key: string | null | undefined,
  models: string | string[],
  timeoutMs = GEMINI_TIMEOUT_MS,
): GeminiCall {
  const list = [...new Set(typeof models === "string" ? [models] : models)];
  return async (input) => {
    if (!key) throw new GeminiError("no_key");
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), timeoutMs);
    try {
      let last: GeminiError = new GeminiError("bad_response");
      for (const [i, model] of list.entries()) {
        let res: Response;
        try {
          res = await fetchImpl(`${GEMINI_BASE}/${model}:generateContent`, {
            method: "POST",
            headers: { "Content-Type": "application/json", "x-goog-api-key": key },
            body: JSON.stringify(geminiRequestBody(input)),
            signal: ctrl.signal,
          });
        } catch (e) {
          throw new GeminiError(
            ctrl.signal.aborted || (e as Error)?.name === "AbortError" ? "timeout" : "network_error",
            model,
          );
        }
        if (!res.ok) {
          const detail = errorDetail(await res.text().catch(() => ""), key);
          last = new GeminiError(`http_${res.status}`, model, detail);
          if (retryable(res.status) && i + 1 < list.length) continue;
          throw last;
        }
        let j: unknown;
        try {
          j = await res.json();
        } catch {
          throw new GeminiError("bad_json", model);
        }
        return { value: parseGeminiResponse(j), model };
      }
      throw last;
    } finally {
      clearTimeout(timer);
    }
  };
}

// ------------------------------------------------------------------ handler

export type LogFn = (level: "info" | "error", msg: string, fields: Record<string, unknown>) => void;

export interface Deps {
  now(): Date;
  countCalls(userId: string, since: Date): Promise<number>;
  /** Only intent + latency are stored: never the transcript. */
  logCall(userId: string, intent: string, latencyMs: number, status: string): Promise<void>;
  gemini: GeminiCall;
  log?: LogFn;
}

export interface HandlerResponse {
  status: number;
  body: unknown;
}

export async function handle(userId: string | null, body: unknown, deps: Deps): Promise<HandlerResponse> {
  const log: LogFn = deps.log ?? (() => {});
  if (!userId) return { status: 401, body: { error: "sign in required" } };
  let input: Input;
  try {
    input = parseInput(body);
  } catch (e) {
    if (e instanceof BadInput) return { status: 400, body: { error: e.message } };
    throw e;
  }
  const since = new Date(deps.now().getTime() - 24 * 3600 * 1000);
  const used = await deps.countCalls(userId, since);
  if (used >= CALLS_PER_DAY) {
    log("info", "rate limited", { used });
    return { status: 429, body: UNKNOWN("rate_limited") };
  }
  const t0 = Date.now();
  let result: IntentResult;
  let status = "ok";
  const extra: Record<string, unknown> = {};
  try {
    const r = await deps.gemini(input);
    result = sanitize(r.value);
    extra.model = r.model;
  } catch (e) {
    status = e instanceof GeminiError ? e.code : "error";
    if (e instanceof GeminiError) Object.assign(extra, { model: e.model, detail: e.detail });
    result = UNKNOWN("error");
  }
  const latency = Date.now() - t0;
  log(status === "ok" ? "info" : "error", "intent", { intent: result.intent, latency_ms: latency, status, ...extra });
  try {
    await deps.logCall(userId, result.intent, latency, status);
  } catch (e) {
    log("error", "log insert failed", { error: (e as Error)?.message });
  }
  return { status: 200, body: result };
}
