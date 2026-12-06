import shutil
from datetime import date
from pathlib import Path

import pytest

import sources
from backfill_history import backfill_key, load_csvs, map_headers, read_history_csv, state_from_filename

FIX = Path(__file__).parent / "fixtures"


def test_variety_one_query_per_state_day_keeps_our_crops():
    seen = []

    def fetch(filters, offset, limit):
        seen.append(dict(filters))
        return {"records": [{"Commodity": "Cotton"}, {"Commodity": "Chili Red"},
                            {"Commodity": "Ground Nut Seed"}, {"Commodity": "Maize"}],
                "total": 4}
    recs = sources.fetch_variety("k", [date(2026, 12, 5), date(2026, 12, 4)], fetcher=fetch)
    assert len(recs) == 2 * 2 * 2  # 2 states x 2 days x (Cotton, Chili Red)
    assert seen[0] == {"State": "Andhra Pradesh", "Arrival_Date": "05-12-2026"}
    assert {f["State"] for f in seen} == {"Andhra Pradesh", "Telangana"} and len(seen) == 4


def test_source_failure_raises_immediately():
    calls = []

    def fetch(filters, offset, limit):
        calls.append(1)
        raise RuntimeError("timeout")
    with pytest.raises(sources.SourceDown):
        sources.fetch_variety("k", [date(2026, 12, 4)], fetcher=fetch)
    assert len(calls) == 1


def test_recent_dates():
    assert sources.recent_dates(3, date(2026, 12, 5)) == [date(2026, 12, 5), date(2026, 12, 4), date(2026, 12, 3)]


def test_header_mapping_and_state_from_filename():
    m = map_headers(["Sl no.", "District Name", "Modal Price (Rs./Quintal)", "Price Date"])
    assert m == {"District Name": "district", "Modal Price (Rs./Quintal)": "modal_price",
                 "Price Date": "arrival_date"}
    assert state_from_filename("history_andhra_pradesh.csv") == "Andhra Pradesh"
    assert state_from_filename("TS_onion_2024.csv") == "Telangana"
    assert state_from_filename("chilli.csv") is None


def test_csv_loader(tmp_path):
    shutil.copy(FIX / "history_andhra_pradesh_sample.csv", tmp_path)
    rows, skipped = load_csvs(tmp_path, date(2023, 12, 1), date(2026, 12, 5), None)
    # dup Guntur chilli collapsed; zero modal + unknown crop dropped; 2019 row out of range
    assert skipped == {"unknown_crop": 1, "no_modal_price": 1}
    assert sorted((r["mandi"][0], r["crop"], r["arrival_date"], r["modal_price"]) for r in rows) == [
        ("Guntur", "red_chilli", "2024-01-15", 14800.0), ("Kurnool", "onion", "2024-01-16", 1500.0)]


def test_csv_without_state_needs_hint(tmp_path):
    p = tmp_path / "chilli.csv"
    shutil.copy(FIX / "history_andhra_pradesh_sample.csv", p)
    with pytest.raises(ValueError, match="no State column"):
        read_history_csv(p)
    assert read_history_csv(p, "Telangana")[0]["state"] == "Telangana"


def _rec(d, market="Guntur APMC"):
    return {"State": "Andhra Pradesh", "District": "Guntur", "Market": market,
            "Commodity": "Dry Chillies", "Variety": "Local", "Grade": "FAQ",
            "Arrival_Date": d, "Min_Price": "1", "Max_Price": "3", "Modal_Price": "2"}


def test_backfill_key_newest_first_stops_past_start():
    pages = [[_rec("05/12/2026", f"M{i}") for i in range(3)],
             [_rec("01/06/2024"), _rec("30/11/2023"), _rec("01/01/2023")],
             [_rec("01/01/2020")] * 3]
    calls, saved, got = [], [], []

    def fetch(filters, offset, limit, sort):
        assert sort == {"Arrival_Date": "desc"}
        calls.append(offset)
        return {"records": pages[len(calls) - 1]}

    def upsert(rows):
        got.extend(rows)
        return len(rows)
    off, n, why = backfill_key(fetch, {}, date(2023, 12, 1), 0, 10, upsert, saved.append,
                               sleep=lambda s: None, page_size=3)
    assert (off, why) == (-1, "done") and calls == [0, 3]  # third page never fetched
    assert saved == [3, -1]
    assert n == 4 and min(r["arrival_date"] for r in got) == "2024-06-01"


def test_backfill_key_resumes_and_respects_max_pages():
    def fetch(filters, offset, limit, sort):
        return {"records": [_rec("05/12/2026", f"M{offset + i}") for i in range(2)]}
    off, n, why = backfill_key(fetch, {}, date(2023, 12, 1), 4, 2, lambda r: len(r),
                               lambda o: None, sleep=lambda s: None, page_size=2)
    assert (off, n, why) == (8, 4, "max_pages")


def test_price_payload_one_row_per_db_key():
    """Old + new district spellings of one mandi map to one id: no duplicate keys in a batch."""
    from db import price_payload
    row = {"crop": "cotton", "variety": "Bunny", "grade": "FAQ", "arrival_date": "2024-01-02",
           "min_price": 1.0, "max_price": 3.0, "modal_price": 2.0}
    rows = [{**row, "mandi": ("Kesamudram", "Warangal", "Telangana")},
            {**row, "mandi": ("Kesamudram", "Mahabubabad", "Telangana"), "modal_price": 2.5},
            {**row, "mandi": ("Kesamudram", "Mahabubabad", "Telangana"), "variety": "Desi"}]
    mids = {("Kesamudram", "Warangal", "Telangana"): 7, ("Kesamudram", "Mahabubabad", "Telangana"): 7}
    out = price_payload(rows, {"cotton": 2}, mids, "x", "t")
    assert sorted((p["variety"], p["modal_price"]) for p in out) == [("Bunny", 2.5), ("Desi", 2.0)]


def test_day_backfill_queries_each_day_with_district():
    from backfill_history import day_backfill
    seen = []

    def fetch(filters, offset, limit):
        seen.append(dict(filters))
        return {"records": [{**_rec(filters["Arrival_Date"].replace("-", "/")),
                             "District": "Nalgonda", "State": "Telangana",
                             "Commodity": "Paddy(Common)"}], "total": 1}
    n = day_backfill(fetch, "Telangana", "Nalgonda", date(2023, 12, 30), date(2024, 1, 1),
                     lambda rows: len(rows), sleep=lambda s: None)
    assert n == 3
    assert [f["Arrival_Date"] for f in seen] == ["30-12-2023", "31-12-2023", "01-01-2024"]
    assert all(f["District"] == "Nalgonda" for f in seen)
