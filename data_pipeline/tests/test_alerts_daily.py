"""Module 9 daily alerts: rules, digest, forecast alerts, payment reminders, dedupe,
daily cap, idempotent re-run. No network: Supabase and send-push are fakes."""
from datetime import date, datetime, timedelta, timezone

import pytest

import alerts_daily as A

TODAY = date(2026, 12, 7)
D = lambda n: TODAY - timedelta(days=n)  # noqa: E731
U1, U2 = "u1", "u2"
CROPS = {1: "red_chilli", 2: "cotton"}

# village near Guntur
HOME = {"id": U1, "lat": 16.30, "lng": 80.44, "language": "te", "crops": ["red_chilli"],
        "crop_varieties": {"red_chilli": "Teja"}}
MANDIS = {
    10: {"id": 10, "name": "Guntur", "lat": 16.31, "lng": 80.45, "geocode_status": "ok"},          # ~1.5 km
    11: {"id": 11, "name": "Narasaraopet", "lat": 16.23, "lng": 80.05, "geocode_status": "manual"},  # ~42 km
    12: {"id": 12, "name": "Unverified", "lat": 16.30, "lng": 80.44, "geocode_status": "needs_review"},
    13: {"id": 13, "name": "Far", "lat": 17.70, "lng": 83.20, "geocode_status": "ok"},             # ~330 km
    14: {"id": 14, "name": "NoCoords", "lat": None, "lng": None, "geocode_status": "ok"},
}


def P(mandi, crop_id, variety, d, modal, grade="FAQ"):
    return {"mandi_id": mandi, "crop_id": crop_id, "variety": variety, "grade": grade,
            "arrival_date": d.isoformat(), "modal_price": modal}


def series(*rows):
    return A.build_series(list(rows), CROPS)


def rule(**kw):
    r = {"id": "r1", "user_id": U1, "type": "price_above", "crop": "red_chilli", "variety": None,
         "mandi_id": 10, "radius_km": None, "threshold": 27000, "active": True, "created_at": "2026-12-01"}
    r.update(kw)
    return r


# ------------------------------------------------------------------ build_series
def test_series_averages_grades_and_sorts():
    s = series(P(10, 1, "Teja", D(0), 27000, "A"), P(10, 1, "Teja", D(0), 26000, "B"),
               P(10, 1, "Teja", D(2), 25000))
    assert s[(10, "red_chilli", "Teja")] == [(D(2), 25000.0), (D(0), 26500.0)]


# ------------------------------------------------------------------ price rules
@pytest.mark.parametrize("typ,threshold,price,fires", [
    ("price_above", 27000, 27500, True),
    ("price_above", 27000, 27000, True),    # at threshold fires
    ("price_above", 27000, 26999, False),
    ("price_below", 27000, 26500, True),
    ("price_below", 27000, 27000, True),    # at threshold fires
    ("price_below", 27000, 27001, False),
])
def test_above_below_and_at_threshold(typ, threshold, price, fires):
    s = series(P(10, 1, "Teja", D(0), price))
    row = A.evaluate_rule(rule(type=typ, threshold=threshold), HOME, s, MANDIS, TODAY)
    assert (row is not None) == fires
    if fires:
        assert row["type"] == "price_alert" and row["data"]["price"] == price
        assert row["data"]["route"] == "/mandis/mandi/10?crop=red_chilli&variety=Teja"
        assert row["dedupe_key"] == f"rule:r1:{D(0)}"


def test_change_pct_vs_previous_report_at_that_mandi():
    s = series(P(10, 1, "Teja", D(5), 25000), P(10, 1, "Teja", D(0), 26500))   # +6%
    up = A.evaluate_rule(rule(type="price_change_pct", threshold=5), HOME, s, MANDIS, TODAY)
    assert up["data"]["change_pct"] == 6.0 and up["data"]["prev_price"] == 25000
    assert A.evaluate_rule(rule(type="price_change_pct", threshold=6.5), HOME, s, MANDIS, TODAY) is None
    down = series(P(10, 1, "Teja", D(1), 20000), P(10, 1, "Teja", D(0), 18000))  # -10%
    row = A.evaluate_rule(rule(type="price_change_pct", threshold=10), HOME, down, MANDIS, TODAY)
    assert row["data"]["change_pct"] == -10.0


