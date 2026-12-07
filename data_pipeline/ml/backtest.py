"""Rolling-origin backtest + publish gate.

Folds: monthly origins over the 6 months up to the last data day. For each fold,
the models are trained only on rows whose target is fully known before the fold's
origin (made_on + h + slack < origin), then tested on origins inside the fold.
`period="dev"` runs the same thing on the 6 months *before* the test window: used
for any method decision, so the test window is never used for tuning.
"""
import argparse
import logging

import numpy as np
import pandas as pd

from dataset import HORIZONS, MAX_STALENESS, TARGET_SLACK, make_categories
from model import CALIBRATE, fit_calibrated, fit_quantiles, importances, predict_prices

log = logging.getLogger("ml.backtest")
BASELINES = ("naive", "snaive", "ma7")
MIN_IMPROVEMENT_PCT = 5.0
COVERAGE_RANGE = (0.70, 0.90)     # direction tier
RANGE_COVERAGE = (0.75, 0.90)     # range-only tier
RANGE_MAX_WIDTH_PCT = 25.0        # range tier: mean (high - low) / mid, in %
MIN_FOLDS_WON = 4                 # of 6 monthly folds
MOVE_THRESHOLD = 0.01             # hit rate counts predicted moves > ±1%
N_BOOT = 2000
TEST_MONTHS = 6


def fold_origins(last_day: pd.Timestamp, period: str = "test", months: int = TEST_MONTHS):
    """Month starts of the `months` folds; returns (origins, window_end).
    test: the folds start `months` months before the month of `last_day`;
    dev: the same number of folds immediately before that."""
    first = (last_day.to_period("M") - months).to_timestamp()
    if period == "dev":
        first = (first.to_period("M") - months).to_timestamp()
    origins = [(first.to_period("M") + i).to_timestamp() for i in range(months)]
    end = last_day if period == "test" else origins[-1] + pd.offsets.MonthBegin(1) - pd.Timedelta(days=1)
    return origins, end


def train_mask(df: pd.DataFrame, h: int, origin: pd.Timestamp) -> pd.Series:
    """Rows whose target day (<= made_on + h + slack) is strictly before origin."""
    known = df["made_on"] + pd.to_timedelta(h + TARGET_SLACK, unit="D") < origin
    return known & df[f"target_h{h}"].notna()


def baseline_preds(df: pd.DataFrame, h: int) -> dict[str, np.ndarray]:
    return {"naive": df["last_price"].to_numpy(),
            "snaive": df[f"snaive_h{h}"].to_numpy(),
            "ma7": df["ma7"].to_numpy()}


def run_backtest(df: pd.DataFrame, period: str = "test", calibrate: bool = CALIBRATE, **fit_kw) -> tuple[pd.DataFrame, dict]:
    """-> (per-row predictions, models from the last fold per horizon)."""
    last_day = df["made_on"].max()
    origins, end = fold_origins(last_day, period)
    bounds = origins[1:] + [end + pd.Timedelta(days=1)]
    rows, last_models = [], {}
    for h in HORIZONS:
        for o, nxt in zip(origins, bounds):
            tr = df[train_mask(df, h, o)]
            te = df[(df["made_on"] >= o) & (df["made_on"] < nxt) & df[f"target_h{h}"].notna()]
            if te.empty or tr.empty:
                continue
            cats = make_categories(tr)
            fit = fit_calibrated if calibrate else fit_quantiles
            models = fit(tr, f"target_h{h}", cats, **fit_kw)
            lo, mid, hi = predict_prices(models, te, cats)
            out = te[["made_on", "mandi_id", "crop", "variety", "last_price"]].copy()
            out["h"], out["fold"] = h, o
            out["actual"] = te[f"target_price_h{h}"].to_numpy()
            out["low"], out["mid"], out["high"] = lo, mid, hi
            for name, pred in baseline_preds(te, h).items():
                out[name] = pred
            rows.append(out)
            last_models[h] = models
            log.info("h=%d fold=%s train=%d test=%d", h, o.date(), len(tr), len(te))
    return pd.concat(rows, ignore_index=True), last_models


