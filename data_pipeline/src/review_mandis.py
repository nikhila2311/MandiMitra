"""Second-pass geocoding for mandis that are not ok (needs_review / pending), for a
human to confirm in batches.

  python data_pipeline/src/review_mandis.py status
  python data_pipeline/src/review_mandis.py suggest [--size 10]
      -> next batch (most price rows first), printed as a Markdown table and saved
         to data_pipeline/output/review_batch.json
  python data_pipeline/src/review_mandis.py apply 12=ok 34=16.30,80.45 56=skip
      -> ok: use the suggested point; lat,lng: your correction; skip: leave as is
         (not suggested again). Writes lat/lng + geocode_status='manual'.

Nominatim: <=1 request/s, real User-Agent, every answer cached on disk
(data_pipeline/cache/geocode.json, shared with geocode_mandis.py)."""
import argparse
import json
import math
import re
import sys
from difflib import SequenceMatcher
from statistics import median

from config import OUTPUT_DIR
from geo import STATE_NAMES, district_matches, in_apts, maps_link
from geocode_mandis import Nominatim, accepted_districts, geo_districts

BATCH_FILE = OUTPUT_DIR / "review_batch.json"
SKIPPED_FILE = OUTPUT_DIR / "review_skipped.json"
TARGET = 0.90
NEAR_KM = 60  # a hit this close to the district's verified mandis is plausible

# Agmarknet spelling -> spellings OSM is more likely to know. Only candidates:
# every hit is still checked (district + distance) and confirmed by a human.
SPELLING = {
    "gooti": ["Gooty"],
    "huzzurabad": ["Huzurabad"],
    "pidugurala": ["Piduguralla"],
    "manakodur": ["Manakondur"],
    "mahboob manison": ["Mahboob Mansion", "Malakpet"],
    "mehndipatnam": ["Mehdipatnam"],
    "voligonda": ["Valigonda"],
    "chinnoar": ["Chennur"],
    "halia": ["Haliya"],
    "kuber": ["Kubeer"],
    "palakole": ["Palakollu", "Palakol"],
    "ungatur": ["Unguturu"],
    "urvakonda": ["Uravakonda"],
    "rampachodvaram": ["Rampachodavaram"],
    "kodakandal": ["Kodakandla"],
    "vantamamidi": ["Vantimamidi"],
    "ramakrisnapuram": ["Ramakrishnapuram"],
    "sattupally": ["Sathupalli", "Sathupally"],
    "sattupalli": ["Sathupalli"],
    "charla": ["Cherla"],
    "nuguru charla": ["Nugur", "Cherla"],
    "kothabommali": ["Kotabommali"],
    "kanchekacherla": ["Kanchikacherla"],
    "shankarapally": ["Shankarpalle", "Shankarpally"],
    "marapally": ["Marpalle", "Marpally"],
    "hanmarkonda": ["Hanamkonda"],
    "excise colony": ["Hanamkonda"],
    "weekly market area": ["Karimnagar"],
    "pavilion ground": ["Khammam"],
    "racharla boppapur": ["Racherla Boppapur", "Boppapur"],
    "medipally": ["Medipalli", "Medipalle"],
    "venkateswarnagar": ["Venkateshwara Nagar"],
    "divi": ["Avanigadda"],
    "ghantsala": ["Ghantasala", "Kodali"],
    "chintapally": ["Chintapalle"],
    "naidupet": ["Naidupeta"],
    "sullurpet": ["Sullurpeta"],
    "jaggampet": ["Jaggampeta"],
    "narasannapet": ["Narasannapeta"],
}

_NOISE = [r",?\s*\bRBZ\b", r"\bRythu Bazar\b", r"\bAMC\b", r"\bAPMC\d*\b", r"\bsub-?yard\b.*$",
          r"\bHQ-", r"\bTown\b"]


def _strip(s: str) -> str:
    for pat in _NOISE:
        s = re.sub(pat, " ", s, flags=re.I)
    return re.sub(r"[\s,]+", " ", s).strip(" ,-")


def _suffix_variants(w: str) -> list[str]:
    """Common Telugu place-name spellings: pally/palli/palle, pet/peta, ur/uru, ..."""
    out = []
    rules = [("pally", ["palli", "palle"]), ("palli", ["pally", "palle"]), ("palle", ["palli"]),
             ("pet", ["peta"]), ("peta", ["pet"]), ("ur", ["uru"]), ("uru", ["ur"]),
             ("gudem", ["gudam"]), ("konda", ["konda"])]
    low = w.lower()
    for end, alts in rules:
        if low.endswith(end):
            out += [w[: len(w) - len(end)] + a for a in alts]
    return [o for o in out if o.lower() != low]


