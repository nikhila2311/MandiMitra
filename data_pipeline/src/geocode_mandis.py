"""Geocode pending mandis with Nominatim (<=1 req/s, disk cache) and write a
review CSV for manual checking."""
import csv
import json
import logging
import os
import re
import sys
import time

import requests

from config import CACHE_DIR, DISTRICT_GEO_NAMES, LINEAGE, OUTPUT_DIR
from geo import maps_link, sanity_status

log = logging.getLogger("geocode")
CACHE_FILE = CACHE_DIR / "geocode.json"
URL = "https://nominatim.openstreetmap.org/search"
UA = "MandiMitra-data-pipeline/0.1 (farmer mandi app; one-time mandi geocoding)"
if os.environ.get("NOMINATIM_CONTACT"):
    UA += f" contact:{os.environ['NOMINATIM_CONTACT']}"


_YARD = [r"\bsub-?yard\b.*$", r"\bh/q\b.*$", r",?\s*\bRBZ\b", r"\bRythu Bazar\b",
         r"\bAPMC\d*\b", r"\bTown\b", r"\((Urban|Rural)[^)]*\)"]


def place_name(name: str) -> str:
    """Searchable place from a market name: 'Excise Colony,RBZ' -> 'Excise Colony',
    'Guramkonda Sub-Yard Of AMC Valmikipuram' -> 'Guramkonda', '(F&V)' dropped."""
    s = name
    for pat in _YARD:
        s = re.sub(pat, " ", s, flags=re.I)
    s = re.sub(r"\s*\(.*?\)\s*", " ", s)
    return re.sub(r"[\s,]+", " ", s).strip(" ,") or name


def geo_districts(district: str) -> list[str]:
    return DISTRICT_GEO_NAMES.get(district, [])


def accepted_districts(district: str, state: str) -> list[str]:
    """Names a correct hit may report: OSM spellings + districts split from this one."""
    kids = LINEAGE.get(state, {}).get(district, set())
    out = geo_districts(district) + sorted(kids)
    for k in sorted(kids):
        out += geo_districts(k)
    return out


def queries(name: str, district: str, state: str) -> list[str]:
    base = place_name(name)
    qs = [f"{name}, {district}, {state}, India"]
    if base != name:
        qs.append(f"{base}, {district}, {state}, India")
    for gd in geo_districts(district)[:1]:
        qs.append(f"{base}, {gd}, {state}, India")
    qs.append(f"{base}, {state}, India")
    return list(dict.fromkeys(qs))


class Nominatim:
    def __init__(self):
        self.cache = json.loads(CACHE_FILE.read_text("utf-8")) if CACHE_FILE.exists() else {}
        self.s = requests.Session()
        self.s.headers["User-Agent"] = UA
        self.last = 0.0

    def search(self, q: str):
        if q in self.cache:
            return self.cache[q]
        wait = 1.1 - (time.monotonic() - self.last)
        if wait > 0:
            time.sleep(wait)
        r = self.s.get(URL, params={"q": q, "format": "jsonv2", "addressdetails": 1,
                                    "limit": 1, "countrycodes": "in"}, timeout=30)
        self.last = time.monotonic()
        r.raise_for_status()
        hit = (r.json() or [None])[0]
        self.cache[q] = hit and {"lat": float(hit["lat"]), "lng": float(hit["lon"]),
                                 "address": hit.get("address", {}),
                                 "display_name": hit.get("display_name")}
        CACHE_DIR.mkdir(parents=True, exist_ok=True)
        CACHE_FILE.write_text(json.dumps(self.cache, ensure_ascii=False, indent=0), "utf-8")
        return self.cache[q]


def _search_many(self, q: str, limit: int = 5) -> list[dict]:
    """Up to `limit` hits (same rate limit + disk cache as search())."""
    key = f"{q}|limit={limit}"
    if key in self.cache:
        return self.cache[key]
    wait = 1.1 - (time.monotonic() - self.last)
    if wait > 0:
        time.sleep(wait)
    r = self.s.get(URL, params={"q": q, "format": "jsonv2", "addressdetails": 1,
                                "limit": limit, "countrycodes": "in"}, timeout=30)
    self.last = time.monotonic()
    r.raise_for_status()
    self.cache[key] = [{"lat": float(h["lat"]), "lng": float(h["lon"]), "address": h.get("address", {}),
                        "display_name": h.get("display_name"), "name": h.get("name"),
                        "type": h.get("type")} for h in (r.json() or [])]
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    CACHE_FILE.write_text(json.dumps(self.cache, ensure_ascii=False, indent=0), "utf-8")
    return self.cache[key]


Nominatim.search_many = _search_many


def geocode_one(nom: Nominatim, m: dict) -> tuple[float | None, float | None, str]:
    best = None
    for q in queries(m["name"], m["district"], m["state"]):
        hit = nom.search(q)
        if not hit:
            continue
        status = sanity_status(hit["lat"], hit["lng"], hit["address"], m["district"],
                               accepted_districts(m["district"], m["state"]))
        if status == "ok":
            return hit["lat"], hit["lng"], "ok"
        best = best or hit
    if best:
        return best["lat"], best["lng"], "needs_review"
    return None, None, "needs_review"


def write_review_csv(mandis: list[dict]):
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    path = OUTPUT_DIR / "mandis_review.csv"
    with path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["name", "district", "state", "lat", "lng", "status", "google_maps"])
        for m in sorted(mandis, key=lambda m: (m["geocode_status"] != "needs_review",
                                               m["state"], m["district"], m["name"])):
            w.writerow([m["name"], m["district"], m["state"], m["lat"], m["lng"],
                        m["geocode_status"], maps_link(m["lat"], m["lng"])])
    return path


def main(argv=None) -> int:
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--recheck", action="store_true",
                    help="also retry needs_review rows; they are only updated if now 'ok'")
    args = ap.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    import db
    sb = db.client()
    pending = db.select_all(sb, "mandis", "id,name,district,state", geocode_status="pending")
    review = (db.select_all(sb, "mandis", "id,name,district,state", geocode_status="needs_review")
              if args.recheck else [])
    log.info("%d pending, %d needs_review to recheck", len(pending), len(review))
    nom, stats = Nominatim(), {}
    for m in pending + review:
        try:
            lat, lng, status = geocode_one(nom, m)
        except requests.RequestException as e:
            log.warning("nominatim error for id=%s: %s", m["id"], type(e).__name__)
            continue  # stays as is; retried next run
        if m in review and status != "ok":
            stats["still_needs_review"] = stats.get("still_needs_review", 0) + 1
            continue
        sb.table("mandis").update({"lat": lat, "lng": lng, "geocode_status": status}) \
            .eq("id", m["id"]).execute()
        stats[status] = stats.get(status, 0) + 1
    allm = db.select_all(sb, "mandis", "id,name,district,state,lat,lng,geocode_status")
    path = write_review_csv(allm)
    totals = {}
    for m in allm:
        totals[m["geocode_status"]] = totals.get(m["geocode_status"], 0) + 1
    log.info("this run: %s | all mandis: %s | review csv: %s", stats, totals, path.name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