def bootstrap_ci(err_base: np.ndarray, err_model: np.ndarray, n_boot: int = N_BOOT,
                 seed: int = 0) -> tuple[float, float]:
    """95% CI of the MAE improvement % (paired: each resample keeps a forecast's
    model and baseline errors together)."""
    rng = np.random.default_rng(seed)
    n = len(err_base)
    imp = np.empty(n_boot)
    for i in range(0, n_boot, 200):  # chunks keep memory small
        idx = rng.integers(0, n, size=(min(200, n_boot - i), n))
        b, m = err_base[idx].mean(axis=1), err_model[idx].mean(axis=1)
        imp[i:i + len(idx)] = np.where(b > 0, (b - m) / b * 100, 0.0)
    lo, hi = np.percentile(imp, [2.5, 97.5])
    return float(lo), float(hi)


def hit_rate(last, mid, actual, threshold: float = MOVE_THRESHOLD) -> tuple[float, int]:
    """When mid predicts a move > threshold (relative), how often the real price
    moved the same way. -> (rate or nan, number of such calls)."""
    pred = mid / last - 1
    call = np.abs(pred) > threshold
    n = int(call.sum())
    if n == 0:
        return float("nan"), 0
    hit = np.sign(actual[call] - last[call]) == np.sign(pred[call])
    return float(hit.mean()), n


def summarise(preds: pd.DataFrame) -> tuple[pd.DataFrame, pd.DataFrame]:
    """-> (per crop x horizon metrics with tier, per fold improvement table)."""
    out, folds = [], []
    preds = preds.copy()
    for b in BASELINES:  # a baseline that can't predict falls back to naive
        preds[b] = preds[b].fillna(preds["last_price"])
    for (crop, h), g in preds.groupby(["crop", "h"]):
        a = g["actual"].to_numpy()
        mae = {b: np.mean(np.abs(g[b] - a)) for b in BASELINES}
        best = min(mae, key=mae.get)
        e_model = np.abs(g["mid"].to_numpy() - a)
        e_base = np.abs(g[best].to_numpy() - a)
        mae_model = float(e_model.mean())
        cov = float(np.mean((a >= g["low"]) & (a <= g["high"])))
        ci_lo, ci_hi = bootstrap_ci(e_base, e_model)
        won = 0
        for f, gf in g.groupby("fold") if "fold" in g else []:
            af = gf["actual"].to_numpy()
            bm = np.mean(np.abs(gf[best] - af))
            mm = np.mean(np.abs(gf["mid"] - af))
            won += int(mm < bm)
            folds.append({"crop": crop, "horizon_days": int(h), "fold": f, "n": len(gf),
                          "improvement_pct": float((bm - mm) / bm * 100) if bm > 0 else 0.0})
        hr, n_calls = hit_rate(g["last_price"].to_numpy(), g["mid"].to_numpy(), a)
        out.append({
            "crop": crop, "horizon_days": int(h), "n": len(g),
            "mae_model": mae_model, "mae_baseline": float(mae[best]), "best_baseline": best,
            "mape_model": float(np.mean(e_model / a) * 100),
            "mape_baseline": float(np.mean(e_base / a) * 100),
            "improvement_pct": float((mae[best] - mae_model) / mae[best] * 100) if mae[best] > 0 else 0.0,
            "ci_low": ci_lo, "ci_high": ci_hi,
            "folds_won": won, "n_folds": int(g["fold"].nunique()) if "fold" in g else 0,
            "hit_rate": hr, "n_calls": n_calls,
            "coverage": cov,
            "avg_width_pct": float(np.mean((g["high"] - g["low"]) / g["mid"]) * 100),
        })
    m = pd.DataFrame(out)
    m["tier"] = assign_tier(m)
    m["published"] = m["tier"] != "none"
    return m, pd.DataFrame(folds)


def direction_gate(improvement_pct, ci_low, folds_won, coverage) -> np.ndarray:
    lo, hi = COVERAGE_RANGE
    cov = np.asarray(coverage)
    return ((np.asarray(improvement_pct) >= MIN_IMPROVEMENT_PCT) & (np.asarray(ci_low) > 0)
            & (np.asarray(folds_won) >= MIN_FOLDS_WON) & (cov >= lo) & (cov <= hi))


def range_gate(coverage, avg_width_pct, ci_high) -> np.ndarray:
    """Calibrated, narrow enough to be useful, and not significantly worse than the
    best baseline (upper bound of the 95% improvement CI above 0)."""
    lo, hi = RANGE_COVERAGE
    cov = np.asarray(coverage)
    return ((cov >= lo) & (cov <= hi) & (np.asarray(avg_width_pct) <= RANGE_MAX_WIDTH_PCT)
            & (np.asarray(ci_high) > 0))