def name_variants(name: str) -> list[str]:
    """Place names to try, best guess first (deduplicated, original spelling kept)."""
    inside = re.findall(r"\(([^)]*)\)", name)
    outside = _strip(re.sub(r"\(.*?\)", " ", name))
    parts = [outside] + [_strip(x) for x in inside]
    # "Huzurnagar Garidepally": the village is the last word
    words = outside.split()
    if len(words) == 2 and not outside.lower() in SPELLING:
        parts.append(words[1])
    out = []
    for p in parts:
        if not p:
            continue
        key = p.lower()
        out += SPELLING.get(key, [])
        for k, v in SPELLING.items():  # "Excise Colony" inside "Excise Colony,RBZ"
            if k != key and k in key:
                out += v
        out.append(p)
        out += _suffix_variants(p)
    seen, res = set(), []
    for v in out:
        if v and v.lower() not in seen:
            seen.add(v.lower())
            res.append(v)
    return res


def query_list(name: str, district: str, state: str, max_queries: int = 14) -> list[str]:
    """Variants x templates, most specific first; capped to stay polite to Nominatim."""
    dists = [district] + geo_districts(district)[:1]
    qs = []
    for v in name_variants(name)[:4]:
        qs += [f"{v} market yard, {district}, {state}, India",
               f"{v} agricultural market committee, {state}, India",
               f"{v} APMC, {state}, India"]
        qs += [f"{v}, {d}, {state}, India" for d in dists]
        qs.append(f"{v}, {state}, India")  # town only
    return list(dict.fromkeys(qs))[:max_queries]


def haversine_km(a_lat, a_lng, b_lat, b_lng) -> float:
    r = math.radians
    h = (math.sin(r(b_lat - a_lat) / 2) ** 2
         + math.cos(r(a_lat)) * math.cos(r(b_lat)) * math.sin(r(b_lng - a_lng) / 2) ** 2)
    return 2 * 6371 * math.asin(min(1, math.sqrt(h)))


def district_anchor(district: str, state: str, verified: list[dict]) -> tuple[float, float] | None:
    """Median point of verified mandis in this district (or its old/new names)."""
    names = {district, *accepted_districts(district, state)}
    pts = [(m["lat"], m["lng"]) for m in verified
           if m["state"] == state and m["district"] in names and m["lat"] is not None]
    if not pts:
        return None
    return median(p[0] for p in pts), median(p[1] for p in pts)


CONF_RANK = {"high": 3, "medium": 2, "low": 1, "none": 0}


def score(hit: dict, variant: str, district: str, state: str, anchor) -> tuple[str, str]:
    """(confidence, reason) for one Nominatim hit."""
    lat, lng, addr = hit["lat"], hit["lng"], hit.get("address") or {}
    if not in_apts(lat, lng):
        return "none", "outside AP/TS"
    st = (addr.get("state") or "").lower()
    if st and st not in STATE_NAMES:
        return "none", f"state {addr.get('state')}"
    dm = district_matches(district, addr, accepted_districts(district, state))
    km = haversine_km(lat, lng, *anchor) if anchor else None
    near = km is not None and km <= NEAR_KM
    hit_name = (hit.get("name") or (hit.get("display_name") or "").split(",")[0]).lower()
    similar = SequenceMatcher(None, variant.lower(), hit_name).ratio() >= 0.75 or variant.lower() in hit_name
    dist_txt = f"{km:.0f} km from district's mandis" if km is not None else "no verified mandis in district"
    if dm is True and (near or km is None) and similar:
        return "high", f"district match, name match, {dist_txt}"
    if (dm is True and (near or km is None)) or (dm is None and near and similar):
        return "medium", f"district {'match' if dm else 'unknown'}, {dist_txt}"
    if dm is False and not near:
        return "low", f"other district ({addr.get('state_district') or addr.get('county')}), {dist_txt}"
    return "low", dist_txt


def suggest_one(nom, m: dict, anchor) -> dict:
    best = {"confidence": "none", "reason": "no result", "lat": None, "lng": None, "query": None}
    for q in query_list(m["name"], m["district"], m["state"]):
        variant = q.split(",")[0].replace(" market yard", "").replace(" agricultural market committee", "")
        variant = variant.replace(" APMC", "")
        for hit in nom.search_many(q):
            conf, why = score(hit, variant, m["district"], m["state"], anchor)
            if CONF_RANK[conf] > CONF_RANK[best["confidence"]]:
                best = {"confidence": conf, "reason": why, "lat": round(hit["lat"], 6),
                        "lng": round(hit["lng"], 6), "query": q, "osm": hit.get("display_name")}
        if best["confidence"] == "high":
            break
    return best


