"""Module 6: dataset, targets, baselines, leakage, backtest splits, publish gate."""
import numpy as np
import pandas as pd
import pytest

import dataset as ds
from backtest import (assign_tier, bootstrap_ci, direction_gate, fold_origins, hit_rate, range_gate,
                      summarise, train_mask)
from model import order_quantiles


def _prices(rows):
    """rows: (mandi_id, date, modal[, grade[, variety[, district]]])"""
    out = []
    for r in rows:
        m, d, p = r[:3]
        out.append({"mandi_id": m, "crop": "cotton", "variety": r[4] if len(r) > 4 else "Bunny",
                    "grade": r[3] if len(r) > 3 else "FAQ", "date": pd.Timestamp(d),
                    "modal": float(p), "district": r[5] if len(r) > 5 else "Guntur",
                    "state": "Andhra Pradesh"})
    return pd.DataFrame(out)


def _synthetic(n_days=200, mandis=(1, 2, 3), seed=0):
    """Random-walk prices, Sundays skipped, a few random holidays."""
    rng = np.random.default_rng(seed)
    rows = []
    for m in mandis:
        p = 6000.0 + 300 * m
        for d in pd.date_range("2025-01-01", periods=n_days):
            p *= np.exp(rng.normal(0, 0.02))
            if d.day_of_week == 6 or rng.random() < 0.05:
                continue
            rows.append((m, d, round(p)))
    return _prices(rows)


def _frame(prices, **kw):
    return ds.build_frame(prices, eligible_only=False, **kw).set_index(
        ["mandi_id", "made_on"]).sort_index()


# ---------- observations ----------

def test_faq_grade_wins_else_median():
    p = _prices([(1, "2025-01-01", 5000, "FAQ"), (1, "2025-01-01", 9000, "Local"),
                 (1, "2025-01-02", 4000, "Local"), (1, "2025-01-02", 6000, "Non-FAQ"),
                 (1, "2025-01-02", 5500, "Grade A")])
    obs = ds.daily_observations(p).set_index("date")["modal"]
    assert obs[pd.Timestamp("2025-01-01")] == 5000
    assert obs[pd.Timestamp("2025-01-02")] == 5500


def test_peer_median_excludes_self():
    p = _prices([(1, "2025-01-01", 100), (2, "2025-01-01", 200), (3, "2025-01-01", 400),
                 (4, "2025-01-01", 1000), (9, "2025-01-02", 50)])
    obs = ds.daily_observations(p)
    obs["peer"] = ds.peer_median(obs, ["crop", "variety", "state", "district"])
    peer = obs.set_index("mandi_id")["peer"]
    assert peer[1] == 400 and peer[2] == 400   # median(200,400,1000), median(100,400,1000)
    assert peer[3] == 200 and peer[4] == 200   # median(100,200,1000), median(100,200,400)
    assert np.isnan(peer[9])                   # alone that day


# ---------- leakage ----------

FEATURE_COLS = ds.FEATURES + ["last_price", "last_date", "ma7"] + \
    [f"snaive_h{h}" for h in ds.HORIZONS]


@pytest.mark.parametrize("cut", ["2025-03-10", "2025-04-06", "2025-05-17"])
def test_no_feature_uses_data_after_forecast_day(cut):
    """Features for made_on=D must be identical whether or not data after D exists."""
    prices = _synthetic()
    D = pd.Timestamp(cut)
    full = _frame(prices)
    trunc = _frame(prices[prices["date"] <= D], end=D)
    a = full.xs(D, level="made_on")[FEATURE_COLS]
    b = trunc.xs(D, level="made_on")[FEATURE_COLS]
    assert len(a) == 3
    pd.testing.assert_frame_equal(a, b, check_dtype=False)


def test_changing_future_prices_does_not_change_features():
    prices = _synthetic()
    D = pd.Timestamp("2025-04-15")
    shocked = prices.copy()
    shocked.loc[shocked["date"] > D, "modal"] *= 3
    a = _frame(prices).xs(D, level="made_on")
    b = _frame(shocked).xs(D, level="made_on")
    pd.testing.assert_frame_equal(a[FEATURE_COLS], b[FEATURE_COLS], check_dtype=False)
    assert not np.allclose(a["target_h1"], b["target_h1"])  # targets do see the future


# ---------- targets with gaps ----------

def _one_series(days_prices):
    return _frame(_prices([(1, d, p) for d, p in days_prices])).loc[1]


