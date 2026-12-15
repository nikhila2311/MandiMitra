"""Daily job (after fetch_prices.py): forecast today's 1/3/5/7-day price ranges for
every eligible series with a price in the last 7 days, and upsert only crop x horizon
combinations whose tier (from the last train.py backtest) is 'direction' or 'range'.
Idempotent: the upsert key is (mandi_id, crop, variety, made_on, horizon_days).

  python data_pipeline/ml/predict.py            # today (India date), writes to Supabase
  python data_pipeline/ml/predict.py --dry-run  # print a summary, no writes
"""
import argparse
import logging
import sys
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))

import bundle  # noqa: E402
from dataset import ELIGIBLE_MIN_OBS, HORIZONS, MAX_STALENESS, build_frame  # noqa: E402
from model import predict_prices  # noqa: E402

log = logging.getLogger("ml.predict")
HISTORY_DAYS = 400   # enough for the 365-day eligibility count + 30-day windows
CHUNK = 500
PUBLISHED_TIERS = ("direction", "range")
IST = timezone(timedelta(hours=5, minutes=30))


def ist_today() -> date:
    return datetime.now(IST).date()


def todays_rows(prices: pd.DataFrame, today: date) -> pd.DataFrame:
    """Origin rows for made_on = today (eligible, price in the last 7 days)."""
    df = build_frame(prices, end=today)
    if df.empty:
        return df
    d = df[df["made_on"] == pd.Timestamp(today)]
    return d[(d["days_since_last"] <= MAX_STALENESS) & (d["n_obs365"] >= ELIGIBLE_MIN_OBS)]


def forecast_rows(rows: pd.DataFrame, models_by_h: dict, meta: dict, today: date) -> list[dict]:
    """forecasts payload: published crop x horizon only, values rounded to paise."""
    tiers, cats = meta["tiers"], meta["categories"]
    out = []
    for h in HORIZONS:
        keep = rows["crop"].map(lambda c: tiers.get(f"{c}|{h}", "none") in PUBLISHED_TIERS)
        sub = rows[keep.to_numpy()]
        if sub.empty:
            continue
        lo, mid, hi = predict_prices(models_by_h[h], sub, cats)
        for r, l, m, u in zip(sub.itertuples(), lo, mid, hi):
            out.append({
                "mandi_id": int(r.mandi_id), "crop": r.crop, "variety": r.variety,
                "made_on": today.isoformat(), "horizon_days": int(h),
                "low": round(float(l), 2), "mid": round(float(m), 2), "high": round(float(u), 2),
                "last_price": round(float(r.last_price), 2),
                "last_price_date": pd.Timestamp(r.last_date).date().isoformat(),
                "tier": tiers[f"{r.crop}|{h}"], "model_version": meta["model_version"],
            })
    return out


def upsert_forecasts(sb, rows: list[dict]) -> int:
    for i in range(0, len(rows), CHUNK):
        sb.table("forecasts").upsert(
            rows[i:i + CHUNK], on_conflict="mandi_id,crop,variety,made_on,horizon_days").execute()
    return len(rows)


def recent_prices(sb, today: date) -> pd.DataFrame:
    from load import _select_paged, to_frame
    since = (today - timedelta(days=HISTORY_DAYS)).isoformat()
    crops = {r["id"]: r["canonical_name"] for r in _select_paged(sb, "crops", "id,canonical_name")}
    mandis = pd.DataFrame(_select_paged(sb, "mandis", "id,district,state"))
    p = pd.DataFrame(_select_paged(
        sb, "prices", "id,mandi_id,crop_id,variety,grade,arrival_date,modal_price",
        arrival_date=since))
    return to_frame(p, mandis, crops)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true", help="no Supabase writes")
    ap.add_argument("--date", help="made_on date (default: today in India)")
    args = ap.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    import db
    sb = db.client()
    run_id = None if args.dry_run else db.start_run(sb, "predict_forecast")
    try:
        today = date.fromisoformat(args.date) if args.date else ist_today()
        models, meta = bundle.load()
        prices = recent_prices(sb, today)
        prices = prices[prices["date"] <= pd.Timestamp(today)]
        rows = todays_rows(prices, today)
        payload = forecast_rows(rows, models, meta, today)
        log.info("made_on=%s model=%s series=%d forecasts=%d", today, meta["model_version"],
                 len(rows), len(payload))
        if args.dry_run:
            print(pd.DataFrame(payload).groupby(["crop", "horizon_days", "tier"]).size()
                  if payload else "no published forecasts")
            return 0
        n = upsert_forecasts(sb, payload)
        db.finish_run(sb, run_id, "success", fetched=len(rows), upserted=n)
        return 0
    except Exception as e:
        log.error("predict failed: %s: %s", type(e).__name__, e)
        if run_id is not None:
            db.finish_run(sb, run_id, "failed", error=f"{type(e).__name__}: {e}")
        return 1


if __name__ == "__main__":
    sys.exit(main())
