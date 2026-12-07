"""LightGBM quantile models: one global model per horizon and quantile, predicting
the log ratio of the future price to the last price."""
import lightgbm as lgb
import numpy as np
import pandas as pd

from dataset import CAT_FEATURES, model_matrix

QUANTILES = (0.1, 0.5, 0.9)
# Chosen on the dev period (6 months before the test window), never on the test
# period: regularised trees + conformal interval calibration (see backtest.py).
PARAMS = dict(
    objective="quantile", learning_rate=0.03, num_leaves=15, min_data_in_leaf=300,
    bagging_fraction=0.8, bagging_freq=1, feature_fraction=0.8, lambda_l2=5.0,
    cat_smooth=20, min_data_per_group=50, verbosity=-1, num_threads=0, seed=42,
)
NUM_ROUNDS = 300
CALIBRATE = True
WEIGHT_BY_PRICE = False
TARGET_COVERAGE = 0.80
CAL_DAYS = 60


def fit_quantiles(train: pd.DataFrame, target: str, categories: dict,
                  params: dict | None = None, rounds: int | None = None,
                  price_weight: bool = WEIGHT_BY_PRICE) -> dict:
    X = model_matrix(train, categories)
    y = train[target].to_numpy()
    w = None
    if price_weight:  # loss ~ rupee error (the metric) instead of relative error
        w = train["last_price"].to_numpy() / train["last_price"].mean()
    models = {}
    for q in QUANTILES:
        data = lgb.Dataset(X, y, weight=w, categorical_feature=CAT_FEATURES, free_raw_data=False)
        models[q] = lgb.train({**PARAMS, **(params or {}), "alpha": q}, data,
                              num_boost_round=rounds or NUM_ROUNDS)
    return models


def conformal_offsets(models: dict, cal: pd.DataFrame, target: str, categories: dict,
                      coverage: float = TARGET_COVERAGE) -> dict[str, float]:
    """Conformalized quantile regression: per crop, the amount (log space) to widen
    (or narrow, if negative) [q10, q90] so `coverage` of calibration rows fall inside."""
    X = model_matrix(cal, categories)
    lo, hi = models[QUANTILES[0]].predict(X), models[QUANTILES[-1]].predict(X)
    y = cal[target].to_numpy()
    score = np.maximum(lo - y, y - hi)
    out = {}
    for crop, idx in cal.groupby("crop").indices.items():
        n = len(idx)
        if n < 30:
            continue
        level = min(1.0, coverage * (1 + 1 / n))
        out[crop] = float(np.quantile(score[idx], level))
    return out


def fit_calibrated(train: pd.DataFrame, target: str, categories: dict,
                   cal_days: int = CAL_DAYS, gap_days: int = 9, **kw) -> dict:
    """Fit on train minus its last `cal_days` of origins, measure per-crop interval
    offsets on those days, then refit on all of train and attach the offsets.
    Uses only `train` (data before the backtest origin)."""
    cal_start = train["made_on"].max() - pd.Timedelta(days=cal_days)
    proper = train[train["made_on"] + pd.Timedelta(days=gap_days) < cal_start]
    cal = train[train["made_on"] >= cal_start]
    offsets = conformal_offsets(fit_quantiles(proper, target, categories, **kw), cal,
                                target, categories)
    models = fit_quantiles(train, target, categories, **kw)
    models["offsets"] = offsets
    return models


def order_quantiles(lo: np.ndarray, mid: np.ndarray, hi: np.ndarray):
    """Enforce low <= mid <= high row-wise (quantile crossing fix)."""
    s = np.sort(np.vstack([lo, mid, hi]), axis=0)
    return s[0], s[1], s[2]


def predict_prices(models: dict, df: pd.DataFrame, categories: dict):
    """-> (low, mid, high) in rupees, ordered."""
    X = model_matrix(df, categories)
    last = df["last_price"].to_numpy()
    lo, mid, hi = (models[q].predict(X) for q in QUANTILES)
    off = df["crop"].map(models.get("offsets", {})).fillna(0.0).to_numpy()
    lo, hi = lo - off, hi + off
    return order_quantiles(*(last * np.exp(v) for v in (lo, mid, hi)))


def importances(models_by_h: dict) -> pd.Series:
    """Mean normalised gain importance of the median models across horizons."""
    parts = []
    for models in models_by_h.values():
        b = models[0.5]
        g = pd.Series(b.feature_importance("gain"), index=b.feature_name())
        parts.append(g / g.sum())
    return pd.concat(parts, axis=1).mean(axis=1).sort_values(ascending=False)
