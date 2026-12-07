# data_pipeline (Module 1)

data.gov.in (Agmarknet) mandi prices for AP + Telangana, 6 crops → Supabase.

| Script | What it does |
|---|---|
| `src/check_freshness.py` | One page per state (newest first) from the variety-wise resource; prints latest date + commodity names. |
| `src/seed_mandis.py [--dry-run]` | Module 8: makes sure ~32 major AP/TS markets exist (exact Agmarknet spellings); inserts only ones the real data lacks, then geocodes them. Safe to re-run. |
| `src/fetch_prices.py [--days 3]` | Daily job. Primary: variety-wise resource, one query per state × day (`Arrival_Date` filter, dd-MM-yyyy), filtered to our crops locally. Fallback: current-daily resource. 1000-row pages, 30 s timeout, 3 tries, then fails (exit 1) and logs to `fetch_runs`. |
| `src/geocode_mandis.py` | Nominatim (≤1 req/s, cached in `cache/geocode.json`) for `pending` mandis; writes `output/mandis_review.csv`. |
| `src/backfill_history.py --mode api` | Pages the variety-wise resource per state × district × commodity, newest first (`sort[Arrival_Date]=desc`), until rows are older than 3 years. Resumable (`cache/backfill_progress_v2.json`). |
| `src/backfill_history.py --mode api_days --state Telangana --district Nalgonda --from 2023-12-07 --to 2024-01-23` | Gap filler, one query per day, for a district whose newest-first paging hit the 10,000-record window. |
| `src/merge_mandis.py [--apply]` | Dry run by default: plans merging duplicate mandis from district splits (old → new district, plus listed spelling fixes). `--apply` = one `merge_mandis()` call = one transaction. Needs `004_mandi_merge.sql`. |
| `src/geocode_mandis.py [--recheck]` | Geocodes `pending` mandis; `--recheck` also retries `needs_review` (updated only if they become `ok`). |
| `src/backfill_history.py --mode csv [--dry-run] [--state "Telangana"]` | Loads manual exports from `raw_history/`. |

Crop ↔ Agmarknet names live in `src/crops.py` (keep in sync with the `crops` table).

## API notes
- data.gov.in stalls the default `python-requests` User-Agent until timeout; `datagov.py` sends a browser-like UA + `Accept: application/json`.
- Field ids are capitalised (`State`, `District`, `Market`, `Commodity`, `Arrival_Date`, `Modal_Price`…). Filter dates are `dd-MM-yyyy`; records return `dd/mm/yyyy`.
- Market names arrive as `X APMC`; stored as `X`.
- Prices come as strings in older records and as numbers in recent ones; `parse_price` takes both.
- Variety is part of every price row's key (Guntur chilli on one day: Red ₹27,500 vs White ₹15,500) - never average across varieties.
- Districts: history rows use pre-split districts (TS 2016, AP 2022), current rows the new ones. The same market therefore appeared twice (e.g. `Kesamudram | Warangal` and `Kesamudram | Mahabubabad`). `merge_mandis.py` keeps the current-district mandi and stores the old spelling in `mandi_aliases`; `db.ensure_mandis` resolves aliases, so re-running history never re-creates a duplicate. Add new splits/spellings to `LINEAGE` (config.py) or `OVERRIDES` (merge_mandis.py).
- There is no `Kamareddy` district in Agmarknet: its markets (Banswada, Bichkunda, Madnoor, Pitlam, Yellareddy) are filed under Nizamabad.
- Some combinations exceed the API's 10,000-record paging window in 3 years (Nalgonda paddy); the backfill logs them and `--mode api_days` fills the rest.

## Manual history download (if the API can't serve history)
Save each export as **CSV** into `data_pipeline/raw_history/`, with the state in the
filename (e.g. `andhra_dry_chillies_2023-2026.csv`, `telangana_cotton_2023-2026.csv`)
unless the file already has a State column.

1. **CEDA Ashoka Agmarknet portal** (https://agmarknet.ceda.ashoka.edu.in) — choose
   Commodity, State = Andhra Pradesh (then Telangana), all districts/markets,
   date range = last 3 years, prices (not arrivals); download CSV.
2. **Agmarknet** (https://agmarknet.gov.in) — price report, commodity-wise, same filters;
   export and re-save as CSV if it comes as .xls.

Commodities: `Dry Chillies`, `Cotton`, `Paddy(Dhan)(Common)`, `Groundnut`, `Tomato`, `Onion`
(12 downloads = 6 crops × 2 states). The loader accepts headers such as
`District Name, Market Name, Commodity, Variety, Grade, Min/Max/Modal Price (Rs./Quintal), Price Date`
and dates like `15 Jan 2024`, `15-Jan-2024`, `15/01/2024`, `2024-01-15`.
Then: `python src/backfill_history.py --mode csv --dry-run` → check counts → run without `--dry-run`.

## Tests
`python -m pytest data_pipeline/tests -q` (no network).

## Price forecasts (Module 6, `ml/`)
- `ml/train.py` (weekly, Sundays): refreshes `cache/ml/prices.parquet` from Supabase,
  runs the 6-month rolling-origin backtest, sets each crop × horizon tier
  (`direction` / `range` / `none`), retrains on all data, saves `models/current/`
  (gitignored), upserts `forecast_metrics` and rewrites `docs/model_card.md`.
  `--no-db` skips Supabase writes.
- `ml/predict.py` (daily, after the fetch): forecasts 1/3/5/7 days for every eligible
  series with a price in the last 7 days and upserts only published tiers into
  `forecasts` (idempotent). `--dry-run` prints a summary only.
- `ml/backtest.py --period dev` is for method choices (6 months *before* the test
  window); `--period test --from-preds` re-summarises saved predictions.
- Scheduled by `scripts/daily_job.ps1` (fetch → Sunday train → predict), registered by
  `scripts/register_daily_task.ps1`. Logs: `logs/{fetch,train,predict}_YYYY-MM-DD.log`.
