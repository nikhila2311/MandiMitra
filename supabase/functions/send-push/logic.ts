// send-push core (no I/O here: DB, FCM and clock are injected, so tests run offline).
import { compose, type Lang } from "./texts.ts";

export const MAX_IDS = 500;

export type Category =
  | "price_alerts"
  | "best_mandi_digest"
  | "forecast_alerts"
  | "pooling"
  | "payments"
  | "mandi_busy";

export function categoryOf(type: string): Category {
  switch (type) {
    case "price_alert":
    case "price_summary":
      return "price_alerts";
    case "digest":
      return "best_mandi_digest";
    case "forecast":
      return "forecast_alerts";
    case "payment_due":
    case "payment_overdue":
      return "payments";
    case "mandi_busy":
      return "mandi_busy";
    default:
      return "pooling"; // trip_request, request_accepted, request_rejected, trip_cancelled
  }
}

/** Android notification channel (the app creates the same ids). */
export function channelOf(type: string): string {
  const c = categoryOf(type);
  if (c === "price_alerts") return "price_alerts";
  if (c === "pooling") return "pooling";
  if (c === "payments") return "payments";
  if (c === "mandi_busy") return "mandi_status";
  return "forecast_digest";
}

/** Pooling and payment messages still push during quiet hours (mandi_busy waits). */
export function quietApplies(type: string): boolean {
  const c = categoryOf(type);
  return c !== "pooling" && c !== "payments";
}

export interface Prefs {
  price_alerts: boolean;
  best_mandi_digest: boolean;
  forecast_alerts: boolean;
  pooling: boolean;
  payments: boolean;
  mandi_busy: boolean;
  quiet_start: string; // "21:00:00"
  quiet_end: string; // "07:00:00"
}

export const DEFAULT_PREFS: Prefs = {
  price_alerts: true,
  best_mandi_digest: false,
  forecast_alerts: false,
  pooling: true,
  payments: true,
  mandi_busy: true,
  quiet_start: "21:00:00",
  quiet_end: "07:00:00",
};

function minutesOf(t: string): number {
  const m = /^(\d{1,2}):(\d{2})/.exec(t ?? "");
  return m ? Number(m[1]) * 60 + Number(m[2]) : NaN;
}

/** Minutes since midnight in India (UTC+5:30, no DST). */
export function istMinutes(now: Date): number {
  return (now.getUTCHours() * 60 + now.getUTCMinutes() + 330) % 1440;
}

/** start == end -> no quiet hours. Wraps past midnight (21:00 -> 07:00). */
export function inQuietHours(nowMin: number, start: string, end: string): boolean {
  const s = minutesOf(start), e = minutesOf(end);
  if (!Number.isFinite(s) || !Number.isFinite(e) || s === e) return false;
  return s < e ? nowMin >= s && nowMin < e : nowMin >= s || nowMin < e;
}

// ------------------------------------------------------------------ auth
export interface AuthEnv {
  webhookSecret: string | undefined;
  serviceRoleKey: string | undefined;
  /** true if [key] is a service-role / secret API key of this project (admin API probe). */
  isServiceKey(key: string): Promise<boolean>;
}

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let x = 0;
  for (let i = 0; i < a.length; i++) x |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return x === 0;
}

/** Shared secret header (pg_net) or the service-role key (daily job). */
export async function authorize(headers: Headers, env: AuthEnv): Promise<boolean> {
  const secret = headers.get("x-push-secret");
  if (secret && env.webhookSecret && safeEqual(secret, env.webhookSecret)) return true;
  const bearer = (headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "").trim();
  if (!bearer) return false;
  if (env.serviceRoleKey && safeEqual(bearer, env.serviceRoleKey)) return true;
  // sb_secret_* keys (new API keys) differ from the env's legacy JWT: ask the admin API
  if (bearer.startsWith("sb_publishable_")) return false;
  try {
    return await env.isServiceKey(bearer);
  } catch {
    return false;
  }
}

// ------------------------------------------------------------------ input
export class BadInput extends Error {}

/** (a) {"notification_ids": [1,2]} or (b) a Database Webhook on notifications
 * INSERT: {"type":"INSERT","table":"notifications","record":{"id":1,...}}. */
export function parseInput(body: unknown): number[] {
  if (!body || typeof body !== "object") throw new BadInput("JSON object expected");
  const b = body as Record<string, unknown>;
  let ids: unknown[];
  if (Array.isArray(b.notification_ids)) {
    ids = b.notification_ids;
  } else if (b.table === "notifications" && b.type === "INSERT" && b.record && typeof b.record === "object") {
    ids = [(b.record as Record<string, unknown>).id];
  } else {
    throw new BadInput("notification_ids or a notifications INSERT webhook payload expected");
  }
  const out = [...new Set(ids.map(Number))];
  if (out.some((n) => !Number.isSafeInteger(n) || n <= 0)) throw new BadInput("bad notification id");
  if (out.length > MAX_IDS) throw new BadInput(`at most ${MAX_IDS} ids per call`);
  return out;
}

// ------------------------------------------------------------------ deps
export interface NotificationRow {
  id: number;
  user_id: string;
  type: string;
  // deno-lint-ignore no-explicit-any
  data: Record<string, any>;
  push_status: string;
}

