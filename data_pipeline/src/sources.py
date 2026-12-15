"""data.gov.in source strategies. A source that fails a request (after the
client's 3 x 30 s retries) raises SourceDown immediately - no endless retrying."""
import logging
from datetime import date, timedelta

from config import RES_CURRENT, RES_VARIETY, STATES
from crops import CROPS
from datagov import api_date, iter_records, make_fetcher
from normalize import map_commodity

log = logging.getLogger("sources")


class SourceDown(RuntimeError):
    pass


def all_commodity_names() -> list[str]:
    return [n for names in CROPS.values() for n in names]


def _collect(fetch, filters: dict) -> list[dict]:
    try:
        return list(iter_records(fetch, filters))
    except RuntimeError as e:
        raise SourceDown(str(e)) from e


def fetch_variety(api_key: str, dates: list[date], fetcher=None) -> list[dict]:
    """One query per (state, arrival date) - a state-day is a few hundred records
    across all commodities - then keep only our crops locally."""
    fetch = fetcher or make_fetcher(api_key, RES_VARIETY)
    out = []
    for st in STATES:
        for d in dates:
            recs = _collect(fetch, {"State": st, "Arrival_Date": api_date(d)})
            ours = [r for r in recs if map_commodity(r.get("Commodity", r.get("commodity")))]
            log.info("variety %s %s: %d records, %d for our crops", st, d, len(recs), len(ours))
            out += ours
    return out


def fetch_current(api_key: str, fetcher=None) -> list[dict]:
    fetch = fetcher or make_fetcher(api_key, RES_CURRENT)
    out = []
    for st in STATES:
        for com in all_commodity_names():
            out += _collect(fetch, {"state.keyword": st, "commodity": com})
    log.info("current-daily resource: %d records", len(out))
    return out


def recent_dates(days: int, today: date | None = None) -> list[date]:
    today = today or date.today()
    return [today - timedelta(days=i) for i in range(days)]


def fetch_latest(api_key: str, days: int = 7) -> tuple[list[dict], str]:
    """Primary: variety-wise. Fallback: current-daily. Raises SourceDown if both fail."""
    errors = []
    try:
        recs = fetch_variety(api_key, recent_dates(days))
        if recs:
            return recs, "datagov_variety"
        errors.append("variety: no records")
    except SourceDown as e:
        errors.append(f"variety: {e}")
    log.warning("variety-wise resource unusable (%s); falling back to current-daily", errors[-1])
    try:
        recs = fetch_current(api_key)
        if recs:
            return recs, "datagov_current"
        errors.append("current: no records")
    except SourceDown as e:
        errors.append(f"current: {e}")
    raise SourceDown("; ".join(errors))
