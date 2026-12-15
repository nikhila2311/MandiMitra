"""Daily alerts (after ml/predict.py): price rules, best-mandi digest, forecast alerts,
payment reminders -> notifications rows -> send-push Edge Function (FCM).

  python data_pipeline/src/alerts_daily.py            # today (India date)
  python data_pipeline/src/alerts_daily.py --dry-run  # counts only, no writes, no pushes

Idempotent: every row has a dedupe key (user, rule/sale/crop, date) that is unique per
user in the DB, so a re-run inserts nothing new and pushes nothing twice (send-push only
handles rows still 'pending'). Texts are composed by send-push in the profile language;
rows here carry only type + data. Logs counts only - never names, tokens or keys.
"""
import argparse
import logging
import math
import sys
from collections import defaultdict
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta, timezone
from urllib.parse import quote

log = logging.getLogger("alerts_daily")

IST = timezone(timedelta(hours=5, minutes=30))
FRESH_DAYS = 1            # a rule fires on a report from today or yesterday
CHANGE_LOOKBACK_DAYS = 30  # "previous report" must be at most this old
HISTORY_DAYS = 35
DIGEST_RADIUS_KM = 100
FORECAST_RADIUS_KM = 100
ROAD_FACTOR = 1.3          # straight line -> road (same as road-distances estimate)
TRANSPORT_RS_PER_Q_KM = 1.0  # rough: tractor ~35 Rs/km for ~40 q (placeholder, see 006)
DAILY_PUSH_CAP = 5         # price + forecast pushes per user per day
CAPPED_TYPES = ("price_alert", "forecast")
OVERDUE_EVERY_DAYS = 3
SEND_BATCH = 100
LOW_FLOOR_FACTOR = 0.97    # app forecast_logic.kLowFloorFactor

# app forecast_logic.dart kDefaultStoragePerQDay / kDefaultSpoilagePctPerDay
STORAGE_PER_Q_DAY = {"tomato": 5, "onion": 3, "red_chilli": 3, "cotton": 2, "paddy": 2, "groundnut": 2}
SPOILAGE_PCT_PER_DAY = {"tomato": 3.0, "onion": 0.5, "red_chilli": 0.1, "cotton": 0.05, "paddy": 0.05,
                        "groundnut": 0.1}


def ist_today() -> date:
    return datetime.now(IST).date()


