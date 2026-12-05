"""Historical backfill (default last 3 years) for the 6 crops in AP/TS into
`prices` (same upsert key as the daily job).

  --mode api  Page through the variety-wise resource per (state, commodity),
              keeping rows in the date range. Resumable: progress saved in
              cache/backfill_progress.json. Stops at the first source failure.
  --mode csv  Load manually downloaded files from data_pipeline/raw_history/
              (Agmarknet / CEDA exports saved as CSV). See README.
"""
import argparse
import json
import logging
import re
import sys
from datetime import date, timedelta
from pathlib import Path

import pandas as pd

from config import CACHE_DIR, RAW_HISTORY_DIR, RES_VARIETY, STATES, env
from datagov import PAGE_SIZE, make_fetcher
from normalize import norm_state, normalize_all, parse_date
from sources import all_commodity_names

log = logging.getLogger("backfill")
PROGRESS = CACHE_DIR / "backfill_progress.json"

# CSV header (lower-case, letters only) -> canonical field
HEADER_MAP = {
    "state": "state", "statename": "state",
    "district": "district", "districtname": "district",
    "market": "market", "marketname": "market",
    "commodity": "commodity", "commodityname": "commodity",
    "variety": "variety", "grade": "grade",
    "minprice": "min_price", "minpricersquintal": "min_price", "minimumprice": "min_price",
    "maxprice": "max_price", "maxpricersquintal": "max_price", "maximumprice": "max_price",
    "modalprice": "modal_price", "modalpricersquintal": "modal_price",
    "arrivaldate": "arrival_date", "pricedate": "arrival_date", "reporteddate": "arrival_date",
    "date": "arrival_date",
}


def map_headers(cols) -> dict:
    out = {}
    for c in cols:
        key = re.sub(r"[^a-z]", "", str(c).lower())
        if key in HEADER_MAP and HEADER_MAP[key] not in out.values():
            out[c] = HEADER_MAP[key]
    return out


def state_from_filename(name: str) -> str | None:
    n = name.lower()
    if "andhra" in n or re.search(r"(^|[^a-z])ap([^a-z]|$)", n):
        return "Andhra Pradesh"
    if "telangana" in n or re.search(r"(^|[^a-z])ts([^a-z]|$)", n):
        return "Telangana"
    return None


def read_history_csv(path: Path, default_state: str | None = None) -> list[dict]:
    """Return raw records (canonical keys) from one export file."""
    df = pd.read_csv(path, dtype=str, keep_default_na=False, encoding_errors="replace")
    cols = map_headers(df.columns)
    df = df[list(cols)].rename(columns=cols)
    missing = {"district", "market", "commodity", "modal_price", "arrival_date"} - set(df.columns)
    if missing:
        raise ValueError(f"{path.name}: missing columns {sorted(missing)}")
    if "state" not in df.columns:
        st = default_state or state_from_filename(path.name)
        if not st:
            raise ValueError(f"{path.name}: no State column; put 'andhra' or 'telangana' in the filename")
        df["state"] = st
    return df.to_dict("records")


def in_range(rows: list[dict], start: date, end: date) -> list[dict]:
    return [r for r in rows if start.isoformat() <= r["arrival_date"] <= end.isoformat()]


def load_csvs(folder: Path, start: date, end: date, state: str | None) -> tuple[list[dict], dict]:
    raws = []
    files = sorted(p for p in folder.glob("**/*.csv"))
    for f in files:
        recs = read_history_csv(f, state)
        log.info("%s: %d records", f.name, len(recs))
        raws += recs
    rows, skipped = normalize_all(raws)
    return in_range(rows, start, end), skipped


def api_backfill(sb, api_key: str, start: date, end: date, max_pages: int) -> int:
    import db
    prog = json.loads(PROGRESS.read_text()) if PROGRESS.exists() else {}
    fetch = make_fetcher(api_key, RES_VARIETY)
    total = 0
    for st in STATES:
        for com in all_commodity_names():
            key = f"{st}|{com}"
            offset = prog.get(key, 0)
            if offset == -1:
                continue
            for _ in range(max_pages):
                data = fetch({"State": st, "Commodity": com}, offset, PAGE_SIZE)  # raises on failure
                recs = data.get("records") or []
                rows, _ = normalize_all(recs)
                rows = in_range(rows, start, end)
                if rows:
                    total += db.upsert_prices(sb, rows, "datagov_variety_history")
                offset = offset + len(recs) if len(recs) == PAGE_SIZE else -1
                prog[key] = offset
                CACHE_DIR.mkdir(parents=True, exist_ok=True)
                PROGRESS.write_text(json.dumps(prog))
                if offset == -1:
                    break
            log.info("%s: offset %s, upserted so far %d", key, prog.get(key), total)
    return total


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=["api", "csv"], required=True)
    ap.add_argument("--years", type=float, default=3)
    ap.add_argument("--dir", default=str(RAW_HISTORY_DIR))
    ap.add_argument("--state", help="state for CSVs without a State column")
    ap.add_argument("--max-pages", type=int, default=500, help="api mode: pages per state/commodity per run")
    ap.add_argument("--dry-run", action="store_true", help="csv mode: parse only, no DB writes")
    a = ap.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    end = date.today()
    start = end - timedelta(days=int(a.years * 365))
    if a.state and not norm_state(a.state):
        raise SystemExit("--state must be Andhra Pradesh or Telangana")

    if a.mode == "csv":
        rows, skipped = load_csvs(Path(a.dir), start, end, norm_state(a.state) if a.state else None)
        log.info("csv: %d rows in %s..%s, skipped %s", len(rows), start, end, skipped)
        if a.dry_run or not rows:
            return 0 if rows or a.dry_run else 1
    import db
    sb = db.client()
    run_id = db.start_run(sb, f"backfill_{a.mode}")
    try:
        if a.mode == "csv":
            n = db.upsert_prices(sb, rows, "agmarknet_csv")
        else:
            n = api_backfill(sb, env("DATA_GOV_API_KEY"), start, end, a.max_pages)
        db.finish_run(sb, run_id, "success", upserted=n)
        log.info("backfill upserted %d rows", n)
        return 0
    except Exception as e:
        log.error("backfill failed: %s: %s", type(e).__name__, e)
        db.finish_run(sb, run_id, "failed", error=f"{type(e).__name__}: {e}")
        return 1


if __name__ == "__main__":
    sys.exit(main())
