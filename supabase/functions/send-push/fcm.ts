// FCM HTTP v1 client. Service account JSON comes from the FCM_SERVICE_ACCOUNT secret
// (raw JSON or base64 of it); the private key never leaves the function.
import type { PushMessage, SendResult } from "./logic.ts";

export interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
  token_uri?: string;
}

const stripBom = (s: string) => s.replace(/^﻿/, "").trim();

/** FCM_SERVICE_ACCOUNT as base64 of the JSON file (recommended) or the plain JSON.
 * Base64 may be wrapped over lines, URL-safe (-_) or unpadded; a UTF-8 BOM is ignored.
 * Error messages never include the secret's content. */
export function parseServiceAccount(raw: string | undefined | null): ServiceAccount {
  const v = stripBom(raw ?? "");
  if (!v) throw new Error("FCM_SERVICE_ACCOUNT is not set");
  let text: string;
  if (v.startsWith("{")) {
    text = v;
  } else {
    let b64 = v.replace(/\s+/g, "").replace(/-/g, "+").replace(/_/g, "/");
    b64 += "=".repeat((4 - (b64.length % 4)) % 4);
    try {
      text = stripBom(new TextDecoder("utf-8", { fatal: true }).decode(
        Uint8Array.from(atob(b64), (c) => c.charCodeAt(0)),
      ));
    } catch {
      throw new Error("FCM_SERVICE_ACCOUNT is neither JSON nor valid base64");
    }
  }
  // deno-lint-ignore no-explicit-any
  let j: any;
  try {
    j = JSON.parse(text);
  } catch {
    throw new Error("FCM_SERVICE_ACCOUNT does not decode to valid JSON");
  }
  if (!j || !j.project_id || !j.client_email || !j.private_key) {
    throw new Error("FCM_SERVICE_ACCOUNT lacks project_id / client_email / private_key");
  }
  return j as ServiceAccount;
}

const b64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const b64urlJson = (o: unknown) => b64url(new TextEncoder().encode(JSON.stringify(o)));

async function importKey(pem: string): Promise<CryptoKey> {
  const body = pem.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(body), (c) => c.charCodeAt(0));
  return await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
}

/** Signed JWT assertion for Google's OAuth token endpoint. */
export async function signedAssertion(sa: ServiceAccount, nowSec: number): Promise<string> {
  const header = { alg: "RS256", typ: "JWT" };
  const claims = {
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: sa.token_uri ?? "https://oauth2.googleapis.com/token",
    iat: nowSec,
    exp: nowSec + 3600,
  };
  const input = `${b64urlJson(header)}.${b64urlJson(claims)}`;
  const key = await importKey(sa.private_key);
  const sig = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(input)));
  return `${input}.${b64url(sig)}`;
}

/** Classify an FCM v1 error response. Dead token = UNREGISTERED / NOT_FOUND /
 * SENDER_ID_MISMATCH (token of another Firebase project). */
export function classifyFcmError(status: number, body: unknown): { ok: false; dead: boolean; code: string } {
  // deno-lint-ignore no-explicit-any
  const err = (body as any)?.error ?? {};
  // deno-lint-ignore no-explicit-any
  const details: any[] = Array.isArray(err.details) ? err.details : [];
  const fcmCode = details.find((d) => typeof d?.errorCode === "string")?.errorCode as string | undefined;
  const code = fcmCode ?? err.status ?? `http_${status}`;
  const dead = fcmCode === "UNREGISTERED" || fcmCode === "SENDER_ID_MISMATCH" ||
    (status === 404 && (err.status === "NOT_FOUND" || !fcmCode));
  return { ok: false, dead, code: String(code) };
}

export function fcmBody(msg: PushMessage) {
  return {
    message: {
      token: msg.token,
      notification: { title: msg.title, body: msg.body },
      data: msg.data,
      android: {
        priority: "HIGH",
        notification: {
          channel_id: msg.channel,
          tag: `n${msg.data.notification_id ?? ""}`,
        },
      },
    },
  };
}

/** sender(fetch, serviceAccount) -> send(msg). Caches the OAuth token (~55 min). */
export function fcmSender(fetchImpl: typeof fetch, sa: ServiceAccount, nowMs: () => number = Date.now) {
  let cached: { token: string; until: number } | null = null;

  async function accessToken(): Promise<string> {
    if (cached && cached.until > nowMs()) return cached.token;
    const assertion = await signedAssertion(sa, Math.floor(nowMs() / 1000));
    const res = await fetchImpl(sa.token_uri ?? "https://oauth2.googleapis.com/token", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }),
    });
    if (!res.ok) throw new Error(`oauth_http_${res.status}`);
    const j = await res.json();
    if (!j.access_token) throw new Error("oauth_no_token");
    cached = { token: j.access_token, until: nowMs() + Math.max(60, (j.expires_in ?? 3600) - 300) * 1000 };
    return cached.token;
  }

  return async function send(msg: PushMessage): Promise<SendResult> {
    const token = await accessToken();
    let res: Response;
    try {
      res = await fetchImpl(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
        method: "POST",
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${token}` },
        body: JSON.stringify(fcmBody(msg)),
        signal: AbortSignal.timeout(10_000),
      });
    } catch (e) {
      return {
        ok: false,
        dead: false,
        code: e instanceof Error && e.name === "TimeoutError" ? "timeout" : "network_error",
      };
    }
    if (res.ok) {
      await res.body?.cancel();
      return { ok: true };
    }
    if (res.status === 401) cached = null; // expired token: next call fetches a new one
    let body: unknown = null;
    try {
      body = await res.json();
    } catch { /* not JSON */ }
    return classifyFcmError(res.status, body);
  };
}
