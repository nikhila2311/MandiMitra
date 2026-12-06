"""Pure geocode sanity checks."""
import re
from difflib import SequenceMatcher

# Generous box covering Andhra Pradesh + Telangana
APTS_BBOX = {"lat_min": 12.6, "lat_max": 19.95, "lng_min": 76.7, "lng_max": 84.8}
STATE_NAMES = {"andhra pradesh", "telangana"}


def in_apts(lat, lng) -> bool:
    try:
        lat, lng = float(lat), float(lng)
    except (TypeError, ValueError):
        return False
    b = APTS_BBOX
    return b["lat_min"] <= lat <= b["lat_max"] and b["lng_min"] <= lng <= b["lng_max"]


def _clean(s: str) -> str:
    s = (s or "").lower()
    s = re.sub(r"\b(district|dist|urban|rural|mandal)\b", " ", s)
    return re.sub(r"[^a-z]", "", s)


def district_matches(expected: str, address: dict, also=()) -> bool | None:
    """True/False if Nominatim gave a district-level name, None if it gave none.
    `also`: other acceptable names (OSM spellings, districts split from `expected`)."""
    cands = [address.get(k) for k in ("state_district", "county", "district", "city_district")]
    cands = [_clean(c) for c in cands if c]
    if not cands:
        return None
    exps = [e for e in (_clean(x) for x in (expected, *also)) if e]
    return any(c and (e in c or c in e or SequenceMatcher(None, e, c).ratio() >= 0.8)
               for c in cands for e in exps)


def sanity_status(lat, lng, address: dict | None, district: str, also=()) -> str:
    """'ok' or 'needs_review' for a geocode hit."""
    if lat is None or lng is None or not in_apts(lat, lng):
        return "needs_review"
    address = address or {}
    st = (address.get("state") or "").lower()
    if st and st not in STATE_NAMES:
        return "needs_review"
    if district_matches(district, address, also) is False:
        return "needs_review"
    return "ok"


def maps_link(lat, lng) -> str:
    return f"https://www.google.com/maps?q={lat},{lng}" if lat is not None and lng is not None else ""