def parse_decision(arg: str) -> tuple[int, str, tuple[float, float] | None]:
    """'12=ok' | '12=skip' | '12=16.30,80.45' -> (id, action, point)."""
    m = re.fullmatch(r"\s*(\d+)\s*=\s*(.+?)\s*", arg)
    if not m:
        raise ValueError(f"bad decision {arg!r} (use ID=ok, ID=skip or ID=lat,lng)")
    mid, val = int(m.group(1)), m.group(2).lower()
    if val in ("ok", "skip"):
        return mid, val, None
    p = re.fullmatch(r"(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)", val)
    if not p:
        raise ValueError(f"bad coordinates in {arg!r}")
    lat, lng = float(p.group(1)), float(p.group(2))
    if not in_apts(lat, lng):
        raise ValueError(f"{arg!r} is outside Andhra Pradesh / Telangana")
    return mid, "set", (lat, lng)


def progress(mandis: list[dict]) -> tuple[int, int, int]:
    good = sum(m["geocode_status"] in ("ok", "manual") for m in mandis)
    need = math.ceil(TARGET * len(mandis))
    return good, len(mandis), max(0, need - good)


def markdown(rows: list[dict]) -> str:
    out = ["| id | mandi | district | price rows | suggested lat,lng | Google Maps | confidence |",
           "|---|---|---|---|---|---|---|"]
    for r in rows:
        pt = f"{r['lat']},{r['lng']}" if r["lat"] is not None else "—"
        link = f"[map]({maps_link(r['lat'], r['lng'])})" if r["lat"] is not None else "—"
        out.append(f"| {r['id']} | {r['name']} | {r['district']} | {r['rows']} | {pt} | {link} | "
                   f"{r['confidence']} ({r['reason']}) |")
    return "\n".join(out)


# ------------------------------------------------------------------ DB side
def _load(sb):
    import db
    return db.select_all(sb, "mandis", "id,name,district,state,lat,lng,geocode_status")


def _skipped() -> set[int]:
    return set(json.loads(SKIPPED_FILE.read_text("utf-8"))) if SKIPPED_FILE.exists() else set()


def cmd_status(sb) -> None:
    good, total, need = progress(_load(sb))
    print(f"ok/manual: {good}/{total} = {good / total:.1%}; target {TARGET:.0%} -> "
          f"{'reached' if need == 0 else f'{need} more needed'}")


def cmd_suggest(sb, size: int) -> None:
    mandis = _load(sb)
    verified = [m for m in mandis if m["geocode_status"] in ("ok", "manual")]
    todo = [m for m in mandis if m["geocode_status"] not in ("ok", "manual") and m["id"] not in _skipped()]
    for m in todo:
        m["rows"] = sb.table("prices").select("id", count="exact").eq("mandi_id", m["id"]).limit(1).execute().count
    todo.sort(key=lambda m: (-m["rows"], m["name"]))
    nom = Nominatim()
    batch = []
    for m in todo[:size]:
        s = suggest_one(nom, m, district_anchor(m["district"], m["state"], verified))
        batch.append({"id": m["id"], "name": m["name"], "district": m["district"], "state": m["state"],
                      "rows": m["rows"], **s})
        print(f"  {m['name']}: {s['confidence']}", file=sys.stderr)
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    BATCH_FILE.write_text(json.dumps(batch, ensure_ascii=False, indent=1), "utf-8")
    print(markdown(batch))
    good, total, need = progress(mandis)
    print(f"\nNow {good}/{total} ok/manual ({good / total:.1%}); {need} more for {TARGET:.0%}. "
          f"{len(todo) - len(batch)} more after this batch.")


def cmd_apply(sb, decisions: list[str]) -> None:
    batch = {r["id"]: r for r in json.loads(BATCH_FILE.read_text("utf-8"))} if BATCH_FILE.exists() else {}
    parsed = [parse_decision(d) for d in decisions]  # validate everything before writing
    for mid, action, pt in parsed:
        if action == "ok" and (mid not in batch or batch[mid]["lat"] is None):
            raise SystemExit(f"{mid}=ok but there is no suggested point for it; give lat,lng")
    skipped = _skipped()
    for mid, action, pt in parsed:
        if action == "skip":
            skipped.add(mid)
            continue
        lat, lng = pt if pt else (batch[mid]["lat"], batch[mid]["lng"])
        sb.table("mandis").update({"lat": lat, "lng": lng, "geocode_status": "manual"}).eq("id", mid).execute()
        print(f"  {mid}: {lat},{lng} -> manual")
    SKIPPED_FILE.write_text(json.dumps(sorted(skipped)), "utf-8")
    cmd_status(sb)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("status")
    s = sub.add_parser("suggest")
    s.add_argument("--size", type=int, default=10)
    a = sub.add_parser("apply")
    a.add_argument("decisions", nargs="+")
    args = ap.parse_args(argv)
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")  # Windows console: keep the dashes readable
    import db
    sb = db.client()
    if args.cmd == "status":
        cmd_status(sb)
    elif args.cmd == "suggest":
        cmd_suggest(sb, args.size)
    else:
        cmd_apply(sb, args.decisions)
    return 0


if __name__ == "__main__":
    sys.exit(main())
