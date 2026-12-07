"""Weekly job (Sundays): refresh the price cache, re-run the 6-month backtest, decide
each crop x horizon's tier, retrain the final models on all data, save the bundle,
write forecast_metrics and refresh docs/model_card.md.

  python data_pipeline/ml/train.py            # full run, writes to Supabase
  python data_pipeline/ml/train.py --no-db    # local only (no Supabase writes)
"""
import argparse
import logging
import sys
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from config import OUTPUT_DIR  # noqa: E402

import bundle  # noqa: E402
import card  # noqa: E402
from backtest import data_stats, model_version, run_backtest, summarise  # noqa: E402
from dataset import HORIZONS, build_frame, make_categories, FEATURES  # noqa: E402
from load import load_prices  # noqa: E402
from model import CALIBRATE, NUM_ROUNDS, PARAMS, fit_calibrated, fit_quantiles, importances  # noqa: E402

log = logging.getLogger("ml.train")
METRIC_COLS = ["crop", "horizon_days", "n", "mae_model", "mae_baseline", "best_baseline",
               "improvement_pct", "ci_low", "ci_high", "folds_won", "n_folds", "hit_rate",
               "coverage", "avg_width_pct", "tier"]


def metrics_rows(m: pd.DataFrame, version: str, trained_at: str) -> list[dict]:
    """forecast_metrics payload (rounded to the column scales, NaN -> null)."""
    out = []
    for r in m[METRIC_COLS].to_dict("records"):
        row = {"model_version": version, "trained_at": trained_at}
        for k, v in r.items():
            if isinstance(v, float):
                v = None if pd.isna(v) else round(v, 4 if k in ("hit_rate", "coverage") else 2)
            elif hasattr(v, "item"):
                v = v.item()
            row[k] = v
        out.append(row)
    return out


def tiers_dict(m: pd.DataFrame) -> dict[str, str]:
    return {f"{r.crop}|{r.horizon_days}": r.tier for r in m.itertuples()}


def fit_final(df: pd.DataFrame) -> tuple[dict, dict]:
    cats = make_categories(df)
    fit = fit_calibrated if CALIBRATE else fit_quantiles
    models = {}
    for h in HORIZONS:
        tr = df[df[f"target_h{h}"].notna()]
        models[h] = fit(tr, f"target_h{h}", cats)
        log.info("final model h=%d trained on %d rows", h, len(tr))
    return models, cats


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--no-db", action="store_true", help="don't write to Supabase")
    ap.add_argument("--no-refresh", action="store_true", help="use the cached prices")
    args = ap.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    sb = run_id = None
    if not args.no_db:
        import db
        sb = db.client()
        run_id = db.start_run(sb, "train_forecast")
    try:
        prices = load_prices(refresh=not args.no_refresh)
        df = build_frame(prices)
        log.info("frame: %d origin rows, data to %s", len(df), df["made_on"].max().date())

        preds, bt_models = run_backtest(df, "test")
        m, folds = summarise(preds)
        version = model_version()
        trained_at = pd.Timestamp.now(tz="UTC").isoformat()

        models, cats = fit_final(df)
        meta = {"model_version": version, "trained_at": trained_at,
                "data_to": df["made_on"].max().date().isoformat(), "categories": cats,
                "features": FEATURES, "tiers": tiers_dict(m), "params": PARAMS,
                "rounds": NUM_ROUNDS, "calibrated": CALIBRATE}
        bundle.save(models, meta)

        out = OUTPUT_DIR / "ml"
        out.mkdir(parents=True, exist_ok=True)
        preds.to_parquet(out / "backtest_test_preds.parquet", index=False)
        m.to_csv(out / "backtest_test_metrics.csv", index=False)
        folds.to_csv(out / "backtest_test_folds.csv", index=False)
        imp = importances(bt_models)
        imp.to_csv(out / "importances_test.csv")
        card.write(m, folds, imp, data_stats(prices, df), version, CALIBRATE, {}, NUM_ROUNDS)

        if sb is not None:
            sb.table("forecast_metrics").upsert(
                metrics_rows(m, version, trained_at),
                on_conflict="crop,horizon_days,model_version").execute()
        counts = m["tier"].value_counts().to_dict()
        log.info("model %s saved; tiers %s", version, counts)
        if sb is not None:
            import db
            db.finish_run(sb, run_id, "success", fetched=len(df), upserted=len(m))
        return 0
    except Exception as e:
        log.error("train failed: %s: %s", type(e).__name__, e)
        if sb is not None:
            import db
            db.finish_run(sb, run_id, "failed", error=f"{type(e).__name__}: {e}")
        return 1


if __name__ == "__main__":
    sys.exit(main())