def test_change_pct_needs_a_previous_report():
    s = series(P(10, 1, "Teja", D(0), 26500))
    assert A.evaluate_rule(rule(type="price_change_pct", threshold=1), HOME, s, MANDIS, TODAY) is None
    old = series(P(10, 1, "Teja", D(40), 10000), P(10, 1, "Teja", D(0), 26500))   # too old to compare
    assert A.evaluate_rule(rule(type="price_change_pct", threshold=1), HOME, old, MANDIS, TODAY) is None


def test_variety_match():
    s = series(P(10, 1, "Byadgi", D(0), 30000), P(10, 1, "Teja", D(0), 26000))
    assert A.evaluate_rule(rule(variety="Teja"), HOME, s, MANDIS, TODAY) is None
    row = A.evaluate_rule(rule(variety="Byadgi"), HOME, s, MANDIS, TODAY)
    assert row["data"]["variety"] == "Byadgi"
    any_var = A.evaluate_rule(rule(variety=None), HOME, s, MANDIS, TODAY)
    assert any_var["data"]["variety"] == "Byadgi"


def test_radius_uses_verified_mandis_only():
    s = series(P(11, 1, "Teja", D(0), 28000), P(12, 1, "Teja", D(0), 40000),
               P(13, 1, "Teja", D(0), 50000), P(14, 1, "Teja", D(0), 60000))
    r = rule(mandi_id=None, radius_km=50)
    row = A.evaluate_rule(r, HOME, s, MANDIS, TODAY)
    assert row["data"]["mandi_id"] == 11 and row["data"]["matches"] == 1   # not 12/13/14
    assert A.evaluate_rule(rule(mandi_id=None, radius_km=30), HOME, s, MANDIS, TODAY) is None
    no_home = dict(HOME, lat=None, lng=None)
    assert A.evaluate_rule(r, no_home, s, MANDIS, TODAY) is None


def test_radius_picks_best_of_several_and_counts_matches():
    s = series(P(10, 1, "Teja", D(0), 27500), P(11, 1, "Teja", D(0), 28000))
    row = A.evaluate_rule(rule(mandi_id=None, radius_km=100), HOME, s, MANDIS, TODAY)
    assert row["data"]["mandi_id"] == 11 and row["data"]["matches"] == 2
    low = A.evaluate_rule(rule(type="price_below", threshold=29000, mandi_id=None, radius_km=100),
                          HOME, s, MANDIS, TODAY)
    assert low["data"]["mandi_id"] == 10   # lowest price for "below"


def test_missing_or_stale_price_does_not_fire():
    assert A.evaluate_rule(rule(), HOME, {}, MANDIS, TODAY) is None
    stale = series(P(10, 1, "Teja", D(2), 30000))
    assert A.evaluate_rule(rule(), HOME, stale, MANDIS, TODAY) is None
    yesterday = series(P(10, 1, "Teja", D(1), 30000))
    assert A.evaluate_rule(rule(), HOME, yesterday, MANDIS, TODAY)["data"]["arrival_date"] == D(1).isoformat()


def test_explicit_mandi_needs_no_location():
    s = series(P(12, 1, "Teja", D(0), 30000))
    row = A.evaluate_rule(rule(mandi_id=12), dict(HOME, lat=None, lng=None), s, MANDIS, TODAY)
    assert row["data"]["mandi_id"] == 12


# ------------------------------------------------------------------ digest
def test_digest_best_net_vs_nearest():
    s = series(P(10, 1, "Teja", D(0), 26000), P(11, 1, "Teja", D(0), 27000),
               P(13, 1, "Teja", D(0), 40000), P(12, 1, "Teja", D(0), 50000))
    d = A.digest_for(HOME, s, MANDIS, TODAY)
    item = d["data"]["items"][0]
    assert item["nearest"]["mandi_id"] == 10
    assert item["best"]["mandi_id"] == 11            # 27000 - ~55 transport > 26000 - ~2
    assert d["dedupe_key"] == f"digest:{TODAY}" and d["data"]["route"].startswith("/mandis/mandi/11")


def test_digest_transport_can_make_nearest_best():
    s = series(P(10, 1, "Teja", D(0), 26000), P(11, 1, "Teja", D(0), 26020))
    item = A.digest_for(HOME, s, MANDIS, TODAY)["data"]["items"][0]
    assert item["best"]["mandi_id"] == 10 == item["nearest"]["mandi_id"]