def assign_tier(m: pd.DataFrame) -> np.ndarray:
    """'direction' -> full sell/wait verdict; 'range' -> likely range only, no
    verdict; 'none' -> "No reliable forecast"."""
    d = direction_gate(m["improvement_pct"], m["ci_low"], m["folds_won"], m["coverage"])
    r = range_gate(m["coverage"], m["avg_width_pct"], m["ci_high"])
    return np.where(d, "direction", np.where(r, "range", "none"))


def data_stats(prices: pd.DataFrame, df: pd.DataFrame) -> dict:
    last = df["made_on"].max()
    return {"rows": len(prices), "date_min": prices["date"].min().date().isoformat(),
            "date_max": prices["date"].max().date().isoformat(),
            # eligible now = eligible on its last report, which is within 7 days
            "series": int((df.groupby(["mandi_id", "crop", "variety"])["made_on"].max()
                           >= last - pd.Timedelta(days=MAX_STALENESS)).sum()),
            "series_ever": int(df[["mandi_id", "crop", "variety"]].drop_duplicates().shape[0]),
            "origins": len(df)}


def model_version(day=None) -> str:
    return f"lgbm-q-{(day or pd.Timestamp.today()).strftime('%Y%m%d')}"


def format_table(m: pd.DataFrame) -> str:
    lines = ["| Crop | h | n | MAE model / best baseline ₹ | Improvement % | 95% CI | Folds won | Hit rate (calls) | MAPE % | Coverage | Width % | Tier |",
             "|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for r in m.sort_values(["crop", "horizon_days"]).itertuples():
        hr = "–" if np.isnan(r.hit_rate) else f"{r.hit_rate:.0%} ({r.n_calls})"
        lines.append(f"| {r.crop} | {r.horizon_days} | {r.n} | {r.mae_model:.0f} / "
                     f"{r.mae_baseline:.0f} ({r.best_baseline}) | {r.improvement_pct:+.1f} | "
                     f"{r.ci_low:+.1f} … {r.ci_high:+.1f} | {r.folds_won}/{r.n_folds} | {hr} | "
                     f"{r.mape_model:.1f} | {r.coverage:.0%} | {r.avg_width_pct:.1f} | {r.tier} |")
    return "\n".join(lines)


def format_folds(folds: pd.DataFrame) -> str:
    t = folds.assign(fold=folds["fold"].dt.strftime("%b %Y")).pivot_table(
        index=["crop", "horizon_days"], columns="fold", values="improvement_pct", sort=False)
    t = t[sorted(t.columns, key=lambda c: pd.Timestamp("1 " + c))]
    lines = ["| Crop | h | " + " | ".join(t.columns) + " |", "|---|---|" + "---|" * len(t.columns)]
    for (crop, h), row in t.sort_index().iterrows():
        lines.append(f"| {crop} | {h} | " + " | ".join(
            "–" if np.isnan(v) else f"{v:+.1f}" for v in row) + " |")
    return "\n".join(lines)


if __name__ == "__main__":
    import sys
    from pathlib import Path
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
    from config import OUTPUT_DIR
    from dataset import build_frame
    from load import load_prices

    ap = argparse.ArgumentParser()
    ap.add_argument("--period", choices=["dev", "test"], default="dev")
    ap.add_argument("--from-preds", action="store_true",
                    help="re-summarise the saved predictions (no retraining)")
    args = ap.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    out = OUTPUT_DIR / "ml"
    out.mkdir(parents=True, exist_ok=True)
    prices = load_prices()
    df = build_frame(prices)
    if args.from_preds:
        preds = pd.read_parquet(out / f"backtest_{args.period}_preds.parquet")
        imp = pd.read_csv(out / f"importances_{args.period}.csv", index_col=0).iloc[:, 0]
    else:
        preds, models = run_backtest(df, args.period)
        preds.to_parquet(out / f"backtest_{args.period}_preds.parquet", index=False)
        imp = importances(models)
        imp.to_csv(out / f"importances_{args.period}.csv")
    m, folds = summarise(preds)
    m.to_csv(out / f"backtest_{args.period}_metrics.csv", index=False)
    folds.to_csv(out / f"backtest_{args.period}_folds.csv", index=False)
    sys.stdout.reconfigure(encoding="utf-8")
    print(format_table(m))
    print(imp.head(10).round(4).to_string())
    if args.period == "test":
        import card
        from model import NUM_ROUNDS
        print("wrote", card.write(m, folds, imp, data_stats(prices, df), model_version(),
                                  CALIBRATE, {}, NUM_ROUNDS))
