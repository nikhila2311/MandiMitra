// send-push Edge Function: deliver notifications rows as FCM pushes.
// Callers: pooling triggers via pg_net (x-push-secret header) and the daily job
// (Authorization: Bearer <service-role key>). Deploy with --no-verify-jwt: this
// function checks the caller itself (see logic.authorize).
//
// Secrets (`supabase secrets set`): FCM_SERVICE_ACCOUNT (service-account JSON or its
// base64), PUSH_WEBHOOK_SECRET (same value as the Vault secret 'push_webhook_secret').
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by Supabase.
import { createClient } from "npm:@supabase/supabase-js@2";
import { fcmSender, parseServiceAccount } from "./fcm.ts";
import {
  authorize,
  type Deps,
  handle,
  type NotificationRow,
  type Prefs,
  type PushMessage,
  type SendResult,
  type TokenRow,
} from "./logic.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const admin = createClient(SUPABASE_URL, SERVICE_KEY, {
  auth: { persistSession: false, autoRefreshToken: false },
});

function check<T>(r: { data: T; error: { message: string } | null }): T {
  if (r.error) throw new Error(r.error.message);
  return r.data;
}

let sender: ((m: PushMessage) => Promise<SendResult>) | null = null;
function getSender() {
  if (!sender) sender = fcmSender(fetch, parseServiceAccount(Deno.env.get("FCM_SERVICE_ACCOUNT")));
  return sender;
}

const deps: Deps = {
  now: () => new Date(),
  async loadNotifications(ids) {
    return (check(await admin.from("notifications").select("id, user_id, type, data, push_status").in("id", ids)) ??
      []) as NotificationRow[];
  },
  async loadLanguages(userIds) {
    const rows = check(await admin.from("profiles").select("id, language").in("id", userIds)) as {
      id: string;
      language: string;
    }[] | null;
    return Object.fromEntries((rows ?? []).map((r) => [r.id, r.language]));
  },
  async loadPrefs(userIds) {
    const rows = check(await admin.from("notification_prefs").select("*").in("user_id", userIds)) as
      | (Partial<Prefs> & { user_id: string })[]
      | null;
    return Object.fromEntries((rows ?? []).map((r) => [r.user_id, r]));
  },
  async loadTokens(userIds) {
    return (check(await admin.from("device_tokens").select("user_id, token").in("user_id", userIds)) ??
      []) as TokenRow[];
  },
  async saveResult(id, title, body, status) {
    check(await admin.from("notifications").update({ title, body, push_status: status }).eq("id", id));
  },
  async deleteTokens(tokens) {
    check(await admin.from("device_tokens").delete().in("token", tokens));
  },
  send: (m) => getSender()(m),
  // one JSON line per event: Dashboard > Edge Functions > send-push > Logs (no tokens, no texts)
  log: (level, msg, fields) => {
    const line = JSON.stringify({ fn: "send-push", msg, ...fields });
    if (level === "error") console.error(line);
    else console.log(line);
  },
};

const authEnv = {
  webhookSecret: Deno.env.get("PUSH_WEBHOOK_SECRET"),
  serviceRoleKey: SERVICE_KEY,
  async isServiceKey(key: string) {
    // only service-role / secret keys may list auth users
    const res = await fetch(`${SUPABASE_URL}/auth/v1/admin/users?per_page=1`, {
      headers: { apikey: key, Authorization: `Bearer ${key}` },
    });
    await res.body?.cancel();
    return res.ok;
  },
};

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "POST only" });
  const ok = await authorize(req.headers, authEnv);
  let body: unknown = null;
  if (ok) {
    try {
      body = await req.json();
    } catch {
      return json(400, { error: "invalid JSON" });
    }
  }
  const r = await handle(ok, body, deps);
  return json(r.status, r.body);
});