def test_digest_none_without_prices_or_location():
    assert A.digest_for(HOME, {}, MANDIS, TODAY) is None
    s = series(P(10, 1, "Teja", D(0), 26000))
    assert A.digest_for(dict(HOME, lat=None, lng=None), s, MANDIS, TODAY) is None
    assert A.digest_for(dict(HOME, crop_varieties={"red_chilli": "Byadgi"}), s, MANDIS, TODAY) is None


# ------------------------------------------------------------------ forecast alerts
def F(**kw):
    f = {"mandi_id": 10, "crop": "red_chilli", "variety": "Teja", "made_on": TODAY.isoformat(),
         "horizon_days": 5, "low": 26800, "mid": 28000, "high": 29000, "last_price": 27000, "tier": "direction"}
    f.update(kw)
    return f


def test_forecast_alert_only_direction_and_waiting_may_help():
    out = A.forecast_alerts_for(HOME, [F()], MANDIS, TODAY)
    assert len(out) == 1 and out[0]["type"] == "forecast"
    assert out[0]["data"]["estimate"] is True and out[0]["data"]["route"].endswith("&forecast=1")
    assert A.forecast_alerts_for(HOME, [F(tier="range")], MANDIS, TODAY) == []
    # gain <= 0 after holding cost -> "sell now reasonable", no alert
    assert A.forecast_alerts_for(HOME, [F(mid=27050)], MANDIS, TODAY) == []
    # low far below today -> "uncertain", no alert
    assert A.forecast_alerts_for(HOME, [F(low=25000)], MANDIS, TODAY) == []


def test_forecast_alert_radius_variety_date():
    assert A.forecast_alerts_for(HOME, [F(mandi_id=13)], MANDIS, TODAY) == []     # 330 km
    assert A.forecast_alerts_for(HOME, [F(mandi_id=12)], MANDIS, TODAY) == []     # unverified
    assert A.forecast_alerts_for(HOME, [F(variety="Byadgi")], MANDIS, TODAY) == []
    assert A.forecast_alerts_for(HOME, [F(made_on=D(1).isoformat())], MANDIS, TODAY) == []


def test_forecast_alert_picks_largest_gain_one_per_crop():
    out = A.forecast_alerts_for(HOME, [F(), F(mandi_id=11, mid=29000, high=30000, horizon_days=3)], MANDIS, TODAY)
    assert len(out) == 1 and out[0]["data"]["mandi_id"] == 11


def test_waiting_may_help_matches_app_rule():
    # app: gain = (mid - today) - holding; holding chilli = 5 d * (3 + 27000 * 0.1%) = 150
    assert A.waiting_may_help(F(mid=27151)) == pytest.approx(1)
    assert A.waiting_may_help(F(mid=27150)) is None
    assert A.waiting_may_help(F(low=27000 * 0.97)) is not None
    assert A.waiting_may_help(F(low=27000 * 0.97 - 1)) is None


# ------------------------------------------------------------------ payments
def S(**kw):
    s = {"id": "s1", "user_id": U1, "crop": "cotton", "stage": "sold", "payment_status": "pending",
         "due_date": (TODAY + timedelta(days=1)).isoformat(), "net_received": 50000, "amount_paid": 0,
         "trader_name": "Sri Rama"}
    s.update(kw)
    return s


def test_payment_due_tomorrow():
    out = A.payment_reminders([S()], TODAY, {})
    assert [o["type"] for o in out] == ["payment_due"]
    assert out[0]["data"]["amount_due"] == 50000 and out[0]["data"]["route"] == "/sales?sale=s1"
    assert out[0]["dedupe_key"] == f"pay_due:s1:{TODAY + timedelta(days=1)}"
    assert A.payment_reminders([S(payment_status="paid", amount_paid=50000)], TODAY, {}) == []
    assert A.payment_reminders([S(stage="offer")], TODAY, {}) == []
    assert A.payment_reminders([S(due_date=(TODAY + timedelta(days=2)).isoformat())], TODAY, {}) == []
    assert A.payment_reminders([S(due_date=TODAY.isoformat())], TODAY, {}) == []   # due today: no reminder
    partial = A.payment_reminders([S(payment_status="partial", amount_paid=20000)], TODAY, {})
    assert partial[0]["data"]["amount_due"] == 30000


