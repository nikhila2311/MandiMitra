"""Module 6: forecast payload, idempotent upsert, metrics payload, model bundle."""
from datetime import date

import numpy as np
import pandas as pd
import pytest

import bundle
import dataset as ds
import predict
from model import fit_quantiles
from train import metrics_rows, tiers_dict

TODAY = date(2025, 6, 30)


def _prices(crops=("paddy", "tomato"), days=200, seed=0):
    rng = np.random.default_rng(seed)
    rows = []
    for crop in crops:
        for m in (1, 2):
            p = 2000.0 * m
            for d in pd.date_range(end=pd.Timestamp(TODAY), periods=days):
                p *= np.exp(rng.normal(0, 0.02))
                if d.day_of_week == 6:
                    continue
                rows.append({"mandi_id": m, "crop": crop, "variety": "Local", "grade": "FAQ",
                             "date": d, "modal": round(p), "district": "Guntur",
                             "state": "Andhra Pradesh"})
    return pd.DataFrame(rows)


class FakeTable:
    def __init__(self, store, name):
        self.store, self.name, self.pending = store, name, None

    def upsert(self, rows, on_conflict):
        keys = on_conflict.split(",")
        self.pending = (rows, keys)
        return self

    def execute(self):
        rows, keys = self.pending
        t = self.store.setdefault(self.name, {})
        for r in rows:
            t[tuple(r[k] for k in keys)] = dict(r)
        self.store.setdefault("calls", 0)
        self.store["calls"] += 1


class FakeClient:
    def __init__(self):
        self.store = {}

    def table(self, name):
        return FakeTable(self.store, name)


@pytest.fixture(scope="module")
def trained():
    prices = _prices()
    df = ds.build_frame(prices)
    cats = ds.make_categories(df)
    models = {h: fit_quantiles(df[df[f"target_h{h}"].notna()], f"target_h{h}", cats,
                               rounds=20) for h in ds.HORIZONS}
    tiers = {f"{c}|{h}": "none" for c in ("paddy", "tomato") for h in ds.HORIZONS}
    tiers.update({"paddy|1": "direction", "paddy|3": "range"})
    meta = {"model_version": "test-v1", "categories": cats, "tiers": tiers}
    return prices, models, meta


def test_only_published_crop_horizons_are_written(trained):
    prices, models, meta = trained
    rows = predict.todays_rows(prices, TODAY)
    assert set(rows["crop"]) == {"paddy", "tomato"} and len(rows) == 4
    payload = predict.forecast_rows(rows, models, meta, TODAY)
    assert {(r["crop"], r["horizon_days"], r["tier"]) for r in payload} == {
        ("paddy", 1, "direction"), ("paddy", 3, "range")}
    assert len(payload) == 4  # 2 mandis x 2 horizons
    for r in payload:
        assert r["low"] <= r["mid"] <= r["high"]
        assert r["made_on"] == TODAY.isoformat()
        assert r["last_price_date"] <= r["made_on"]
        assert r["model_version"] == "test-v1"


def test_no_forecast_when_last_price_older_than_7_days(trained):
    prices, models, meta = trained
    old = prices[prices["date"] <= pd.Timestamp(TODAY) - pd.Timedelta(days=8)]
    assert predict.todays_rows(old, TODAY).empty


def test_upsert_is_idempotent(trained):
    prices, models, meta = trained
    rows = predict.todays_rows(prices, TODAY)
    sb = FakeClient()
    first = predict.forecast_rows(rows, models, meta, TODAY)
    predict.upsert_forecasts(sb, first)
    snapshot = {k: dict(v) for k, v in sb.store["forecasts"].items()}
    second = predict.forecast_rows(rows, models, meta, TODAY)
    predict.upsert_forecasts(sb, second)
    assert first == second
    assert sb.store["forecasts"] == snapshot and len(snapshot) == 4


def test_bundle_round_trip(trained, tmp_path):
    prices, models, meta = trained
    for h in ds.HORIZONS:
        models[h]["offsets"] = {"paddy": 0.01}
    target = tmp_path / "current"
    bundle.save(models, meta, target)
    bundle.save(models, meta, target)  # replacing an existing bundle works
    loaded, meta2 = bundle.load(target)
    assert meta2["tiers"] == meta["tiers"] and loaded[1]["offsets"] == {"paddy": 0.01}
    rows = predict.todays_rows(prices, TODAY)
    a = predict.forecast_rows(rows, models, meta, TODAY)
    b = predict.forecast_rows(rows, loaded, meta2, TODAY)
    assert a == b


def test_bundle_missing_raises(tmp_path):
    with pytest.raises(FileNotFoundError):
        bundle.load(tmp_path / "nope")


def test_metrics_rows_payload():
    m = pd.DataFrame([{"crop": "paddy", "horizon_days": np.int64(1), "n": np.int64(10),
                       "mae_model": 53.456, "mae_baseline": 57.0, "best_baseline": "naive",
                       "improvement_pct": 7.0123, "ci_low": 4.5, "ci_high": 9.5,
                       "folds_won": np.int64(6), "n_folds": np.int64(6), "hit_rate": np.nan,
                       "coverage": 0.85678, "avg_width_pct": 5.6, "tier": "direction"}])
    r = metrics_rows(m, "v9", "2026-12-06T00:00:00+00:00")[0]
    assert r["mae_model"] == 53.46 and r["improvement_pct"] == 7.01
    assert r["coverage"] == 0.8568 and r["hit_rate"] is None
    assert isinstance(r["horizon_days"], int) and r["model_version"] == "v9"
    assert tiers_dict(m) == {"paddy|1": "direction"}
