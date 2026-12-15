"""Pure parsing/normalisation functions (no network, no DB)."""
import re
from datetime import date, datetime

from crops import COMMODITY_TO_CROP

_WS = re.compile(r"\s+")


def parse_date(value) -> date | None:
    """dd/mm/yyyy (API), yyyy-mm-dd, or Agmarknet export styles
    '15 Jan 2024' / '15-Jan-2024'; anything else -> None."""
    if isinstance(value, date):
        return value
    if not isinstance(value, str):
        return None
    s = value.strip()
    for fmt in ("%d/%m/%Y", "%Y-%m-%d", "%d %b %Y", "%d-%b-%Y"):
        try:
            d = datetime.strptime(s, fmt).date()
        except ValueError:
            continue
        if 2000 <= d.year <= 2100:
            return d
    return None


def parse_price(value) -> float | None:
    """'2,450' / '2450.0' / 2450 -> 2450.0. Blank, non-numeric, negative -> None.
    Zero is returned as 0.0 (caller decides to drop)."""
    if value is None or isinstance(value, bool):
        return None
    if isinstance(value, (int, float)):
        v = float(value)
    else:
        s = str(value).strip().replace(",", "")
        if not s or s.upper() in {"NA", "NR", "N/A", "-", "NULL", "NAN"}:
            return None
        try:
            v = float(s)
        except ValueError:
            return None
    if v != v or v < 0:  # NaN / negative
        return None
    return v


def norm_name(value) -> str:
    """Trim, collapse whitespace, tidy brackets, capitalise each letter run
    ('  guntur  ' -> 'Guntur', 'hyderabad (f&v)' -> 'Hyderabad (F&V)').
    Short all-caps acronyms (2-4 letters) are kept: 'NTR', 'SPSR Nellore'."""
    if value is None:
        return ""
    s = _WS.sub(" ", str(value)).strip()
    s = re.sub(r"\s*\(\s*", " (", s)
    s = re.sub(r"\s*\)", ")", s).strip()
    return re.sub(r"[A-Za-z]+", lambda m: m[0] if m[0].isupper() and 2 <= len(m[0]) <= 4
                  else m[0].capitalize(), s)


_APMC = re.compile(r"[\s(]*\bAPMC\b\)?\s*$", re.I)


def norm_market(value) -> str:
    """Market name without the trailing 'APMC' Agmarknet now appends
    ('Kurnool APMC' -> 'Kurnool'), so old and new rows map to one mandi."""
    return norm_name(_APMC.sub("", str(value or "")))


def _squash(value) -> str:
    """Whitespace-only clean-up (keeps source casing, e.g. grade 'FAQ')."""
    return _WS.sub(" ", str(value or "")).strip()


_STATE_ALIASES = {"andhra pradesh": "Andhra Pradesh", "ap": "Andhra Pradesh",
                  "telangana": "Telangana", "telengana": "Telangana", "ts": "Telangana"}


def norm_state(value) -> str | None:
    return _STATE_ALIASES.get(_WS.sub(" ", str(value or "")).strip().lower())


def map_commodity(name) -> str | None:
    if not name:
        return None
    return COMMODITY_TO_CROP.get(_WS.sub(" ", str(name)).strip().lower())


def _get(raw: dict, key: str):
    """Field lookup tolerant of the two resources' casing (state vs State)."""
    for k, v in raw.items():
        if k.lower() == key:
            return v
    return None


def normalize_record(raw: dict) -> tuple[dict | None, str | None]:
    """Return (row, None) or (None, reason) for one API/CSV record."""
    crop = map_commodity(_get(raw, "commodity"))
    if not crop:
        return None, "unknown_crop"
    state = norm_state(_get(raw, "state"))
    if not state:
        return None, "other_state"
    d = parse_date(_get(raw, "arrival_date"))
    if not d:
        return None, "bad_date"
    modal = parse_price(_get(raw, "modal_price"))
    if not modal:
        return None, "no_modal_price"
    market = norm_market(_get(raw, "market"))
    district = norm_name(_get(raw, "district"))
    if not market or not district:
        return None, "no_market"
    return {
        "mandi": (market, district, state),
        "crop": crop,
        "variety": _squash(_get(raw, "variety")) or "Other",
        "grade": _squash(_get(raw, "grade")) or "FAQ",
        "arrival_date": d.isoformat(),
        "min_price": parse_price(_get(raw, "min_price")),
        "max_price": parse_price(_get(raw, "max_price")),
        "modal_price": modal,
    }, None


def row_key(row: dict) -> tuple:
    return (row["mandi"], row["crop"], row["variety"], row["grade"], row["arrival_date"])


def dedupe(rows: list[dict]) -> list[dict]:
    """Collapse rows sharing the DB unique key; last one wins."""
    out: dict[tuple, dict] = {}
    for r in rows:
        out[row_key(r)] = r
    return list(out.values())


def normalize_all(raws) -> tuple[list[dict], dict]:
    rows, skipped = [], {}
    for raw in raws:
        row, why = normalize_record(raw)
        if row:
            rows.append(row)
        else:
            skipped[why] = skipped.get(why, 0) + 1
    return dedupe(rows), skipped