export interface TokenRow {
  user_id: string;
  token: string;
}

export interface PushMessage {
  token: string;
  title: string;
  body: string;
  channel: string;
  data: Record<string, string>;
}

/** FCM outcome per token. dead = token no longer valid (delete it). */
export type SendResult = { ok: true } | { ok: false; dead: boolean; code: string };

export type PushStatus = "sent" | "inbox_only" | "quiet" | "no_token" | "failed";

export interface Deps {
  now(): Date;
  loadNotifications(ids: number[]): Promise<NotificationRow[]>;
  loadLanguages(userIds: string[]): Promise<Record<string, string>>;
  loadPrefs(userIds: string[]): Promise<Record<string, Partial<Prefs>>>;
  loadTokens(userIds: string[]): Promise<TokenRow[]>;
  saveResult(id: number, title: string, body: string, status: PushStatus): Promise<void>;
  deleteTokens(tokens: string[]): Promise<void>;
  send(msg: PushMessage): Promise<SendResult>;
  log(level: "info" | "error", msg: string, fields: Record<string, unknown>): void;
}

/** FCM data payload: strings only. The app routes on route/type/ids. */
export function pushData(n: NotificationRow): Record<string, string> {
  const out: Record<string, string> = { notification_id: String(n.id), type: n.type };
  for (const k of ["route", "mandi_id", "crop", "variety", "trip_id", "sale_id", "horizon_days"]) {
    const v = n.data?.[k];
    if (v !== undefined && v !== null && v !== "") out[k] = String(v);
  }
  return out;
}

export interface Outcome {
  id: number;
  status: PushStatus | "skipped";
}

/** Process ids: compose text in the profile language, store it, push if allowed.
 * Only rows still 'pending' (or 'inbox_only' set by the daily job, which get text but
 * no push) are touched, so a repeated call never pushes twice. */
export async function deliver(ids: number[], deps: Deps): Promise<Outcome[]> {
  const rows = (await deps.loadNotifications(ids))
    .filter((r) => r.push_status === "pending" || r.push_status === "inbox_only");
  const outcomes: Outcome[] = ids.filter((id) => !rows.some((r) => r.id === id))
    .map((id) => ({ id, status: "skipped" as const }));
  if (rows.length === 0) return outcomes;

  const users = [...new Set(rows.map((r) => r.user_id))];
  const [langs, prefs, tokens] = await Promise.all([
    deps.loadLanguages(users),
    deps.loadPrefs(users),
    deps.loadTokens(users),
  ]);
  const nowMin = istMinutes(deps.now());
  const dead = new Set<string>();

  for (const n of rows) {
    const lang: Lang = langs[n.user_id] === "en" ? "en" : "te";
    const { title, body } = compose(n.type, n.data ?? {}, lang);
    const p: Prefs = { ...DEFAULT_PREFS, ...(prefs[n.user_id] ?? {}) };
    let status: PushStatus;
    if (n.push_status === "inbox_only" || !p[categoryOf(n.type)]) {
      status = "inbox_only";
    } else if (quietApplies(n.type) && inQuietHours(nowMin, p.quiet_start, p.quiet_end)) {
      status = "quiet";
    } else {
      const mine = tokens.filter((t) => t.user_id === n.user_id && !dead.has(t.token));
      if (mine.length === 0) {
        status = "no_token";
      } else {
        let sent = 0;
        for (const t of mine) {
          let r: SendResult;
          try {
            r = await deps.send({ token: t.token, title, body, channel: channelOf(n.type), data: pushData(n) });
          } catch (e) {
            r = { ok: false, dead: false, code: e instanceof Error ? e.message.slice(0, 80) : "error" };
          }
          if (r.ok) sent++;
          else {
            if (r.dead) dead.add(t.token);
            deps.log("error", "fcm send failed", { id: n.id, code: r.code, dead: r.dead });
          }
        }
        status = sent > 0 ? "sent" : (mine.every((t) => dead.has(t.token)) ? "no_token" : "failed");
      }
    }
    await deps.saveResult(n.id, title, body, status);
    outcomes.push({ id: n.id, status });
  }
  if (dead.size > 0) {
    await deps.deleteTokens([...dead]);
    deps.log("info", "removed dead tokens", { count: dead.size });
  }
  return outcomes;
}

export interface HandlerResponse {
  status: number;
  body: unknown;
}

export async function handle(authorized: boolean, body: unknown, deps: Deps): Promise<HandlerResponse> {
  if (!authorized) return { status: 401, body: { error: "unauthorized" } };
  let ids: number[];
  try {
    ids = parseInput(body);
  } catch (e) {
    if (e instanceof BadInput) return { status: 400, body: { error: e.message } };
    throw e;
  }
  try {
    const outcomes = await deliver(ids, deps);
    const counts: Record<string, number> = {};
    for (const o of outcomes) counts[o.status] = (counts[o.status] ?? 0) + 1;
    deps.log("info", "delivered", { ids: ids.length, ...counts });
    return { status: 200, body: { results: outcomes, counts } };
  } catch (e) {
    deps.log("error", "deliver failed", { error: e instanceof Error ? e.message : String(e) });
    return { status: 500, body: { error: "delivery failed" } };
  }
}