def test_target_next_report_within_two_days():
    f = _one_series([("2025-01-01", 100), ("2025-01-03", 110), ("2025-01-10", 150),
                     ("2025-01-11", 160)])
    d1 = f.loc[pd.Timestamp("2025-01-01")]
    # h=1: Jan 2 missing -> Jan 3 (within +2)
    assert d1["target_price_h1"] == 110
    assert d1["target_h1"] == pytest.approx(np.log(110 / 100))
    # h=3: Jan 4,5,6 all missing -> no target
    assert np.isnan(d1["target_price_h3"])
    # h=7: Jan 8, 9 missing, Jan 10 is +2 -> 150
    assert d1["target_price_h7"] == 150
    # from a non-report day: D=Jan 2 (last price 100 from Jan 1), h=1 -> Jan 3
    d2 = f.loc[pd.Timestamp("2025-01-02")]
    assert d2["last_price"] == 100 and d2["days_since_last"] == 1
    assert d2["target_price_h1"] == 110


def test_origins_need_report_within_7_days():
    f = _one_series([("2025-01-01", 100), ("2025-01-20", 120)])
    assert pd.Timestamp("2025-01-08") in f.index      # 7 days stale: kept
    assert pd.Timestamp("2025-01-09") not in f.index  # 8 days: dropped


def test_eligibility_needs_60_obs_in_365_days():
    days = pd.date_range("2025-01-01", periods=70)
    p = _prices([(1, d, 100) for d in days])
    df = ds.build_frame(p)  # eligible_only
    assert df["made_on"].min() == days[59]  # 60th observation


# ---------- baselines ----------

def test_baselines():
    f = _one_series([("2025-01-01", 100), ("2025-01-02", 120), ("2025-01-03", 90),
                     ("2025-01-06", 130), ("2025-01-08", 140)])
    d = f.loc[pd.Timestamp("2025-01-08")]
    assert d["last_price"] == 140
    # ma7: reports in (Jan 1, Jan 8] = 120, 90, 130, 140
    assert d["ma7"] == pytest.approx((120 + 90 + 130 + 140) / 4)
    # seasonal naive h=1 -> Jan 2 (same weekday last week as Jan 9) = 120
    assert d["snaive_h1"] == 120
    # h=3 -> Jan 4 not reported -> naive fallback
    assert d["snaive_h3"] == 140
    # h=5 -> Jan 6 = 130 ; h=7 -> Jan 8 itself = 140
    assert d["snaive_h5"] == 130 and d["snaive_h7"] == 140


def test_quantile_ordering_fix():
    lo, mid, hi = order_quantiles(np.array([5.0, 1, 3]), np.array([4.0, 2, 3]),
                                  np.array([3.0, 3, 1]))
    assert (lo <= mid).all() and (mid <= hi).all()
    assert list(lo) == [3, 1, 1] and list(mid) == [4, 2, 3] and list(hi) == [5, 3, 3]


# ---------- backtest splits + gate ----------

def test_fold_origins_monthly_last_six_months():
    origins, end = fold_origins(pd.Timestamp("2026-12-05"))
    assert [o.strftime("%Y-%m-%d") for o in origins] == [
        "2026-06-01", "2026-07-01", "2026-08-01", "2026-09-01", "2026-10-01", "2026-11-01"]
    assert end == pd.Timestamp("2026-12-05")
    dev, dev_end = fold_origins(pd.Timestamp("2026-12-05"), "dev")
    assert dev[0] == pd.Timestamp("2025-12-01") and dev_end == pd.Timestamp("2026-05-31")
    assert dev_end < origins[0]


def test_train_rows_have_targets_before_origin():
    df = _frame(_synthetic()).reset_index()
    origin = pd.Timestamp("2025-05-01")
    for h in ds.HORIZONS:
        tr = df[train_mask(df, h, origin)]
        latest_target_day = tr["made_on"] + pd.Timedelta(days=h + ds.TARGET_SLACK)
        assert (latest_target_day < origin).all()
        assert tr[f"target_h{h}"].notna().all()
        assert len(tr) > 0


def test_direction_gate():
    #           ok    5.0 edge  <5%   CI<=0  3 folds  cov<70  cov>90
    impr =     [10.0, 5.0,      4.9,  8.0,   8.0,     8.0,    8.0]
    ci_low =   [2.0,  0.1,      2.0,  0.0,   2.0,     2.0,    2.0]
    won =      [6,    4,        6,    6,     3,       6,      6]
    cov =      [0.80, 0.70,     0.80, 0.80,  0.80,    0.69,   0.91]
    assert list(direction_gate(impr, ci_low, won, cov)) == [
        True, True, False, False, False, False, False]


