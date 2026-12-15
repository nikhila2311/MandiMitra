"""Module 6 dataset: one daily series per (mandi, crop, variety), features and targets.

Timing convention (used everywhere, incl. predict.py):
  * A forecast is *made on* calendar day D (the evening job, after D's prices are in).
  * Features use only price data dated <= D, i.e. strictly before the first forecast
    day D+1. The leakage test checks this by truncating the data after D.
  * Horizon h = h calendar days after D. Target = the first reported modal on
    D+h, D+h+1 or D+h+2 (mandis skip Sundays/holidays); otherwise no target.
  * Origins are calendar days with a report in the last 7 days (D included), so the
    daily job can forecast on Sundays too ("days since last report" captures that).
"""
from datetime import date

import numpy as np
import pandas as pd

HORIZONS = (1, 3, 5, 7)
TARGET_SLACK = 2          # target = next report within +2 days of D+h
MAX_STALENESS = 7         # origin needs a report within the last 7 days
ELIGIBLE_MIN_OBS = 60     # >= 60 observations in the last 365 days
LAGS = (1, 2, 3, 5, 10)   # k-th most recent observation (1 = last price)
WINDOWS = (7, 14, 30)
PEER_FFILL_DAYS = 3
SERIES_KEY = ["mandi_id", "crop", "variety"]

# Approximate festival dates (AP/TS calendar). Sankranti is fixed (Jan 13-16).
UGADI = ["2024-04-09", "2025-03-30", "2026-03-19", "2027-04-07"]
DASARA = ["2023-10-24", "2024-10-12", "2025-10-02", "2026-10-20", "2027-10-09"]
DIWALI = ["2023-11-12", "2024-10-31", "2025-10-20", "2026-11-08", "2027-10-29"]
FESTIVAL_WINDOW = 7       # days either side
# Main harvest / arrival months in AP+TS per crop.
HARVEST_MONTHS = {
    "red_chilli": {1, 2, 3, 4},
    "cotton": {10, 11, 12, 1},
    "paddy": {10, 11, 12, 3, 4, 5},
    "groundnut": {9, 10, 11, 3, 4},
    "tomato": {12, 1, 2, 6, 7},
    "onion": {8, 9, 10, 11},
}

CAT_FEATURES = ["crop", "crop_variety", "district"]
NUM_FEATURES = (
    ["log_last", "days_since_last", "dow", "month"]
    + [f"lag{k}_lr" for k in LAGS[1:]]
    + [f"{s}{w}_{t}" for w in WINDOWS for s, t in
       (("mean", "lr"), ("std", "rel"), ("min", "lr"), ("max", "lr"))]
    + [f"n_obs{w}" for w in WINDOWS]
    + ["pct7", "pct30", "peer_district_lr", "peer_state_lr", "n_obs365",
       "sankranti", "ugadi", "dasara_diwali", "festival_next7", "harvest"]
)
FEATURES = NUM_FEATURES + CAT_FEATURES


# ---------- daily observations ----------

def daily_observations(prices: pd.DataFrame) -> pd.DataFrame:
    """One modal per series per reported day: FAQ grade if present, else the median."""
    p = prices.copy()
    p["is_faq"] = p["grade"].eq("FAQ")
    keys = SERIES_KEY + ["date"]
    faq = p[p["is_faq"]].groupby(keys, as_index=False)["modal"].median()
    rest = p[~p.set_index(keys).index.isin(faq.set_index(keys).index)]
    other = rest.groupby(keys, as_index=False)["modal"].median()
    obs = pd.concat([faq, other], ignore_index=True)
    meta = p.drop_duplicates("mandi_id")[["mandi_id", "district", "state"]]
    obs = obs.merge(meta, on="mandi_id", how="left")
    return obs.sort_values(keys).reset_index(drop=True)


def peer_median(obs: pd.DataFrame, group: list[str]) -> pd.Series:
    """Median modal of the *other* mandis in the same group on the same day
    (NaN when the mandi is alone). Vectorised: sort, then skip own rank."""
    keys = group + ["date"]
    o = obs[keys + ["modal"]].copy()
    o["_i"] = np.arange(len(o))
    o = o.sort_values(keys + ["modal"], kind="mergesort")
    gid = o.groupby(keys, sort=False).ngroup().to_numpy()
    vals = o["modal"].to_numpy()
    start = np.r_[0, np.flatnonzero(np.diff(gid)) + 1]
    sizes = np.diff(np.r_[start, len(o)])
    st = np.repeat(start, sizes)
    n = np.repeat(sizes, sizes)
    rank = np.arange(len(o)) - st
    m = n - 1
    lo, hi = (m - 1) // 2, m // 2

    def pick(j):
        idx = st + j + (j >= rank)
        return vals[np.clip(idx, 0, len(vals) - 1)]

    med = np.where(n > 1, (pick(lo) + pick(hi)) / 2.0, np.nan)
    out = np.empty(len(o))
    out[o["_i"].to_numpy()] = med
    return pd.Series(out, index=obs.index)


# ---------- calendar ----------

def _near(days: pd.DatetimeIndex, dates: list[str], before: int, after: int) -> np.ndarray:
    d = days.values.astype("datetime64[D]")
    flag = np.zeros(len(d), dtype=bool)
    for x in np.array(dates, dtype="datetime64[D]"):
        delta = (d - x).astype(int)
        flag |= (delta >= -before) & (delta <= after)
    return flag


def _sankranti_dates(days: pd.DatetimeIndex) -> list[str]:
    return [f"{y}-01-14" for y in range(days.year.min() - 1, days.year.max() + 2)]


