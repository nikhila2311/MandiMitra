// deno test supabase/functions/send-push   (no network: DB and FCM are fakes)
import {
  assert,
  assertEquals,
  assertFalse,
  assertRejects,
  assertStringIncludes,
  assertThrows,
} from "jsr:@std/assert@1";
import {
  authorize,
  BadInput,
  categoryOf,
  channelOf,
  deliver,
  type Deps,
  handle,
  inQuietHours,
  istMinutes,
  type NotificationRow,
  parseInput,
  type Prefs,
  type PushMessage,
  type PushStatus,
  quietApplies,
  type SendResult,
} from "./logic.ts";
import { classifyFcmError, fcmBody, fcmSender, parseServiceAccount, type ServiceAccount } from "./fcm.ts";
import { compose, inr, shortDate, waitText } from "./texts.ts";

const A = "aaaaaaaa-0000-4000-8000-00000000000a";
const B = "bbbbbbbb-0000-4000-8000-00000000000b";

// 10:00 IST = 04:30 UTC; 22:30 IST = 17:00 UTC
const DAY = new Date("2026-12-07T04:30:00Z");
const NIGHT = new Date("2026-12-07T17:00:00Z");

interface World {
  rows: NotificationRow[];
  langs: Record<string, string>;
  prefs: Record<string, Partial<Prefs>>;
  tokens: { user_id: string; token: string }[];
  now: Date;
  fcm: (m: PushMessage) => SendResult;
}

function fake(w: Partial<World>) {
  const world: World = {
    rows: [],
    langs: { [A]: "te", [B]: "en" },
    prefs: {},
    tokens: [{ user_id: A, token: "tok-a" }, { user_id: B, token: "tok-b" }],
    now: DAY,
    fcm: () => ({ ok: true }),
    ...w,
  };
  const saved: { id: number; title: string; body: string; status: PushStatus }[] = [];
  const sent: PushMessage[] = [];
  const deleted: string[] = [];
  const deps: Deps = {
    now: () => world.now,
    loadNotifications: (ids) => Promise.resolve(world.rows.filter((r) => ids.includes(r.id))),
    loadLanguages: () => Promise.resolve(world.langs),
    loadPrefs: () => Promise.resolve(world.prefs),
    loadTokens: (users) => Promise.resolve(world.tokens.filter((t) => users.includes(t.user_id))),
    saveResult: (id, title, body, status) => {
      saved.push({ id, title, body, status });
      const r = world.rows.find((x) => x.id === id);
      if (r) r.push_status = status;
      return Promise.resolve();
    },
    deleteTokens: (t) => {
      deleted.push(...t);
      world.tokens = world.tokens.filter((x) => !t.includes(x.token));
      return Promise.resolve();
    },
    send: (m) => {
      sent.push(m);
      return Promise.resolve(world.fcm(m));
    },
    log: () => {},
  };
  return { deps, saved, sent, deleted, world };
}

const priceRow = (id: number, user = A, extra: Partial<NotificationRow> = {}): NotificationRow => ({
  id,
  user_id: user,
  type: "price_alert",
  push_status: "pending",
  data: {
    route: "/mandis/mandi/7",
    mandi_id: 7,
    mandi_name: "Guntur",
    crop: "red_chilli",
    variety: "Teja",
    price: 27000,
    threshold: 26500,
    rule_type: "price_above",
  },
  ...extra,
});
const poolRow = (id: number, user = A): NotificationRow => ({
  id,
  user_id: user,
  type: "trip_request",
  push_status: "pending",
  data: {
    route: "/pooling/trip/3",
    trip_id: 3,
    requester_name: "Ravi",
    quantity_q: 10,
    mandi_name: "Guntur",
    travel_date: "2026-12-09",
  },
});

// ------------------------------------------------------------------ auth
const authEnv = (probe = false) => ({
  webhookSecret: "hook-secret",
  serviceRoleKey: "service-jwt",
  isServiceKey: () => Promise.resolve(probe),
});

