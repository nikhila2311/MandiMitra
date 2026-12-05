"""data.gov.in source strategies. A source that fails a request (after the
client's 3 x 30 s retries) raises SourceDown immediately - no endless retrying."""
import logging
from datetime import date, timedelta

from config import RES_CURRENT, RES_VARIETY, STATES
from crops import CROPS
from datagov import iter_records, make_fetcher

log = logging.getLogger("sources")
VARIETY_DATE_FORMATS = ("%d/%m/%Y", "%Y-%m-%d")  # API's filter format is undocumented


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
    """Per (state, commodity, date). Tries the second date format only if the
    first one returns nothing at all."""
    fetch = fetcher or make_fetcher(api_key, RES_VARIETY)
    for fmt in VARIETY_DATE_FORMATS:
        out = []
        for st in STATES:
            for com in all_commodity_names():
                for d in dates:
                    out += _collect(fetch, {"State": st, "Commodity": com,
                                            "Arrival_Date": d.strftime(fmt)})
        log.info("variety resource (date fmt %s): %d records", fmt, len(out))
        if out:
            return out
    return []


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


def fetch_latest(api_key: str, days: int = 3) -> tuple[list[dict], str]:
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
