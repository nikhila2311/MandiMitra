"""Daily job: latest AP/TS prices for our 6 crops -> Supabase.
Primary source: variety-wise resource; fallback: current-daily resource.
Fetches the last 7 days every run, so a day missed (laptop off) is caught up next
time; the upsert key makes re-fetching the same day a no-op (idempotent)."""
import argparse
import logging
import sys

from config import env
from normalize import normalize_all
from sources import fetch_latest

log = logging.getLogger("fetch_prices")

DEFAULT_DAYS = 7  # catch-up window


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--days", type=int, default=DEFAULT_DAYS,
                    help=f"look back this many days (default {DEFAULT_DAYS})")
    args = ap.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    import db
    sb = db.client()
    db.sync_crops(sb)
    run_id = db.start_run(sb, "fetch_prices")
    try:
        raws, source = fetch_latest(env("DATA_GOV_API_KEY"), args.days)
        rows, skipped = normalize_all(raws)
        log.info("source=%s raw=%d kept=%d skipped=%s", source, len(raws), len(rows), skipped)
        if not rows:
            raise RuntimeError("no usable rows after normalising")
        n = db.upsert_prices(sb, rows, source)
        db.finish_run(sb, run_id, "success", fetched=len(raws), upserted=n)
        log.info("upserted %d rows; latest date %s", n, max(r["arrival_date"] for r in rows))
        return 0
    except Exception as e:
        log.error("fetch failed: %s: %s", type(e).__name__, e)
        db.finish_run(sb, run_id, "failed", error=f"{type(e).__name__}: {e}")
        return 1


if __name__ == "__main__":
    sys.exit(main())