Deno.test("auth: shared secret header", async () => {
  assert(await authorize(new Headers({ "x-push-secret": "hook-secret" }), authEnv()));
  assertFalse(await authorize(new Headers({ "x-push-secret": "wrong" }), authEnv()));
});

Deno.test("auth: service-role bearer, or a secret key confirmed by the admin probe", async () => {
  assert(await authorize(new Headers({ Authorization: "Bearer service-jwt" }), authEnv()));
  assert(await authorize(new Headers({ Authorization: "Bearer sb_secret_x" }), authEnv(true)));
  assertFalse(await authorize(new Headers({ Authorization: "Bearer user-jwt" }), authEnv(false)));
  assertFalse(await authorize(new Headers({ Authorization: "Bearer sb_publishable_x" }), authEnv(true)));
  assertFalse(await authorize(new Headers(), authEnv(true)));
});

Deno.test("auth: no secret configured never matches an empty header", async () => {
  const env = {
    webhookSecret: undefined,
    serviceRoleKey: undefined,
    isServiceKey: () => Promise.reject(new Error("x")),
  };
  assertFalse(await authorize(new Headers({ "x-push-secret": "" }), env));
  assertFalse(await authorize(new Headers({ Authorization: "Bearer x" }), env));
});

Deno.test("handle: unauthorized -> 401 and nothing sent", async () => {
  const f = fake({ rows: [priceRow(1)] });
  const r = await handle(false, { notification_ids: [1] }, f.deps);
  assertEquals(r.status, 401);
  assertEquals(f.sent.length, 0);
});

// ------------------------------------------------------------------ input
Deno.test("input: ids batch, webhook payload, bad input", () => {
  assertEquals(parseInput({ notification_ids: [3, 3, 4] }), [3, 4]);
  assertEquals(parseInput({ type: "INSERT", table: "notifications", record: { id: 9 } }), [9]);
  assertThrows(() => parseInput({ notification_ids: [-1] }), BadInput);
  assertThrows(() => parseInput({ type: "UPDATE", table: "notifications", record: { id: 9 } }), BadInput);
  assertThrows(() => parseInput({ notification_ids: Array.from({ length: 501 }, (_, i) => i + 1) }), BadInput);
  assertThrows(() => parseInput(null), BadInput);
});

Deno.test("handle: bad input -> 400", async () => {
  const r = await handle(true, { nope: 1 }, fake({}).deps);
  assertEquals(r.status, 400);
});

// ------------------------------------------------------------------ prefs / quiet hours
Deno.test("prefs off -> stored in inbox, no push", async () => {
  const f = fake({ rows: [priceRow(1), poolRow(2)], prefs: { [A]: { price_alerts: false, pooling: false } } });
  const out = await deliver([1, 2], f.deps);
  assertEquals(out.map((o) => o.status), ["inbox_only", "inbox_only"]);
  assertEquals(f.sent.length, 0);
  assert(f.saved.every((s) => s.title.length > 0), "text still composed for the inbox");
});

Deno.test("digest / forecast are off by default (opt-in)", async () => {
  const f = fake({
    rows: [
      { id: 1, user_id: A, type: "digest", push_status: "pending", data: { items: [] } },
      { id: 2, user_id: A, type: "forecast", push_status: "pending", data: {} },
    ],
  });
  assertEquals((await deliver([1, 2], f.deps)).map((o) => o.status), ["inbox_only", "inbox_only"]);
});

Deno.test("daily-job 'inbox_only' rows (over the cap) get text but no push", async () => {
  const f = fake({
    rows: [{ id: 5, user_id: A, type: "price_summary", push_status: "inbox_only", data: { count: 3 } }],
  });
  const out = await deliver([5], f.deps);
  assertEquals(out[0].status, "inbox_only");
  assertEquals(f.sent.length, 0);
  assertStringIncludes(f.saved[0].body, "3");
});

