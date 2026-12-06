"""Module 8 Step 1: make sure ~29 major AP + TS agricultural markets exist so truck
pooling has destinations.

Every (market, district) below is spelled exactly as the live variety-wise resource
returns it (checked 2026-12-06; market 'X APMC' is stored as 'X'), and goes through
the same norm_name() + (name, district, state) key as fetch_prices / backfill.
Markets the real fetch already created are skipped; only missing ones are inserted
(as of 2026-12-06 that is just Anantapur, which trades none of our 6 crops).
Safe to re-run.

    python data_pipeline/src/seed_mandis.py [--dry-run] [--no-geocode]
"""
import argparse
import logging
import sys

import requests

from normalize import norm_name, norm_state

log = logging.getLogger("seed_mandis")

AP, TS = "Andhra Pradesh", "Telangana"

# (Agmarknet market, Agmarknet district, state, district name Nominatim uses for
#  the geocode sanity check, or None if the same)
SEED = [
    ("Guntur", "Guntur", AP, None),
    ("Narasaraopet", "Palnadu", AP, None),
    ("Chilakaluripet", "Palnadu", AP, None),
    ("Nellore", "SPSR Nellore", AP, "Sri Potti Sriramulu Nellore"),
    ("Vijayawada", "NTR", AP, None),
    ("Kurnool", "Kurnool", AP, None),
    ("Adoni", "Kurnool", AP, None),
    ("Yemmiganur", "Kurnool", AP, None),
    ("Pattikonda", "Kurnool", AP, None),
    ("Ongole", "Prakasam", AP, None),
    ("Tadepalligudem", "West Godavari", AP, None),
    ("Rajahmundry", "East Godavari", AP, None),
    ("Madanapalli", "Annamayya", AP, None),
    ("Anantapur", "Ananthapuramu", AP, "Anantapur"),
    ("Hindupur", "Sri Sathya Sai", AP, None),
    ("Kadapa", "YSR Kadapa", AP, None),
    ("Warangal", "Warangal", TS, None),
    ("Kesamudram", "Mahabubabad", TS, None),
    ("Khammam", "Khammam", TS, None),
    ("Nizamabad", "Nizamabad", TS, None),
    ("Bowenpally", "Hyderabad", TS, None),
    ("Gaddiannaram", "Hyderabad", TS, None),
    ("Gudimalkapur", "Hyderabad", TS, None),
    ("Mahboob Manison", "Hyderabad", TS, None),
    ("Karimnagar", "Karimnagar", TS, None),
    ("Jammikunta", "Karimnagar", TS, None),
    ("Suryapeta", "Suryapet", TS, None),
    ("Miryalaguda", "Nalgonda", TS, None),
    ("Nalgonda", "Nalgonda", TS, None),
    ("Badepally", "Mahbubnagar", TS, "Mahabubnagar"),
    ("Siddipet", "Medak", TS, "Siddipet"),
    ("Adilabad", "Adilabad", TS, None),
]


def seed_rows() -> list[dict]:
    """Seed list in the exact form fetch_prices stores (norm_name/norm_state)."""
    return [{"name": norm_name(n), "district": norm_name(d), "state": norm_state(s),
             "geo_district": geo or d} for n, d, s, geo in SEED]


def missing_seeds(rows: list[dict], existing: set[tuple]) -> tuple[list[dict], list[dict]]:
    """Split seeds into (to_insert, already_in_real_data) by the upsert key."""
    have = [r for r in rows if (r["name"], r["district"], r["state"]) in existing]
    return [r for r in rows if r not in have], have


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true",
                    help="show what would be inserted (reads the DB, writes nothing)")
    ap.add_argument("--no-geocode", action="store_true")
    args = ap.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    rows = seed_rows()

    import db
    from geocode_mandis import Nominatim, geocode_one, write_review_csv
    sb = db.client()
    existing = {(m["name"], m["district"], m["state"])
                for m in db.select_all(sb, "mandis", "id,name,district,state")}
    todo, have = missing_seeds(rows, existing)
    log.info("%d seeds: %d already created by the real fetch, %d to insert",
             len(rows), len(have), len(todo))
    for r in todo:
        log.info("  + %s | %s | %s", r["name"], r["district"], r["state"])
    if args.dry_run:
        return 0

    before = len(existing)
    keys = {(r["name"], r["district"], r["state"]) for r in todo}
    ids = db.ensure_mandis(sb, keys) if keys else {}
    log.info("mandis before=%d after=%d", before, db.count(sb, "mandis"))

    if keys and not args.no_geocode:
        geo_by_id = {ids[(r["name"], r["district"], r["state"])]: r for r in todo}
        pending = [m for m in db.select_all(sb, "mandis", "id,name,district,state",
                                            geocode_status="pending") if m["id"] in geo_by_id]
        nom, stats = Nominatim(), {}
        for m in pending:
            r = geo_by_id[m["id"]]
            try:
                lat, lng, status = geocode_one(
                    nom, {"name": r["name"], "district": r["geo_district"], "state": r["state"]})
            except requests.RequestException as e:
                log.warning("nominatim error for %s: %s", r["name"], type(e).__name__)
                continue  # stays pending; retried next run
            sb.table("mandis").update({"lat": lat, "lng": lng, "geocode_status": status})                 .eq("id", m["id"]).execute()
            stats[status] = stats.get(status, 0) + 1
        log.info("geocoded this run: %s", stats)

    allm = db.select_all(sb, "mandis", "id,name,district,state,lat,lng,geocode_status")
    path = write_review_csv(allm)
    log.info("all mandis: %d | review csv: %s", len(allm), path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