def test_tiers():
    m = pd.DataFrame({"improvement_pct": [8.0, 2.0, 2.0, 2.0, 8.0],
                      "ci_low": [1.0, -1.0, -1.0, -1.0, 1.0],
                      "folds_won": [5, 2, 2, 2, 5],
                      "coverage": [0.72, 0.75, 0.74, 0.92, 0.72],
                      "avg_width_pct": [40.0, 25.0, 10.0, 10.0, 10.0],
                      "ci_high": [9.0, 0.5, 3.0, 3.0, 9.0]})
    # direction (width/cov 70-90 not range rules) | range (75-90, width at limit, CI hi > 0)
    # | none (<75) | none (>90) | direction
    assert list(assign_tier(m)) == ["direction", "range", "none", "none", "direction"]


def test_range_gate():
    #          ok    cov lo  cov hi  wide   w edge  ci<=0  ci=0   CI all neg (onion)
    cov =     [0.80, 0.749,  0.901,  0.80,  0.90,   0.80,  0.80,  0.85]
    width =   [20.0, 20.0,   20.0,   25.1,  25.0,   20.0,  20.0,  12.0]
    ci_high = [1.0,  1.0,    1.0,    1.0,   0.01,   -0.1,  0.0,   -4.0]
    assert list(range_gate(cov, width, ci_high)) == [
        True, False, False, False, True, False, False, False]


def test_tier_none_when_range_fails_but_not_direction():
    m = pd.DataFrame({"improvement_pct": [-8.0, 1.0], "ci_low": [-12.0, -2.0],
                      "ci_high": [-4.0, 4.0], "folds_won": [1, 3],
                      "coverage": [0.82, 0.82], "avg_width_pct": [10.0, 38.0]})
    assert list(assign_tier(m)) == ["none", "none"]


def test_bootstrap_ci_paired():
    rng = np.random.default_rng(1)
    base = rng.uniform(50, 150, 500)
    lo, hi = bootstrap_ci(base, base * 0.9)          # model always 10% better
    assert lo == pytest.approx(10) and hi == pytest.approx(10)
    lo, hi = bootstrap_ci(base, base * rng.uniform(0.5, 1.5, 500))  # no real edge
    assert lo < 0 < hi


def test_hit_rate_counts_only_moves_over_1pct():
    last = np.array([100.0, 100, 100, 100, 100])
    mid = np.array([105.0, 95, 100.5, 103, 97])      # 4 calls (100.5 is < 1%)
    actual = np.array([110.0, 90, 50, 100, 101])     # up ok, down ok, -, flat=miss, wrong
    rate, n = hit_rate(last, mid, actual)
    assert n == 4 and rate == 0.5
    assert np.isnan(hit_rate(last, last, actual)[0])


def test_summarise_folds_and_fallback():
    p = pd.DataFrame({"crop": "paddy", "h": 1,
                      "fold": pd.to_datetime(["2026-06-01", "2026-06-01", "2026-07-01"]),
                      "last_price": [100.0, 100.0, 100.0], "actual": [102.0, 98.0, 110.0],
                      "mid": [101.0, 99.0, 104.0], "low": [95.0] * 3, "high": [105.0] * 3,
                      "naive": [100.0] * 3, "snaive": [100.0] * 3, "ma7": [np.nan] * 3})
    m, folds = summarise(p)
    r = m.iloc[0]
    assert r["n_folds"] == 2 and r["folds_won"] == 2
    assert not np.isnan(r["mae_baseline"]) and r["coverage"] == pytest.approx(2 / 3)
    assert len(folds) == 2


def test_conformal_offsets_widen_to_target_coverage():
    from model import conformal_offsets

    class Const:
        def __init__(self, v):
            self.v = v

        def predict(self, X):
            return np.full(len(X), self.v)

    n = 100
    cal = pd.DataFrame({c: 0.0 for c in ds.NUM_FEATURES}, index=range(n))
    cal["crop"], cal["crop_variety"], cal["district"] = "tomato", "tomato|x", "Kurnool"
    cal["target"] = np.linspace(-0.5, 0.5, n)       # interval [-0.1, 0.1] covers ~20%
    cats = ds.make_categories(cal)
    off = conformal_offsets({0.1: Const(-0.1), 0.5: Const(0.0), 0.9: Const(0.1)},
                            cal, "target", cats)
    c = off["tomato"]
    inside = np.mean((cal["target"] >= -0.1 - c) & (cal["target"] <= 0.1 + c))
    assert 0.80 <= inside <= 0.83
