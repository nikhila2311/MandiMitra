"""fetch_prices.main: 7-day catch-up window by default; failures recorded."""
import sys
import types
from datetime import date

import fetch_prices
import sources


def fake_db(calls):
    m = types.ModuleType("db")
    m.client = lambda: object()
    m.sync_crops = lambda sb: None
    m.start_run = lambda sb, job: 1
    m.upsert_prices = lambda sb, rows, source: calls.setdefault("upserted", len(rows)) or len(rows)
    m.finish_run = lambda sb, run_id, status, **kw: calls.__setitem__("status", status)
    return m


def test_default_fetches_last_7_days(monkeypatch):
    calls = {}
    monkeypatch.setitem(sys.modules, "db", fake_db(calls))
    monkeypatch.setenv("DATA_GOV_API_KEY", "x")
    monkeypatch.setattr(fetch_prices, "fetch_latest",
                        lambda key, days: calls.__setitem__("days", days) or ([], "datagov_variety"))
    assert fetch_prices.main([]) == 1  # no rows -> failed run, but window checked
    assert calls["days"] == 7
    assert calls["status"] == "failed"


def test_recent_dates_covers_a_week_including_today():
    d = sources.recent_dates(7, today=date(2026, 12, 6))
    assert d[0] == date(2026, 12, 6) and d[-1] == date(2026, 11, 30) and len(d) == 7