def test_overdue_every_three_days_at_most():
    s = S(due_date=D(5).isoformat())
    first = A.payment_reminders([s], TODAY, {})
    assert first[0]["type"] == "payment_overdue" and first[0]["data"]["days_overdue"] == 5
    assert A.payment_reminders([s], TODAY, {"s1": D(1)}) == []
    assert A.payment_reminders([s], TODAY, {"s1": D(2)}) == []
    assert len(A.payment_reminders([s], TODAY, {"s1": D(3)})) == 1


def test_overdue_cadence_over_ten_days():
    s = S(due_date=D(1).isoformat())
    last, sent = {}, []
    for i in range(10):
        day = TODAY + timedelta(days=i)
        out = A.payment_reminders([s], day, last)
        if out:
            sent.append(i)
            last["s1"] = day
    assert sent == [0, 3, 6, 9]


# ------------------------------------------------------------------ dedupe + cap
def cand(user, typ, key):
    return {"user_id": user, "type": typ, "dedupe_key": key, "data": {"crop": "red_chilli", "price": 1}}


def test_dedupe_drops_existing_and_repeated_keys():
    c = [cand(U1, "price_alert", "k1"), cand(U1, "price_alert", "k1"), cand(U1, "price_alert", "k2")]
    rows = A.plan_rows(c, {U1: {"k2"}}, {}, TODAY)
    assert [r["dedupe_key"] for r in rows] == ["k1"]


def test_daily_cap_and_summary():
    c = [cand(U1, "price_alert", f"k{i}") for i in range(6)] + [cand(U1, "forecast", "f1"),
                                                                 cand(U1, "payment_due", "p1"),
                                                                 cand(U2, "price_alert", "k0")]
    rows = A.plan_rows(c, {}, {}, TODAY)
    u1 = [r for r in rows if r["user_id"] == U1]
    pushed = [r for r in u1 if r["type"] in A.CAPPED_TYPES]
    assert len(pushed) == 5
    summary = [r for r in u1 if r["type"] == "price_summary"]
    assert len(summary) == 1 and summary[0]["data"]["count"] == 2
    assert summary[0]["push_status"] == "inbox_only"
    assert summary[0]["dedupe_key"] == f"price_summary:{TODAY}"
    assert any(r["type"] == "payment_due" for r in u1), "payments are not capped"
    assert len([r for r in rows if r["user_id"] == U2]) == 1


def test_cap_counts_earlier_runs_today():
    c = [cand(U1, "price_alert", f"k{i}") for i in range(3)]
    rows = A.plan_rows(c, {}, {U1: 4}, TODAY)
    assert len([r for r in rows if r["type"] == "price_alert"]) == 1
    assert [r for r in rows if r["type"] == "price_summary"][0]["data"]["count"] == 2


def test_history_from_recent():
    ist_morning = datetime(2026, 12, 7, 1, 0, tzinfo=timezone.utc).isoformat()   # 06:30 IST today
    ist_yday = datetime(2026, 12, 6, 17, 0, tzinfo=timezone.utc).isoformat()     # 22:30 IST yesterday
    keys, capped, last = A.history_from_recent([
        {"user_id": U1, "type": "price_alert", "dedupe_key": "a", "created_at": ist_morning, "data": {}},
        {"user_id": U1, "type": "price_alert", "dedupe_key": "b", "created_at": ist_yday, "data": {}},
        {"user_id": U1, "type": "payment_overdue", "dedupe_key": "c", "created_at": ist_yday,
         "data": {"sale_id": "s1"}},
    ], TODAY)
    assert keys[U1] == {"a", "b", "c"} and capped[U1] == 1 and last == {"s1": D(1)}


# ------------------------------------------------------------------ end to end with a fake DB
class Res:
    def __init__(self, data):
        self.data = data