def haversine_km(lat1, lng1, lat2, lng2) -> float:
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = math.radians(lat2 - lat1), math.radians(lng2 - lng1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * 6371 * math.asin(min(1.0, math.sqrt(a)))


def verified(m: dict | None) -> bool:
    return bool(m) and m.get("geocode_status") in ("ok", "manual") \
        and m.get("lat") is not None and m.get("lng") is not None


def distance_km(profile: dict, m: dict) -> float | None:
    """Only verified mandi locations and a profile with a location get a distance."""
    if not verified(m) or profile.get("lat") is None or profile.get("lng") is None:
        return None
    return haversine_km(profile["lat"], profile["lng"], m["lat"], m["lng"])


def mandi_route(mandi_id: int, crop: str, variety: str | None) -> str:
    r = f"/mandis/mandi/{mandi_id}?crop={quote(crop)}"
    return r + (f"&variety={quote(variety)}" if variety else "")


# ------------------------------------------------------------------ prices
def build_series(price_rows: list[dict], crop_names: dict[int, str]) -> dict[tuple, list[tuple]]:
    """(mandi_id, crop, variety) -> [(date, modal)] ascending; modal = mean over grades."""
    acc: dict[tuple, list[float]] = defaultdict(list)
    for r in price_rows:
        crop = crop_names.get(r["crop_id"])
        if crop is None or r.get("modal_price") is None:
            continue
        d = r["arrival_date"] if isinstance(r["arrival_date"], date) else date.fromisoformat(r["arrival_date"])
        acc[(r["mandi_id"], crop, r["variety"], d)].append(float(r["modal_price"]))
    series: dict[tuple, list[tuple]] = defaultdict(list)
    for (mid, crop, var, d), vals in acc.items():
        series[(mid, crop, var)].append((d, round(sum(vals) / len(vals), 2)))
    for pts in series.values():
        pts.sort()
    return dict(series)


def latest_fresh(points: list[tuple], today: date) -> tuple | None:
    """Most recent (date, modal) not older than FRESH_DAYS and not in the future."""
    for d, v in reversed(points):
        if d <= today:
            return (d, v) if (today - d).days <= FRESH_DAYS else None
    return None


def previous_report(points: list[tuple], before: date) -> tuple | None:
    for d, v in reversed(points):
        if d < before:
            return (d, v) if (before - d).days <= CHANGE_LOOKBACK_DAYS else None
    return None


# ------------------------------------------------------------------ rules
def rule_candidates(rule: dict, profile: dict, series: dict, mandis: dict[int, dict]):
    """Series keys the rule watches: its mandi, or verified mandis within radius_km."""
    for key in series:
        mid, crop, var = key
        if crop != rule["crop"] or (rule.get("variety") and var != rule["variety"]):
            continue
        if rule.get("mandi_id") is not None:
            if mid == rule["mandi_id"]:
                yield key, None
            continue
        km = distance_km(profile, mandis.get(mid))
        if km is not None and km <= rule["radius_km"]:
            yield key, km


def evaluate_rule(rule: dict, profile: dict, series: dict, mandis: dict, today: date) -> dict | None:
    """Notification row for this rule today, or None. Thresholds are inclusive:
    'price_above' fires at price >= threshold, 'price_below' at price <= threshold,
    'price_change_pct' at |change vs the previous report at that mandi| >= threshold."""
    hits = []
    for key, km in rule_candidates(rule, profile, series, mandis):
        last = latest_fresh(series[key], today)
        if last is None:
            continue
        d, price = last
        t = float(rule["threshold"])
        if rule["type"] == "price_above" and price >= t:
            hits.append({"key": key, "date": d, "price": price, "km": km, "score": price})
        elif rule["type"] == "price_below" and price <= t:
            hits.append({"key": key, "date": d, "price": price, "km": km, "score": -price})
        elif rule["type"] == "price_change_pct":
            prev = previous_report(series[key], d)
            if prev is None or prev[1] <= 0:
                continue
            chg = (price - prev[1]) / prev[1] * 100
            if abs(chg) >= t:
                hits.append({"key": key, "date": d, "price": price, "km": km, "score": abs(chg),
                             "prev": prev[1], "change": round(chg, 2)})
    if not hits:
        return None
    best = max(hits, key=lambda h: (h["score"], -(h["km"] or 0)))
    mid, crop, var = best["key"]
    data = {
        "route": mandi_route(mid, crop, var), "mandi_id": mid,
        "mandi_name": mandis.get(mid, {}).get("name", ""), "crop": crop, "variety": var,
        "price": best["price"], "threshold": float(rule["threshold"]), "rule_type": rule["type"],
        "rule_id": str(rule["id"]), "arrival_date": best["date"].isoformat(),
        "matches": len({h["key"][0] for h in hits}),
    }
    if "change" in best:
        data.update(change_pct=best["change"], prev_price=best["prev"])
    # one alert per rule per reported day (a fresh report tomorrow can fire again)
    return {"user_id": rule["user_id"], "type": "price_alert", "data": data,
            "dedupe_key": f"rule:{rule['id']}:{best['date'].isoformat()}"}


# ------------------------------------------------------------------ digest
def net_ish(price: float, km: float) -> float:
    return price - km * ROAD_FACTOR * TRANSPORT_RS_PER_Q_KM


def digest_for(profile: dict, series: dict, mandis: dict, today: date) -> dict | None:
    """Best net-ish price within 100 km vs the nearest mandi, per profile crop (and
    remembered variety; any variety = the best-paying one at each mandi)."""
    varieties = profile.get("crop_varieties") or {}
    items = []
    for crop in profile.get("crops") or []:
        want = varieties.get(crop)
        per_mandi: dict[int, dict] = {}
        for (mid, c, var), pts in series.items():
            if c != crop or (want and var != want):
                continue
            km = distance_km(profile, mandis.get(mid))
            last = latest_fresh(pts, today)
            if km is None or km > DIGEST_RADIUS_KM or last is None:
                continue
            cur = per_mandi.get(mid)
            if cur is None or last[1] > cur["price"]:
                per_mandi[mid] = {"mandi_id": mid, "name": mandis[mid]["name"], "price": last[1],
                                  "km": round(km, 1), "variety": var}
        if not per_mandi:
            continue
        opts = list(per_mandi.values())
        best = max(opts, key=lambda o: (net_ish(o["price"], o["km"]), -o["km"]))
        nearest = min(opts, key=lambda o: (o["km"], -o["price"]))
        items.append({"crop": crop, "variety": want, "best": best, "nearest": nearest})
    if not items:
        return None
    b = items[0]["best"]
    return {"user_id": profile["id"], "type": "digest",
            "data": {"route": mandi_route(b["mandi_id"], items[0]["crop"], items[0]["variety"] or b["variety"]),
                     "mandi_id": b["mandi_id"], "crop": items[0]["crop"],
                     "variety": items[0]["variety"] or b["variety"], "items": items},
            "dedupe_key": f"digest:{today.isoformat()}"}


# ------------------------------------------------------------------ forecast
def holding_per_q(crop: str, today_price: float, days: int) -> float:
    return days * (STORAGE_PER_Q_DAY.get(crop, 2) + today_price * SPOILAGE_PCT_PER_DAY.get(crop, 0.1) / 100)


def waiting_may_help(f: dict) -> float | None:
    """Per-quintal gain if the app would say "Waiting may help" (direction tier only,
    default holding costs, 'need money now' off) - else None."""
    if f.get("tier") != "direction":
        return None
    last, mid, low = float(f["last_price"]), float(f["mid"]), float(f["low"])
    gain = (mid - last) - holding_per_q(f["crop"], last, int(f["horizon_days"]))
    return gain if gain > 0 and low >= last * LOW_FLOOR_FACTOR else None


def forecast_alerts_for(profile: dict, forecasts: list[dict], mandis: dict, today: date) -> list[dict]:
    varieties = profile.get("crop_varieties") or {}
    out = []
    for crop in profile.get("crops") or []:
        want = varieties.get(crop)
        best = None
        for f in forecasts:
            if f["crop"] != crop or (want and f["variety"] != want):
                continue
            if str(f["made_on"]) != today.isoformat():
                continue
            km = distance_km(profile, mandis.get(f["mandi_id"]))
            if km is None or km > FORECAST_RADIUS_KM:
                continue
            g = waiting_may_help(f)
            if g is not None and (best is None or g > best[0]):
                best = (g, f, km)
        if best is None:
            continue
        g, f, km = best
        out.append({"user_id": profile["id"], "type": "forecast", "data": {
            "route": mandi_route(f["mandi_id"], crop, f["variety"]) + "&forecast=1",
            "mandi_id": f["mandi_id"], "mandi_name": mandis[f["mandi_id"]]["name"], "crop": crop,
            "variety": f["variety"], "horizon_days": int(f["horizon_days"]), "low": float(f["low"]),
            "high": float(f["high"]), "last_price": float(f["last_price"]), "gain_per_q": round(g, 2),
            "km": round(km, 1), "estimate": True},
            "dedupe_key": f"forecast:{crop}:{today.isoformat()}"})
    return out


# ------------------------------------------------------------------ payments
def amount_due(s: dict) -> float | None:
    paid = float(s.get("amount_paid") or 0)
    if s.get("net_received") is not None:
        return round(float(s["net_received"]) - paid, 2)
    if s.get("final_price") is not None and s.get("quantity_q") is not None:
        return round(float(s["final_price"]) * float(s["quantity_q"]) - paid, 2)
    return None


def payment_reminders(sales: list[dict], today: date, last_overdue: dict[str, date]) -> list[dict]:
    """Due tomorrow -> one reminder. Overdue -> at most one reminder every 3 days
    (last_overdue: sale id -> date of the last overdue reminder)."""
    out = []
    for s in sales:
        if s.get("stage") != "sold" or s.get("payment_status") == "paid" or not s.get("due_date"):
            continue
        due = s["due_date"] if isinstance(s["due_date"], date) else date.fromisoformat(s["due_date"])
        data = {"route": f"/sales?sale={s['id']}", "sale_id": str(s["id"]), "crop": s["crop"],
                "trader_name": s.get("trader_name"), "amount_due": amount_due(s), "due_date": due.isoformat()}
        if due == today + timedelta(days=1):
            out.append({"user_id": s["user_id"], "type": "payment_due", "data": data,
                        "dedupe_key": f"pay_due:{s['id']}:{due.isoformat()}"})
        elif due < today:
            last = last_overdue.get(str(s["id"]))
            if last is not None and (today - last).days < OVERDUE_EVERY_DAYS:
                continue
            data["days_overdue"] = (today - due).days
            out.append({"user_id": s["user_id"], "type": "payment_overdue", "data": data,
                        "dedupe_key": f"pay_overdue:{s['id']}:{today.isoformat()}"})
    return out


# ------------------------------------------------------------------ dedupe + cap
def plan_rows(candidates: list[dict], existing_keys: dict[str, set], capped_today: dict[str, int],
              today: date, cap: int = DAILY_PUSH_CAP) -> list[dict]:
    """Drop candidates whose dedupe key exists; keep at most `cap` price/forecast pushes
    per user per day (counting today's earlier runs); fold the rest into one inbox-only
    'price_summary' row. Other types pass through."""
    out = []
    by_user: dict[str, list[dict]] = defaultdict(list)
    for c in candidates:
        if c["dedupe_key"] in existing_keys.get(c["user_id"], set()):
            continue
        by_user[c["user_id"]].append(c)
    for uid, rows in by_user.items():
        seen = set()
        rows = [r for r in rows if not (r["dedupe_key"] in seen or seen.add(r["dedupe_key"]))]
        capped = [r for r in rows if r["type"] in CAPPED_TYPES]
        out += [r for r in rows if r["type"] not in CAPPED_TYPES]
        room = max(0, cap - capped_today.get(uid, 0))
        out += capped[:room]
        rest = capped[room:]
        if rest:
            out.append({"user_id": uid, "type": "price_summary", "push_status": "inbox_only",
                        "dedupe_key": f"price_summary:{today.isoformat()}",
                        "data": {"route": "/alerts/inbox", "count": len(rest),
                                 "items": [{"type": r["type"]} | {k: r["data"].get(k) for k in
                                            ("mandi_id", "mandi_name", "crop", "variety", "price",
                                             "rule_type", "route")} for r in rest]}})
    return out


def build_candidates(*, today: date, rules: list[dict], profiles: dict[str, dict], prefs: dict[str, dict],
                     series: dict, mandis: dict, forecasts: list[dict], sales: list[dict],
                     last_overdue: dict[str, date]) -> list[dict]:
    out = []
    for r in sorted(rules, key=lambda r: (str(r.get("created_at") or ""), str(r["id"]))):
        p = profiles.get(r["user_id"])
        if p is None or not r.get("active", True):
            continue
        row = evaluate_rule(r, p, series, mandis, today)
        if row:
            out.append(row)
    for uid, pr in prefs.items():
        p = profiles.get(uid)
        if p is None:
            continue
        if pr.get("best_mandi_digest"):
            d = digest_for(p, series, mandis, today)
            if d:
                out.append(d)
        if pr.get("forecast_alerts"):
            out += forecast_alerts_for(p, forecasts, mandis, today)
    out += payment_reminders(sales, today, last_overdue)
    return out


# ------------------------------------------------------------------ I/O
def _paged(sb, table: str, cols: str, filters=(), page: int = 1000, key: str = "id") -> list[dict]:
    """Keyset paging on `key`. filters: (method, column, value) e.g. ('gte', 'x', 1)."""
    out, last = [], None
    while True:
        q = sb.table(table).select(cols)
        for m, c, v in filters:
            q = getattr(q, m)(c, v)
        if last is not None:
            q = q.gt(key, last)
        rows = q.order(key).limit(page).execute().data
        out += rows
        if len(rows) < page:
            return out
        last = rows[-1][key]


@dataclass
class Loaded:
    rules: list = field(default_factory=list)
    prefs: dict = field(default_factory=dict)
    profiles: dict = field(default_factory=dict)
    mandis: dict = field(default_factory=dict)
    series: dict = field(default_factory=dict)
    forecasts: list = field(default_factory=list)
    sales: list = field(default_factory=list)
    recent: list = field(default_factory=list)


def load(sb, today: date) -> Loaded:
    L = Loaded()
    L.rules = _paged(sb, "alert_rules", "id,user_id,type,crop,variety,mandi_id,radius_km,threshold,active,created_at",
                     [("eq", "active", True)])
    L.prefs = {p["user_id"]: p for p in _paged(sb, "notification_prefs", "*", key="user_id")}
    tomorrow = today + timedelta(days=1)
    L.sales = _paged(sb, "sales", "id,user_id,crop,stage,payment_status,due_date,net_received,amount_paid,"
                     "final_price,quantity_q,trader_name",
                     [("eq", "stage", "sold"), ("neq", "payment_status", "paid"),
                      ("lte", "due_date", tomorrow.isoformat())])
    users = {r["user_id"] for r in L.rules} | {s["user_id"] for s in L.sales} | {
        u for u, p in L.prefs.items() if p.get("best_mandi_digest") or p.get("forecast_alerts")}
    if not users:
        return L
    ulist = sorted(users)
    for i in range(0, len(ulist), 200):
        for p in _paged(sb, "profiles", "id,lat,lng,language,crops,crop_varieties",
                        [("in_", "id", ulist[i:i + 200])]):
            L.profiles[p["id"]] = p
    L.mandis = {m["id"]: m for m in _paged(sb, "mandis", "id,name,lat,lng,geocode_status")}
    crops = {r["id"]: r["canonical_name"] for r in _paged(sb, "crops", "id,canonical_name")}
    wanted = {r["crop"] for r in L.rules}
    for u, p in L.prefs.items():
        if u in L.profiles and (p.get("best_mandi_digest") or p.get("forecast_alerts")):
            wanted |= set(L.profiles[u].get("crops") or [])
    crop_ids = [i for i, c in crops.items() if c in wanted]
    if crop_ids:
        since = (today - timedelta(days=HISTORY_DAYS)).isoformat()
        rows = _paged(sb, "prices", "id,mandi_id,crop_id,variety,arrival_date,modal_price",
                      [("gte", "arrival_date", since), ("lte", "arrival_date", today.isoformat()),
                       ("in_", "crop_id", crop_ids)])
        L.series = build_series(rows, crops)
    if any(p.get("forecast_alerts") for p in L.prefs.values()):
        L.forecasts = _paged(sb, "forecasts", "id,mandi_id,crop,variety,made_on,horizon_days,low,mid,high,"
                             "last_price,tier", [("eq", "made_on", today.isoformat()), ("eq", "tier", "direction")])
    since7 = (datetime.combine(today - timedelta(days=7), datetime.min.time(), IST)).isoformat()
    for i in range(0, len(ulist), 200):
        L.recent += _paged(sb, "notifications", "id,user_id,type,dedupe_key,created_at,data",
                           [("in_", "user_id", ulist[i:i + 200]), ("gte", "created_at", since7)])
    return L


def history_from_recent(recent: list[dict], today: date):
    """-> existing dedupe keys per user, today's capped-type count per user,
    last overdue reminder date per sale."""
    keys: dict[str, set] = defaultdict(set)
    capped: dict[str, int] = defaultdict(int)
    last_overdue: dict[str, date] = {}
    for n in recent:
        keys[n["user_id"]].add(n["dedupe_key"])
        created = datetime.fromisoformat(str(n["created_at"]).replace("Z", "+00:00")).astimezone(IST).date()
        if n["type"] in CAPPED_TYPES and created == today:
            capped[n["user_id"]] += 1
        if n["type"] == "payment_overdue":
            sid = str((n.get("data") or {}).get("sale_id"))
            if sid not in last_overdue or created > last_overdue[sid]:
                last_overdue[sid] = created
    return keys, capped, last_overdue


def insert_rows(sb, rows: list[dict]) -> int:
    n = 0
    for i in range(0, len(rows), 500):
        chunk = [{"user_id": r["user_id"], "type": r["type"], "data": r["data"], "dedupe_key": r["dedupe_key"],
                  "push_status": r.get("push_status", "pending")} for r in rows[i:i + 500]]
        res = sb.table("notifications").upsert(chunk, on_conflict="user_id,dedupe_key",
                                               ignore_duplicates=True).execute()
        n += len(res.data or [])
    return n


def unsent_ids(sb) -> list[int]:
    """Rows of the last 24 h that send-push hasn't processed (incl. earlier failed
    calls): pending, or inbox_only still without text."""
    since = (datetime.now(timezone.utc) - timedelta(hours=24)).isoformat()
    a = _paged(sb, "notifications", "id", [("eq", "push_status", "pending"), ("gte", "created_at", since)])
    b = _paged(sb, "notifications", "id", [("eq", "push_status", "inbox_only"), ("eq", "title", ""),
                                            ("gte", "created_at", since)])
    return sorted({r["id"] for r in a + b})


def call_send_push(ids: list[int], post, url: str, key: str) -> dict:
    """POST ids to send-push in batches. post = requests.post (injectable)."""
    totals: dict[str, int] = defaultdict(int)
    for i in range(0, len(ids), SEND_BATCH):
        res = post(url, json={"notification_ids": ids[i:i + SEND_BATCH]},
                   headers={"Authorization": f"Bearer {key}", "apikey": key}, timeout=120)
        if res.status_code != 200:
            totals["http_error"] += 1
            log.error("send-push batch %d returned HTTP %s", i // SEND_BATCH, res.status_code)
            continue
        for k, v in (res.json().get("counts") or {}).items():
            totals[k] += v
    return dict(totals)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true", help="no writes, no pushes")
    ap.add_argument("--date", help="India date to evaluate (default today)")
    args = ap.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    import requests

    import db
    from config import env
    sb = db.client()
    run_id = None if args.dry_run else db.start_run(sb, "alerts_daily")
    try:
        today = date.fromisoformat(args.date) if args.date else ist_today()
        L = load(sb, today)
        keys, capped, last_overdue = history_from_recent(L.recent, today)
        cands = build_candidates(today=today, rules=L.rules, profiles=L.profiles, prefs=L.prefs,
                                 series=L.series, mandis=L.mandis, forecasts=L.forecasts, sales=L.sales,
                                 last_overdue=last_overdue)
        rows = plan_rows(cands, keys, capped, today)
        by_type: dict[str, int] = defaultdict(int)
        for r in rows:
            by_type[r["type"]] += 1
        log.info("date=%s rules=%d users=%d candidates=%d new=%d %s", today, len(L.rules), len(L.profiles),
                 len(cands), len(rows), dict(by_type))
        if args.dry_run:
            return 0
        inserted = insert_rows(sb, rows)
        ids = unsent_ids(sb)
        counts = call_send_push(ids, requests.post, env("SUPABASE_URL").rstrip("/") + "/functions/v1/send-push",
                                env("SUPABASE_SERVICE_ROLE_KEY")) if ids else {}
        log.info("inserted=%d to_send=%d push=%s", inserted, len(ids), counts)
        failed = counts.get("http_error", 0) > 0
        db.finish_run(sb, run_id, "failed" if failed else "success", fetched=len(cands), upserted=inserted,
                      error="send-push HTTP error" if failed else None)
        return 1 if failed else 0
    except Exception as e:
        log.error("alerts failed: %s: %s", type(e).__name__, e)
        if run_id is not None:
            db.finish_run(sb, run_id, "failed", error=f"{type(e).__name__}: {e}")
        return 1


if __name__ == "__main__":
    sys.exit(main())