Deno.test("quiet hours: price/forecast/digest held, pooling and payments still push", async () => {
  const f = fake({
    now: NIGHT,
    prefs: { [A]: { forecast_alerts: true, best_mandi_digest: true } },
    rows: [
      priceRow(1),
      poolRow(2),
      {
        id: 3,
        user_id: A,
        type: "payment_due",
        push_status: "pending",
        data: { amount_due: 5000, crop: "cotton", due_date: "2026-12-08" },
      },
      { id: 4, user_id: A, type: "forecast", push_status: "pending", data: {} },
      { id: 5, user_id: A, type: "digest", push_status: "pending", data: { items: [] } },
    ],
  });
  const out = await deliver([1, 2, 3, 4, 5], f.deps);
  assertEquals(out.map((o) => o.status), ["quiet", "sent", "sent", "quiet", "quiet"]);
  assertEquals(f.sent.map((m) => m.channel), ["pooling", "payments"]);
});

Deno.test("quiet hours window maths", () => {
  assertEquals(istMinutes(DAY), 600);
  assertEquals(istMinutes(NIGHT), 1350);
  assert(inQuietHours(22 * 60, "21:00:00", "07:00:00"));
  assert(inQuietHours(6 * 60 + 59, "21:00", "07:00"));
  assertFalse(inQuietHours(7 * 60, "21:00", "07:00"));
  assertFalse(inQuietHours(12 * 60, "21:00", "07:00"));
  assert(inQuietHours(13 * 60, "12:00", "14:00"));
  assertFalse(inQuietHours(14 * 60, "12:00", "14:00"));
  assertFalse(inQuietHours(3 * 60, "09:00", "09:00"), "start == end -> off");
});

Deno.test("custom quiet hours set to 'now' hold a price push during the day", async () => {
  const f = fake({ rows: [priceRow(1)], prefs: { [A]: { quiet_start: "09:30:00", quiet_end: "10:30:00" } } });
  assertEquals((await deliver([1], f.deps))[0].status, "quiet");
});

// ------------------------------------------------------------------ language
Deno.test("language: te profile gets Telugu, en profile English", async () => {
  const f = fake({ rows: [priceRow(1, A), priceRow(2, B)] });
  await deliver([1, 2], f.deps);
  const te = f.saved.find((s) => s.id === 1)!, en = f.saved.find((s) => s.id === 2)!;
  assertStringIncludes(te.title, "ఎండు మిర్చి");
  assertStringIncludes(te.body, "₹27,000");
  assertStringIncludes(en.title, "Red chilli price alert");
  assertStringIncludes(en.body, "above your ₹26,500");
  assertEquals(f.sent.find((m) => m.token === "tok-a")!.title, te.title);
});

Deno.test("language: missing profile language falls back to Telugu", async () => {
  const f = fake({ rows: [poolRow(1, A)], langs: {} });
  await deliver([1], f.deps);
  assertStringIncludes(f.saved[0].title, "పూలింగ్");
});

