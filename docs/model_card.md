# MandiMitra price forecast — model card

_Generated 2026-12-07 by `data_pipeline/ml` · model version `lgbm-q-20261207`._

> **Estimate only — not financial advice.** Forecasts are statistical estimates from
> past mandi prices. They are not guarantees. Farmers should decide based on their own
> situation (cash needs, storage, crop condition, local news).

## Data
- Source: `prices` table (Agmarknet via data.gov.in), Andhra Pradesh + Telangana,
  6 crops. Rows used: **101,919** price rows, 2023-12-07 → 2026-12-05.
- One series per (mandi, crop, variety). Daily value = modal price of the **FAQ** grade if
  reported that day, else the median modal across grades. Only reported days are kept
  (mandis skip Sundays/holidays).
- Eligible series: ≥ 60 observations in the 365 days before the forecast
  day. Eligible series now: **164**; origin rows: 94,409.
- No arrivals (quantity) data — the `prices` table does not store it.

## Forecast definition
- Made on day D (evening, after D's prices are loaded). **Features use only prices dated
  ≤ D** (strictly before the first forecast day D+1); a leakage test checks this.
- Horizon h ∈ {1, 3, 5, 7} calendar days. Target = the first reported
  modal on D+h … D+h+2; otherwise no target (row not used for that h).
- A forecast is made only if the series has a price in the last 7 days.

## Features
- Last price (log), lags of the last 2, 3, 5, 10 observations (log ratio
  to last), rolling mean/std/min/max over 7/14/30 days (relative to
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
  `{'objective': 'quantile', 'learning_rate': 0.03, 'num_leaves': 15, 'min_data_in_leaf': 300, 'bagging_fraction': 0.8, 'bagging_freq': 1, 'feature_fraction': 0.8, 'lambda_l2': 5.0, 'cat_smooth': 20, 'min_data_per_group': 50, 'verbosity': -1, 'num_threads': 0, 'seed': 42}`, 300 rounds.
- Interval calibration: conformalized quantile regression — per crop, the q10–q90 band is widened/narrowed so 80% of the last 60 days of *training* data fall inside.

## Evaluation (rolling origin, last 6 months)
Monthly origins; for each origin the models are trained only on rows whose target day is
before the origin, then predict every origin day in that month. MAE and MAPE are on the
price (₹/quintal); "best baseline" is the lowest-MAE baseline for that crop × horizon.
Coverage = share of actual prices inside [q10, q90] (target 80%); width = (high − low) / mid.

Also reported: a **95% bootstrap CI** of the improvement (2000 resamples of forecasts,
model and baseline error kept paired), the number of **monthly folds** in which the model
beat the best baseline, and the **direction hit rate**: when the model's middle value
predicts a move larger than ±1%, how often the real price moved the same way
(a flat real price counts as a miss).

### Publish tiers
- **direction** — improvement ≥ 5% vs the best baseline **and** lower
  CI bound > 0 **and** model better in ≥ 4 of 6 folds **and**
  coverage 70%–90%. The app shows the range and a sell/wait verdict.
- **range** — fails the direction gate but coverage is 75%–90% **and** average
  interval width ≤ 25% of the price **and** the model is not significantly
  worse than the best baseline (upper CI bound > 0). The app shows only
  the likely range with "no clear up or down trend", no sell/wait verdict.
- **none** — everything else: the app shows "No reliable forecast".

<!-- BACKTEST:START -->
| Crop | h | n | MAE model / best baseline ₹ | Improvement % | 95% CI | Folds won | Hit rate (calls) | MAPE % | Coverage | Width % | Tier |
|---|---|---|---|---|---|---|---|---|---|---|---|
| cotton | 1 | 1924 | 110 / 115 (naive) | +4.9 | +1.7 … +8.1 | 5/6 | 69% (103) | 1.3 | 85% | 4.7 | range |
| cotton | 3 | 1870 | 138 / 144 (naive) | +3.6 | +0.2 … +7.0 | 5/6 | 55% (220) | 1.6 | 84% | 6.1 | range |
| cotton | 5 | 1816 | 165 / 173 (naive) | +4.9 | +1.2 … +8.5 | 4/6 | 58% (246) | 2.0 | 85% | 7.6 | range |
| cotton | 7 | 1761 | 186 / 193 (naive) | +3.2 | -0.4 … +6.6 | 3/6 | 52% (219) | 2.2 | 87% | 9.2 | range |
| groundnut | 1 | 2048 | 450 / 474 (ma7) | +5.0 | +2.7 … +7.3 | 6/6 | 75% (921) | 6.8 | 85% | 19.8 | direction |
| groundnut | 3 | 1999 | 463 / 488 (ma7) | +5.1 | +2.7 … +7.5 | 6/6 | 72% (959) | 7.0 | 84% | 21.1 | direction |
| groundnut | 5 | 1949 | 487 / 504 (ma7) | +3.3 | +0.9 … +5.6 | 5/6 | 72% (948) | 7.4 | 86% | 22.8 | range |
| groundnut | 7 | 1904 | 505 / 521 (ma7) | +3.0 | +0.5 … +5.3 | 5/6 | 69% (1027) | 7.6 | 84% | 24.4 | range |
| onion | 1 | 1568 | 140 / 133 (naive) | -5.5 | -9.1 … -1.8 | 2/6 | 52% (448) | 4.4 | 86% | 14.9 | none |
| onion | 3 | 1530 | 182 / 173 (naive) | -5.4 | -9.1 … -1.9 | 3/6 | 41% (610) | 5.5 | 86% | 21.0 | none |
| onion | 5 | 1495 | 222 / 210 (naive) | -5.6 | -8.4 … -3.1 | 2/6 | 42% (631) | 6.5 | 84% | 27.3 | none |
| onion | 7 | 1461 | 255 / 244 (naive) | -4.5 | -6.9 … -2.3 | 2/6 | 45% (574) | 7.4 | 85% | 34.5 | none |
| paddy | 1 | 7867 | 53 / 57 (naive) | +7.0 | +4.5 … +9.5 | 6/6 | 63% (1052) | 2.0 | 86% | 5.6 | direction |
| paddy | 3 | 7579 | 62 / 66 (naive) | +5.8 | +3.7 … +7.9 | 6/6 | 59% (1165) | 2.2 | 85% | 6.4 | direction |
| paddy | 5 | 7297 | 69 / 73 (naive) | +5.1 | +3.1 … +7.1 | 5/6 | 60% (1221) | 2.5 | 84% | 7.0 | direction |
| paddy | 7 | 7021 | 77 / 79 (naive) | +3.0 | +0.9 … +4.8 | 4/6 | 56% (1343) | 2.7 | 82% | 7.5 | range |
| red_chilli | 1 | 2415 | 744 / 801 (naive) | +7.0 | +4.3 … +9.8 | 6/6 | 59% (541) | 4.4 | 79% | 13.1 | direction |
| red_chilli | 3 | 2370 | 835 / 888 (ma7) | +5.9 | +3.8 … +8.2 | 6/6 | 62% (678) | 4.9 | 78% | 15.2 | direction |
| red_chilli | 5 | 2343 | 940 / 975 (ma7) | +3.6 | +1.2 … +5.8 | 5/6 | 62% (720) | 5.6 | 79% | 16.5 | range |
| red_chilli | 7 | 2305 | 1027 / 1070 (ma7) | +4.1 | +2.0 … +6.1 | 5/6 | 60% (744) | 6.1 | 78% | 18.5 | range |
| tomato | 1 | 4835 | 188 / 188 (naive) | -0.1 | -1.2 … +1.0 | 3/6 | 47% (1567) | 10.1 | 79% | 33.9 | none |
| tomato | 3 | 4761 | 285 / 289 (naive) | +1.6 | +0.4 … +2.8 | 4/6 | 51% (2364) | 15.6 | 79% | 51.1 | none |
| tomato | 5 | 4689 | 351 / 357 (naive) | +1.8 | +0.9 … +2.7 | 4/6 | 51% (3033) | 19.5 | 79% | 62.6 | none |
| tomato | 7 | 4616 | 400 / 413 (naive) | +3.2 | +2.2 … +4.3 | 4/6 | 53% (3476) | 22.2 | 80% | 71.6 | none |

**Tiers: 7 direction, 9 range, 8 none (of 24 crop × horizon).**

### Improvement % per monthly fold (model vs best baseline)
| Crop | h | Jun 2026 | Jul 2026 | Aug 2026 | Sep 2026 | Oct 2026 | Nov 2026 |
|---|---|---|---|---|---|---|---|
| cotton | 1 | +12.2 | +14.3 | +7.8 | -1.7 | +1.4 | +1.6 |
| cotton | 3 | +16.5 | +9.7 | +7.3 | +2.3 | -3.7 | +1.6 |
| cotton | 5 | +24.6 | +8.3 | +11.6 | -2.2 | -1.9 | +1.5 |
| cotton | 7 | +26.3 | +1.6 | +10.5 | -1.8 | -4.3 | -0.6 |
| groundnut | 1 | +6.1 | +5.8 | +4.9 | +0.5 | +4.8 | +7.3 |
| groundnut | 3 | +2.7 | +9.0 | +5.1 | +1.8 | +6.7 | +5.6 |
| groundnut | 5 | +1.7 | +10.7 | +8.4 | +2.9 | -0.4 | +2.5 |
| groundnut | 7 | +4.6 | +10.5 | +1.8 | +5.1 | -1.7 | +1.4 |
| onion | 1 | -9.5 | +12.5 | -9.6 | +2.7 | -4.0 | -16.4 |
| onion | 3 | -16.8 | +18.0 | -4.7 | +1.4 | +1.0 | -22.9 |
| onion | 5 | -4.9 | +3.3 | -2.1 | +1.9 | -1.8 | -22.8 |
| onion | 7 | -5.0 | +9.2 | -4.6 | +0.2 | -2.7 | -12.2 |
| paddy | 1 | +12.2 | +11.5 | +3.0 | +13.0 | +4.6 | +0.2 |
| paddy | 3 | +8.4 | +13.0 | +1.7 | +14.4 | +0.2 | +3.6 |
| paddy | 5 | +10.4 | +10.0 | +2.5 | +13.1 | -0.7 | +3.3 |
| paddy | 7 | +7.9 | +3.7 | +3.6 | +12.1 | -2.2 | -0.3 |
| red_chilli | 1 | +8.1 | +4.0 | +6.1 | +4.2 | +7.3 | +8.9 |
| red_chilli | 3 | +11.7 | +17.1 | +6.6 | +4.6 | +4.3 | +0.9 |
| red_chilli | 5 | +6.3 | +11.0 | +3.2 | +6.6 | +2.7 | -2.2 |
| red_chilli | 7 | +9.0 | +10.6 | +3.4 | +7.3 | +6.4 | -6.0 |
| tomato | 1 | -2.1 | +2.1 | +1.9 | -5.6 | +2.0 | -0.2 |
| tomato | 3 | -3.4 | +1.8 | +6.3 | -4.3 | +6.5 | +0.0 |
| tomato | 5 | -3.5 | +0.9 | +4.3 | -2.5 | +5.9 | +2.3 |
| tomato | 7 | -9.0 | +2.8 | +6.9 | -3.6 | +8.7 | +5.7 |
<!-- BACKTEST:END -->

Caveat: forecasts from the same series on nearby days are correlated, so the bootstrap
CI (which resamples single forecasts) is somewhat too narrow; the fold count is the
cruder but more independent check.

### Top 10 features (mean gain share, q50 models)
1. `std14_rel` — 75.2%
2. `std30_rel` — 10.4%
3. `std7_rel` — 4.2%
4. `crop_variety` — 1.5%
5. `max14_lr` — 1.5%
6. `district` — 1.0%
7. `mean14_lr` — 0.9%
8. `min14_lr` — 0.8%
9. `lag2_lr` — 0.7%
10. `n_obs7` — 0.5%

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