class Q:
    def __init__(self, db, table):
        self.db, self.table, self.f, self.lim, self.key, self.op, self.payload = db, table, [], None, None, "select", None

    def select(self, cols):
        return self

    def eq(self, c, v):
        self.f.append(lambda r: r.get(c) == v)
        return self

    def neq(self, c, v):
        self.f.append(lambda r: r.get(c) != v)
        return self

    def gte(self, c, v):
        self.f.append(lambda r: r.get(c) is not None and str(r[c]) >= str(v))
        return self

    def lte(self, c, v):
        self.f.append(lambda r: r.get(c) is not None and str(r[c]) <= str(v))
        return self

    def gt(self, c, v):
        self.f.append(lambda r: r.get(c) is not None and r[c] > v)
        return self

    def in_(self, c, vs):
        self.f.append(lambda r: r.get(c) in vs)
        return self

    def order(self, k):
        self.key = k
        return self

    def limit(self, n):
        self.lim = n
        return self

    def upsert(self, rows, on_conflict, ignore_duplicates):
        self.op, self.payload = "upsert", rows
        return self

    def execute(self):
        rows = self.db.setdefault(self.table, [])
        if self.op == "upsert":
            added = []
            for r in self.payload:
                if any(x["user_id"] == r["user_id"] and x["dedupe_key"] == r["dedupe_key"] for x in rows):
                    continue
                new = {"id": len(rows) + 1, "title": "", "created_at": self.db["now"], **r}
                rows.append(new)
                added.append(new)
            return Res(added)
        out = [r for r in rows if all(f(r) for f in self.f)]
        if self.key:
            out.sort(key=lambda r: r[self.key])
        return Res(out[: self.lim] if self.lim else out)


class FakeSB:
    def __init__(self, db):
        self.db = db

    def table(self, t):
        return Q(self.db, t)


def fake_db():
    now = datetime(2026, 12, 7, 14, 40, tzinfo=timezone.utc).isoformat()   # 20:10 IST
    return {
        "now": now,
        "alert_rules": [dict(rule(id=f"r{i}", threshold=20000 + i, created_at=f"2026-12-0{i}"), active=True)
                        for i in range(1, 8)] + [rule(id="off", active=False, threshold=1)],
        "notification_prefs": [{"user_id": U1, "best_mandi_digest": True, "forecast_alerts": True}],
        "sales": [S(), S(id="s2", due_date=D(4).isoformat())],
        "profiles": [HOME],
        "mandis": list(MANDIS.values()),
        "crops": [{"id": 1, "canonical_name": "red_chilli"}, {"id": 2, "canonical_name": "cotton"}],
        "prices": [dict(P(10, 1, "Teja", D(0), 27000), id=1), dict(P(11, 1, "Teja", D(0), 28000), id=2)],
        "forecasts": [dict(F(), id=1)],
        "notifications": [],
    }


def run_once(db):
    sb = FakeSB(db)
    L = A.load(sb, TODAY)
    keys, capped, last = A.history_from_recent(L.recent, TODAY)
    cands = A.build_candidates(today=TODAY, rules=L.rules, profiles=L.profiles, prefs=L.prefs, series=L.series,
                               mandis=L.mandis, forecasts=L.forecasts, sales=L.sales, last_overdue=last)
    return A.insert_rows(sb, A.plan_rows(cands, keys, capped, TODAY))


def test_end_to_end_and_idempotent_rerun():
    db = fake_db()
    assert run_once(db) > 0
    n = db["notifications"]
    types = sorted(r["type"] for r in n)
    # 7 active rules + 1 forecast = 8 capped -> 5 pushed + 1 summary; digest; due + overdue
    assert types.count("price_alert") + types.count("forecast") == 5
    assert types.count("price_summary") == 1
    assert {"digest", "payment_due", "payment_overdue"} <= set(types)
    assert not any(r["data"].get("rule_id") == "off" for r in n)
    before = len(n)
    assert run_once(db) == 0, "re-run inserts nothing"
    assert len(db["notifications"]) == before


def test_unsent_ids_and_send_push_batches():
    db = fake_db()
    run_once(db)
    sb = FakeSB(db)
    real_now = datetime.now(timezone.utc).isoformat()
    for r in db["notifications"]:
        r["created_at"] = real_now
    ids = A.unsent_ids(sb)
    assert len(ids) == len(db["notifications"])     # pending + inbox_only summary without text
    calls = []

    class R:
        status_code = 200

        @staticmethod
        def json():
            return {"counts": {"sent": 1}}

    def post(url, json, headers, timeout):
        calls.append((url, json, headers))
        return R()

    big = list(range(1, 251))
    counts = A.call_send_push(big, post, "https://x.supabase.co/functions/v1/send-push", "KEY")
    assert [len(c[1]["notification_ids"]) for c in calls] == [100, 100, 50]
    assert calls[0][2]["Authorization"] == "Bearer KEY" and counts == {"sent": 3}

    class Bad:
        status_code = 500

    assert A.call_send_push([1], lambda *a, **k: Bad(), "u", "k") == {"http_error": 1}