Deno.test("every type has en + te text, forecast says may/estimate", () => {
  const types = [
    "price_alert",
    "price_summary",
    "digest",
    "forecast",
    "payment_due",
    "payment_overdue",
    "trip_request",
    "request_accepted",
    "request_rejected",
    "trip_cancelled",
    "mandi_busy",
  ];
  const d = {
    unload_wait_min: 135,
    vehicles_waiting: 40,
    crop: "cotton",
    mandi_name: "Adoni",
    price: 7000,
    threshold: 7200,
    rule_type: "price_below",
    count: 2,
    items: [{
      crop: "cotton",
      best: { mandi_id: 1, name: "Adoni", price: 7100, km: 40 },
      nearest: { mandi_id: 2, name: "Kurnool", price: 7000, km: 10 },
    }],
    horizon_days: 5,
    low: 7100,
    high: 7600,
    last_price: 7000,
    amount_due: 50000,
    due_date: "2026-12-08",
    days_overdue: 4,
    trader_name: "Sri Rama Traders",
    requester_name: "Ravi",
    owner_name: "Sita",
    quantity_q: 12.5,
    travel_date: "2026-12-09",
  };
  for (const t of types) {
    const en = compose(t, d, "en"), te = compose(t, d, "te");
    assert(en.title && en.body && te.title && te.body, t);
    assert(en.title !== te.title, `${t} title translated`);
    assertFalse(/undefined|NaN/.test(en.body + te.body), `${t} has no undefined`);
  }
  const fe = compose("forecast", d, "en");
  assertStringIncludes(fe.title, "may");
  assertStringIncludes(fe.body, "estimate");
  assertStringIncludes(compose("forecast", d, "te").body, "అంచనా");
  assertStringIncludes(
    compose("price_alert", { ...d, rule_type: "price_change_pct", change_pct: -6.25, prev_price: 7467 }, "en").body,
    "down 6.3%",
  );
  assertStringIncludes(compose("trip_request", d, "en").body, "12.5 q to Adoni on 9 Dec");
  assertStringIncludes(compose("trip_request", d, "te").body, "9 డిసెం");
});

Deno.test("money and dates are formatted the Indian way", () => {
  assertEquals(inr(125000), "₹1,25,000");
  assertEquals(inr(999), "₹999");
  assertEquals(inr(26500.4), "₹26,500");
  assertEquals(shortDate("2026-01-31", "en"), "31 Jan");
});

// ------------------------------------------------------------------ tokens / FCM errors
Deno.test("no token -> no_token, inbox only", async () => {
  const f = fake({ rows: [priceRow(1)], tokens: [] });
  assertEquals((await deliver([1], f.deps))[0].status, "no_token");
});

Deno.test("dead token (UNREGISTERED) is removed; another phone still gets it", async () => {
  const f = fake({
    rows: [priceRow(1), priceRow(2, A, { data: { ...priceRow(2).data } })],
    tokens: [{ user_id: A, token: "old-phone" }, { user_id: A, token: "new-phone" }],
    fcm: (m) => m.token === "old-phone" ? { ok: false, dead: true, code: "UNREGISTERED" } : { ok: true },
  });
  const out = await deliver([1, 2], f.deps);
  assertEquals(out.map((o) => o.status), ["sent", "sent"]);
  assertEquals(f.deleted, ["old-phone"]);
  assertEquals(f.sent.filter((m) => m.token === "old-phone").length, 1, "dead token not retried");
});

Deno.test("only token dead -> no_token; transient error -> failed (token kept)", async () => {
  const dead = fake({ rows: [priceRow(1)], fcm: () => ({ ok: false, dead: true, code: "UNREGISTERED" }) });
  assertEquals((await deliver([1], dead.deps))[0].status, "no_token");
  assertEquals(dead.deleted, ["tok-a"]);
  const busy = fake({ rows: [priceRow(1)], fcm: () => ({ ok: false, dead: false, code: "UNAVAILABLE" }) });
  assertEquals((await deliver([1], busy.deps))[0].status, "failed");
  assertEquals(busy.deleted, []);
});

Deno.test("send throwing (e.g. OAuth down) -> failed, other rows continue", async () => {
  let n = 0;
  const f = fake({
    rows: [priceRow(1), poolRow(2)],
    fcm: () => {
      if (n++ === 0) throw new Error("oauth_http_500");
      return { ok: true };
    },
  });
  assertEquals((await deliver([1, 2], f.deps)).map((o) => o.status), ["failed", "sent"]);
});

Deno.test("already processed rows are skipped (no double push)", async () => {
  const f = fake({ rows: [priceRow(1, A, { push_status: "sent" }), priceRow(2)] });
  const out = await deliver([1, 2, 99], f.deps);
  assertEquals(out.find((o) => o.id === 1)!.status, "skipped");
  assertEquals(out.find((o) => o.id === 99)!.status, "skipped");
  assertEquals(f.sent.length, 1);
  const again = await deliver([2], f.deps);
  assertEquals(again[0].status, "skipped");
});