def calendar_features(days: pd.DatetimeIndex, crop: str) -> pd.DataFrame:
    w = FESTIVAL_WINDOW
    sank = _sankranti_dates(days)
    out = pd.DataFrame(index=days)
    out["dow"] = days.day_of_week
    out["month"] = days.month
    out["sankranti"] = _near(days, sank, w, 3).astype(np.int8)
    out["ugadi"] = _near(days, UGADI, w, 3).astype(np.int8)
    out["dasara_diwali"] = _near(days, DASARA + DIWALI, w, 3).astype(np.int8)
    # a festival starts within the next 7 days (calendar is known in advance)
    out["festival_next7"] = _near(days, sank + UGADI + DASARA + DIWALI, 7, -1).astype(np.int8)
    out["harvest"] = days.month.isin(HARVEST_MONTHS.get(crop, set())).astype(np.int8)
    return out


# ---------- per-series grid ----------

def _series_frame(g: pd.DataFrame, end: pd.Timestamp | None) -> pd.DataFrame:
    """Calendar-day grid for one series: features at each origin day D (data <= D),
    targets and baselines for each horizon."""
    obs = g.set_index("date")
    last_day = max(obs.index.max(), end) if end is not None else obs.index.max()
    days = pd.date_range(obs.index.min(), last_day, freq="D")
    s = obs["modal"].reindex(days)
    reported = s.notna()

    f = pd.DataFrame(index=days)
    last = s.ffill()
    f["last_price"] = last
    pos = np.arange(len(days))
    last_pos = pd.Series(np.where(reported, pos, np.nan), index=days).ffill()
    f["days_since_last"] = pos - last_pos.to_numpy()
    f["last_date"] = days - pd.to_timedelta(f["days_since_last"], unit="D")
    f["log_last"] = np.log(last)

    # k-th most recent observation
    vals = s[reported].to_numpy()
    k_idx = reported.cumsum().to_numpy() - 1  # index into vals of the last obs
    for k in LAGS[1:]:
        j = k_idx - (k - 1)
        lag = np.where(j >= 0, vals[np.clip(j, 0, None)] if len(vals) else np.nan, np.nan)
        f[f"lag{k}_lr"] = np.log(lag / last.to_numpy())

    for w in WINDOWS:
        r = s.rolling(w, min_periods=1)
        f[f"mean{w}_lr"] = np.log(r.mean() / last)
        f[f"std{w}_rel"] = r.std() / last
        f[f"min{w}_lr"] = np.log(r.min() / last)
        f[f"max{w}_lr"] = np.log(r.max() / last)
        f[f"n_obs{w}"] = reported.astype(int).rolling(w, min_periods=1).sum()
    f["n_obs365"] = reported.astype(int).rolling(365, min_periods=1).sum()
    f["pct7"] = last / last.shift(7) - 1
    f["pct30"] = last / last.shift(30) - 1

    for col, name in (("peer_district", "peer_district_lr"), ("peer_state", "peer_state_lr")):
        peer = obs[col].reindex(days).ffill(limit=PEER_FFILL_DAYS)
        f[name] = np.log(peer / last)

    f = f.join(calendar_features(days, g["crop"].iat[0]))

    # baselines + targets
    f["ma7"] = s.rolling(7, min_periods=1).mean().fillna(last)  # no report in 7 days -> naive
    ahead = s.bfill(limit=TARGET_SLACK)
    for h in HORIZONS:
        f[f"target_price_h{h}"] = ahead.shift(-h)
        f[f"target_h{h}"] = np.log(f[f"target_price_h{h}"] / last)
        seas = s.shift(7 - h)  # same weekday last week (D+h-7 <= D)
        f[f"snaive_h{h}"] = seas.fillna(last)
    return f


def build_frame(prices: pd.DataFrame, end: date | str | None = None,
                eligible_only: bool = True) -> pd.DataFrame:
    """All origin rows (one per series per calendar day with a report in the last
    MAX_STALENESS days). `end` extends grids to that day (for today's forecast)."""
    obs = daily_observations(prices)
    obs["peer_district"] = peer_median(obs, ["crop", "variety", "state", "district"])
    obs["peer_state"] = peer_median(obs, ["crop", "variety", "state"])
    end_ts = pd.Timestamp(end) if end is not None else None
    if end_ts is not None:
        obs = obs[obs["date"] <= end_ts]

    frames = []
    for key, g in obs.groupby(SERIES_KEY, sort=True):
        if eligible_only and len(g) < ELIGIBLE_MIN_OBS:
            continue
        f = _series_frame(g, end_ts)
        f["mandi_id"], f["crop"], f["variety"] = key
        f["district"] = g["district"].iat[0]
        f["state"] = g["state"].iat[0]
        frames.append(f)
    if not frames:
        return pd.DataFrame()
    df = pd.concat(frames).rename_axis("made_on").reset_index()
    df = df[df["days_since_last"] <= MAX_STALENESS]
    if eligible_only:
        df = df[df["n_obs365"] >= ELIGIBLE_MIN_OBS]
    df["crop_variety"] = df["crop"] + "|" + df["variety"]
    return df.reset_index(drop=True)


def make_categories(df: pd.DataFrame) -> dict[str, list[str]]:
    return {c: sorted(df[c].dropna().unique().tolist()) for c in CAT_FEATURES}


def model_matrix(df: pd.DataFrame, categories: dict[str, list[str]]) -> pd.DataFrame:
    X = df[NUM_FEATURES].astype(float).copy()
    for c in CAT_FEATURES:
        X[c] = pd.Categorical(df[c], categories=categories[c])
    return X
