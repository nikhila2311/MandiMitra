"""Minimal, polite data.gov.in client with testable paging."""
import time
from typing import Callable, Iterator

import requests

from config import DATA_GOV_BASE

PAGE_SIZE = 100
TIMEOUT_S = 30
DELAY_S = 0.5


def make_fetcher(api_key: str, resource: str, session: requests.Session | None = None,
                 retries: int = 3, timeout: float = TIMEOUT_S) -> Callable[[dict, int, int], dict]:
    """Return fetch(filters, offset, limit) -> JSON dict for one page."""
    s = session or requests.Session()

    def fetch(filters: dict, offset: int, limit: int) -> dict:
        params = {"api-key": api_key, "format": "json", "offset": offset, "limit": limit}
        for k, v in filters.items():
            params[f"filters[{k}]"] = v
        last_err = None
        for attempt in range(retries):
            try:
                r = s.get(DATA_GOV_BASE + resource, params=params, timeout=timeout)
                r.raise_for_status()
                if not r.text.lstrip().startswith("{"):
                    raise ValueError("non-JSON body")
                return r.json()
            except (requests.RequestException, ValueError) as e:
                # Never include the URL (it contains the API key) in errors.
                last_err = type(e).__name__
                if attempt < retries - 1:
                    time.sleep(2 ** (attempt + 1))  # 2s, 4s backoff
        raise RuntimeError(f"data.gov.in request failed after {retries} tries ({last_err})")

    return fetch


def iter_records(fetch: Callable[[dict, int, int], dict], filters: dict,
                 page_size: int = PAGE_SIZE, delay: float = DELAY_S,
                 max_pages: int = 10_000, sleep: Callable[[float], None] = time.sleep
                 ) -> Iterator[dict]:
    """Yield all records across pages. Stops on a short/empty page, or when
    `total` is reached, or after max_pages (safety)."""
    offset = 0
    for page in range(max_pages):
        data = fetch(filters, offset, page_size)
        recs = data.get("records") or []
        yield from recs
        offset += len(recs)
        total = data.get("total")
        try:
            total = int(total) if total is not None else None
        except (TypeError, ValueError):
            total = None
        if len(recs) < page_size or (total is not None and offset >= total):
            return
        if delay:
            sleep(delay)