Deno.test("push carries route + ids as strings and the right channel", async () => {
  const f = fake({ rows: [priceRow(1)] });
  await deliver([1], f.deps);
  const m = f.sent[0];
  assertEquals(m.channel, "price_alerts");
  assertEquals(m.data, {
    notification_id: "1",
    type: "price_alert",
    route: "/mandis/mandi/7",
    mandi_id: "7",
    crop: "red_chilli",
    variety: "Teja",
  });
  assertEquals(categoryOf("trip_cancelled"), "pooling");
  assertEquals(channelOf("digest"), "forecast_digest");
  assertEquals(channelOf("payment_overdue"), "payments");
  assertEquals(categoryOf("mandi_busy"), "mandi_busy");
  assertEquals(channelOf("mandi_busy"), "mandi_status");
});

Deno.test("mandi_busy text en + te", () => {
  const d = { mandi_name: "Guntur", unload_wait_min: 135, vehicles_waiting: 40, travel_date: "2026-12-08" };
  assertEquals(compose("mandi_busy", d, "en"), {
    title: "Guntur is busy",
    body: "About 2 h 15 min unloading wait now (~40 vehicles). Your trip is on 8 Dec. Based on farmers' reports.",
  });
  assertEquals(compose("mandi_busy", d, "te"), {
    title: "Guntur మండీలో రద్దీ",
    body: "ఇప్పుడు దించడానికి సుమారు 2 గం 15 ని వేచి ఉండాలి (~40 వాహనాలు). మీ ట్రిప్ 8 డిసెంన. రైతుల నివేదికల ఆధారంగా.",
  });
  const noVehicles = compose("mandi_busy", { ...d, unload_wait_min: 120, vehicles_waiting: null }, "en");
  assertEquals(noVehicles.body, "About 2 h unloading wait now. Your trip is on 8 Dec. Based on farmers' reports.");
  assertEquals(waitText(45, "en"), "45 min");
  assertEquals(waitText(60, "te"), "1 గం");
});

Deno.test("mandi_busy: own pref switch, held in quiet hours", async () => {
  const busy = (id: number) =>
    priceRow(id, A, {
      type: "mandi_busy",
      data: { route: "/mandis/mandi/7", mandi_id: 7, mandi_name: "Guntur", unload_wait_min: 150, trip_id: 3 },
    });
  const off = fake({ rows: [busy(1)], prefs: { [A]: { mandi_busy: false } } });
  await deliver([1], off.deps);
  assertEquals(off.sent.length, 0);
  assertEquals(off.saved[0].status, "inbox_only");

  const night = fake({ rows: [busy(2)], now: NIGHT });
  await deliver([2], night.deps);
  assertEquals(night.sent.length, 0);
  assertEquals(night.saved[0].status, "quiet");

  const on = fake({ rows: [busy(3)] });
  await deliver([3], on.deps);
  assertEquals(on.sent[0].channel, "mandi_status");
  assertEquals(on.sent[0].data.route, "/mandis/mandi/7");
  assertEquals(on.sent[0].data.trip_id, "3");
  assertEquals(on.saved[0].title, "Guntur మండీలో రద్దీ");
  assert(quietApplies("mandi_busy"));
});

