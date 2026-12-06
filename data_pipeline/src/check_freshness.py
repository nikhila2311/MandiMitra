"""Step 1 gate (fast version): one page per state from the variety-wise
resource, newest first. Reports latest arrival_date and commodity names seen."""
import re
import sys
from collections import Counter
from datetime import date

from config import RES_VARIETY, STATES, env
from datagov import make_fetcher
from normalize import parse_date

CROP_PATTERNS = {"red_chilli": r"chil", "cotton": r"cotton|kapas", "paddy": r"paddy|dhan|rice",
                 "groundnut": r"groundnut", "tomato": r"tomato", "onion": r"onion"}


def main() -> int:
    fetch = make_fetcher(env("DATA_GOV_API_KEY"), RES_VARIETY)
    recs, failed = [], []
    for st in STATES:
        try:
            d = fetch({"State": st}, 0, 500, {"Arrival_Date": "desc"})
            rs = [{k.lower(): v for k, v in r.items()} for r in d.get("records") or []]
            print(f"{st}: {len(rs)} records on page (total={d.get('total')})")
            recs += rs
        except RuntimeError as e:
            print(f"{st}: FAILED ({e})")
            failed.append(st)
    dates = [x for x in (parse_date(r.get("arrival_date")) for r in recs) if x]
    latest = max(dates) if dates else None
    comms = Counter(r.get("commodity") for r in recs)
    print("latest arrival_date:", latest, "| date range on page:", min(dates) if dates else None)
    print("commodities:", dict(comms))
    for crop, pat in CROP_PATTERNS.items():
        print(f"  {crop}: {[c for c in comms if c and re.search(pat, c, re.I)]}")
    if latest is None:
        print("FRESHNESS: UNVERIFIED")
        return 2
    age = (date.today() - latest).days
    print(f"FRESHNESS: {'FRESH' if age <= 3 else 'STALE'} ({age} day(s) old)")
    return 0 if age <= 3 else 1


if __name__ == "__main__":
    sys.exit(main())
