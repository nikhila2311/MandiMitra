"""Writes docs/model_card.md from the latest backtest (called by backtest/train)."""
from datetime import date
from pathlib import Path

import pandas as pd

from backtest import (COVERAGE_RANGE, MIN_FOLDS_WON, MIN_IMPROVEMENT_PCT, MOVE_THRESHOLD,
                      N_BOOT, RANGE_COVERAGE, RANGE_MAX_WIDTH_PCT, TEST_MONTHS, format_folds, format_table)
from dataset import (ELIGIBLE_MIN_OBS, HORIZONS, LAGS, MAX_STALENESS, TARGET_SLACK, WINDOWS)
from model import CAL_DAYS, NUM_ROUNDS, PARAMS

CARD = Path(__file__).resolve().parents[2] / "docs" / "model_card.md"


def render(metrics: pd.DataFrame, folds: pd.DataFrame, imp: pd.Series, stats: dict, version: str,
           calibrated: bool, fit_params: dict, rounds: int) -> str:
    n_dir = int((metrics["tier"] == "direction").sum())
    n_rng = int((metrics["tier"] == "range").sum())
    rlo, rhi = RANGE_COVERAGE
    top = "\n".join(f"{i + 1}. `{k}` — {v:.1%}" for i, (k, v) in enumerate(imp.head(10).items()))
    params = {**PARAMS, **fit_params}
    lo, hi = COVERAGE_RANGE
    return f"""# MandiMitra price forecast — model card

_Generated {date.today().isoformat()} by `data_pipeline/ml` · model version `{version}`._

> **Estimate only — not financial advice.** Forecasts are statistical estimates from
> past mandi prices. They are not guarantees. Farmers should decide based on their own
> situation (cash needs, storage, crop condition, local news).

## Data
- Source: `prices` table (Agmarknet via data.gov.in), Andhra Pradesh + Telangana,
  6 crops. Rows used: **{stats['rows']:,}** price rows, {stats['date_min']} → {stats['date_max']}.
- One series per (mandi, crop, variety). Daily value = modal price of the **FAQ** grade if
  reported that day, else the median modal across grades. Only reported days are kept
  (mandis skip Sundays/holidays).
- Eligible series: ≥ {ELIGIBLE_MIN_OBS} observations in the 365 days before the forecast
  day. Eligible series now: **{stats['series']}**; origin rows: {stats['origins']:,}.
- No arrivals (quantity) data — the `prices` table does not store it.

## Forecast definition
- Made on day D (evening, after D's prices are loaded). **Features use only prices dated
  ≤ D** (strictly before the first forecast day D+1); a leakage test checks this.
- Horizon h ∈ {{{', '.join(map(str, HORIZONS))}}} calendar days. Target = the first reported
  modal on D+h … D+h+{TARGET_SLACK}; otherwise no target (row not used for that h).
- A forecast is made only if the series has a price in the last {MAX_STALENESS} days.

## Features
- Last price (log), lags of the last {', '.join(map(str, LAGS[1:]))} observations (log ratio
  to last), rolling mean/std/min/max over {'/'.join(map(str, WINDOWS))} days (relative to
  last), observation counts, % change over 7/30 days, days since last report.
- Day of week, month; festival windows (Sankranti, Ugadi, Dasara/Diwali ±7 days, and
  "festival in the next 7 days"); crop harvest-month flag.
- Categorical: crop, crop+variety, district.
- Median modal of **other** mandis for the same crop+variety in the same district and in
  the same state (that day, carried forward ≤ 3 days), as a log ratio to last price.

## Models
- Baselines: **naive** (future = last price), **seasonal-naive** (price on the same weekday
  last week, i.e. D+h−7, if reported; else naive), **7-day moving average**.
- LightGBM, quantile objective for q10 / q50 / q90, one global model per horizon across
  all series; target = log(future / last price). Quantiles are sorted so low ≤ mid ≤ high.
- Parameters (fixed, chosen on a separate dev period, never on the test period):
  `{params}`, {rounds} rounds.
- Interval calibration: {'conformalized quantile regression — per crop, the q10–q90 band is widened/narrowed so 80% of the last ' + str(CAL_DAYS) + ' days of *training* data fall inside' if calibrated else 'none (raw q10/q90)'}.

## Evaluation (rolling origin, last {TEST_MONTHS} months)
Monthly origins; for each origin the models are trained only on rows whose target day is
before the origin, then predict every origin day in that month. MAE and MAPE are on the
price (₹/quintal); "best baseline" is the lowest-MAE baseline for that crop × horizon.
Coverage = share of actual prices inside [q10, q90] (target 80%); width = (high − low) / mid.

Also reported: a **95% bootstrap CI** of the improvement ({N_BOOT} resamples of forecasts,
model and baseline error kept paired), the number of **monthly folds** in which the model
beat the best baseline, and the **direction hit rate**: when the model's middle value
predicts a move larger than ±{MOVE_THRESHOLD:.0%}, how often the real price moved the same way
(a flat real price counts as a miss).

### Publish tiers
- **direction** — improvement ≥ {MIN_IMPROVEMENT_PCT:.0f}% vs the best baseline **and** lower
  CI bound > 0 **and** model better in ≥ {MIN_FOLDS_WON} of {TEST_MONTHS} folds **and**
  coverage {lo:.0%}–{hi:.0%}. The app shows the range and a sell/wait verdict.
- **range** — fails the direction gate but coverage is {rlo:.0%}–{rhi:.0%} **and** average
  interval width ≤ {RANGE_MAX_WIDTH_PCT:.0f}% of the price **and** the model is not significantly
  worse than the best baseline (upper CI bound > 0). The app shows only
  the likely range with "no clear up or down trend", no sell/wait verdict.
- **none** — everything else: the app shows "No reliable forecast".

<!-- BACKTEST:START -->
{format_table(metrics)}

**Tiers: {n_dir} direction, {n_rng} range, {len(metrics) - n_dir - n_rng} none (of {len(metrics)} crop × horizon).**

### Improvement % per monthly fold (model vs best baseline)
{format_folds(folds)}
<!-- BACKTEST:END -->

Caveat: forecasts from the same series on nearby days are correlated, so the bootstrap
CI (which resamples single forecasts) is somewhat too narrow; the fold count is the
cruder but more independent check.

### Top 10 features (mean gain share, q50 models)
{top}

## Limitations
- **Data gaps:** mandis report irregularly (holidays, missing uploads, late uploads on
  data.gov.in). Rows without a report within +2 days of the target day are not scored.
- **Variety names** are inconsistent across mandis ("Local", "Other", crop name as
  variety); the same physical variety may appear as separate series.
- **Data errors:** occasional mis-keyed prices (e.g. a 10× jump) remain and affect both
  training and scoring.
- Paddy prices are anchored by MSP procurement and change little; naive is hard to beat.
- Tomato/onion are perishable and very volatile; intervals are wide.
- History starts Dec 2023 (~3 years): each festival/season is seen only 2–3 times.
- The model does not know about weather, policy (export bans, MSP changes) or news.
- Estimate only, not financial advice.
"""


def write(metrics, folds, imp, stats, version, calibrated, fit_params, rounds) -> Path:
    CARD.parent.mkdir(parents=True, exist_ok=True)
    CARD.write_text(render(metrics, folds, imp, stats, version, calibrated, fit_params, rounds),
                    encoding="utf-8")
    return CARD