Deno.test("classifyFcmError", () => {
  const fcmErr = (status: string, code?: string) => ({
    error: {
      status,
      details: code ? [{ "@type": "type.googleapis.com/google.firebase.fcm.v1.FcmError", errorCode: code }] : [],
    },
  });
  assertEquals(classifyFcmError(404, fcmErr("NOT_FOUND", "UNREGISTERED")), {
    ok: false,
    dead: true,
    code: "UNREGISTERED",
  });
  assertEquals(classifyFcmError(403, fcmErr("PERMISSION_DENIED", "SENDER_ID_MISMATCH")).dead, true);
  assertEquals(classifyFcmError(400, fcmErr("INVALID_ARGUMENT", "INVALID_ARGUMENT")).dead, false);
  assertEquals(classifyFcmError(429, fcmErr("RESOURCE_EXHAUSTED", "QUOTA_EXCEEDED")), {
    ok: false,
    dead: false,
    code: "QUOTA_EXCEEDED",
  });
  assertEquals(classifyFcmError(503, null), { ok: false, dead: false, code: "http_503" });
});

// ------------------------------------------------------------------ FCM v1 client with a mocked Google
async function testServiceAccount(): Promise<ServiceAccount> {
  const kp = await crypto.subtle.generateKey(
    { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" },
    true,
    ["sign", "verify"],
  );
  const der = new Uint8Array(await crypto.subtle.exportKey("pkcs8", kp.privateKey));
  const pem = `-----BEGIN PRIVATE KEY-----\n${btoa(String.fromCharCode(...der))}\n-----END PRIVATE KEY-----\n`;
  return { project_id: "mm-test", client_email: "push@mm-test.iam.gserviceaccount.com", private_key: pem };
}

Deno.test("parseServiceAccount: raw JSON or base64; missing fields refused", async () => {
  const sa = await testServiceAccount();
  assertEquals(parseServiceAccount(JSON.stringify(sa)).project_id, "mm-test");
  assertEquals(parseServiceAccount(btoa(JSON.stringify(sa))).client_email, sa.client_email);
  assertThrows(() => parseServiceAccount(""));
  assertThrows(() => parseServiceAccount(JSON.stringify({ project_id: "x" })));
});

Deno.test("parseServiceAccount: PowerShell-style base64 of the downloaded file", async () => {
  const sa = await testServiceAccount();
  // the Firebase download is pretty-printed JSON; ReadAllBytes + ToBase64String encodes it as-is
  const file = JSON.stringify(sa, null, 2) + "\n";
  const b64 = btoa(file);
  assertEquals(parseServiceAccount(b64).private_key, sa.private_key, "private key newlines survive");
  assertEquals(parseServiceAccount(`  ${b64}\r\n`).project_id, "mm-test", "surrounding whitespace");
  assertEquals(parseServiceAccount(b64.replace(/(.{76})/g, "$1\n")).project_id, "mm-test", "wrapped lines");
  assertEquals(parseServiceAccount(b64.replace(/=+$/, "")).project_id, "mm-test", "no padding");
  const urlSafe = b64.replace(/\+/g, "-").replace(/\//g, "_");
  assertEquals(parseServiceAccount(urlSafe).project_id, "mm-test", "base64url");
  const bom = btoa("\xEF\xBB\xBF" + file); // UTF-8 BOM bytes before the JSON
  assertEquals(parseServiceAccount(bom).project_id, "mm-test", "BOM in the file");
  assertEquals(parseServiceAccount("﻿" + file).project_id, "mm-test", "plain JSON with BOM");
});

Deno.test("parseServiceAccount: bad values fail clearly without echoing the secret", () => {
  const secretish = "not-base64-or-json!!!";
  for (const bad of [secretish, btoa("not json at all"), btoa(JSON.stringify({ client_email: "a" }))]) {
    const e = assertThrows(() => parseServiceAccount(bad));
    assertStringIncludes((e as Error).message, "FCM_SERVICE_ACCOUNT");
    assertFalse((e as Error).message.includes(bad), "message must not contain the value");
  }
});

Deno.test("a key parsed from base64 signs a working OAuth assertion", async () => {
  const sa = parseServiceAccount(btoa(JSON.stringify(await testServiceAccount(), null, 2)));
  let assertion = "";
  const fakeFetch = ((url: string, init: RequestInit) => {
    if (url.includes("oauth2")) {
      assertion = new URLSearchParams(String(init.body)).get("assertion")!;
      return Promise.resolve(new Response(JSON.stringify({ access_token: "a", expires_in: 3600 })));
    }
    return Promise.resolve(new Response("{}"));
  }) as typeof fetch;
  assertEquals(await fcmSender(fakeFetch, sa)({ token: "t", title: "", body: "", channel: "pooling", data: {} }), {
    ok: true,
  });
  assertEquals(assertion.split(".").length, 3);
});

Deno.test("fcmSender: OAuth once, v1 message shape, error mapping", async () => {
  const sa = await testServiceAccount();
  const calls: { url: string; init: RequestInit }[] = [];
  let sendStatus = 200;
  const fakeFetch = ((url: string, init: RequestInit) => {
    calls.push({ url, init });
    if (url.includes("oauth2")) {
      return Promise.resolve(new Response(JSON.stringify({ access_token: "ya29.fake", expires_in: 3600 })));
    }
    if (sendStatus === 200) {
      return Promise.resolve(new Response(JSON.stringify({ name: "projects/mm-test/messages/1" })));
    }
    return Promise.resolve(
      new Response(
        JSON.stringify({
          error: { status: "NOT_FOUND", details: [{ errorCode: "UNREGISTERED" }] },
        }),
        { status: 404 },
      ),
    );
  }) as typeof fetch;
  const send = fcmSender(fakeFetch, sa, () => 1_800_000_000_000);
  const msg: PushMessage = {
    token: "tok",
    title: "T",
    body: "B",
    channel: "pooling",
    data: { notification_id: "5", type: "trip_request" },
  };

  assertEquals(await send(msg), { ok: true });
  assertEquals(await send(msg), { ok: true });
  assertEquals(calls.filter((c) => c.url.includes("oauth2")).length, 1, "token cached");
  const oauthBody = String(calls[0].init.body);
  assertStringIncludes(oauthBody, "grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer");
  const assertion = new URLSearchParams(oauthBody).get("assertion")!;
  assertEquals(assertion.split(".").length, 3);
  const claims = JSON.parse(atob(assertion.split(".")[1].replace(/-/g, "+").replace(/_/g, "/")));
  assertEquals(claims.scope, "https://www.googleapis.com/auth/firebase.messaging");
  assertEquals(calls[1].url, "https://fcm.googleapis.com/v1/projects/mm-test/messages:send");
  assertEquals((calls[1].init.headers as Record<string, string>).Authorization, "Bearer ya29.fake");
  const body = JSON.parse(String(calls[1].init.body));
  assertEquals(body, fcmBody(msg));
  assertEquals(body.message.android.notification.channel_id, "pooling");

  sendStatus = 404;
  assertEquals(await send(msg), { ok: false, dead: true, code: "UNREGISTERED" });
});

Deno.test("fcmSender: OAuth failure throws (caller marks failed)", async () => {
  const sa = await testServiceAccount();
  const fakeFetch = (() => Promise.resolve(new Response("{}", { status: 400 }))) as unknown as typeof fetch;
  const send = fcmSender(fakeFetch, sa);
  await assertRejects(
    () => send({ token: "t", title: "", body: "", channel: "pooling", data: {} }),
    Error,
    "oauth_http_400",
  );
});

Deno.test("fcmSender: network error -> not dead", async () => {
  const sa = await testServiceAccount();
  const fakeFetch =
    ((url: string) =>
      url.includes("oauth2")
        ? Promise.resolve(new Response(JSON.stringify({ access_token: "a", expires_in: 3600 })))
        : Promise.reject(new TypeError("connection reset"))) as unknown as typeof fetch;
  const r = await fcmSender(fakeFetch, sa)({ token: "t", title: "", body: "", channel: "pooling", data: {} });
  assertEquals(r, { ok: false, dead: false, code: "network_error" });
});
