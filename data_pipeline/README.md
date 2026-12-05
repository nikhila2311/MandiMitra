# data_pipeline (Module 1)

data.gov.in (Agmarknet) mandi prices for AP + Telangana, 6 crops → Supabase.

| Script | What it does |
|---|---|
| `src/check_freshness.py` | One small page per state from the variety-wise resource; prints latest date + commodity names. |
| `src/fetch_prices.py [--days 3]` | Daily job. Primary: variety-wise resource (per state × commodity × date). Fallback: current-daily resource. 100-row pages, 30 s timeout, 3 tries, then fails (exit 1) and logs to `fetch_runs`. |
| `src/geocode_mandis.py` | Nominatim (≤1 req/s, cached in `cache/geocode.json`) for `pending` mandis; writes `output/mandis_review.csv`. |
| `src/backfill_history.py --mode api` | Pages the variety-wise resource per state × commodity for the last 3 years. Resumable (`cache/backfill_progress.json`). |
| `src/backfill_history.py --mode csv [--dry-run] [--state "Telangana"]` | Loads manual exports from `raw_history/`. |

Crop ↔ Agmarknet names live in `src/crops.py` (keep in sync with the `crops` table).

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
