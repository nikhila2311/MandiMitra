import shutil
from datetime import date
from pathlib import Path

import pytest

import sources
from backfill_history import load_csvs, map_headers, read_history_csv, state_from_filename

FIX = Path(__file__).parent / "fixtures"


def test_variety_falls_back_to_second_date_format():
    seen = []

    def fetch(filters, offset, limit):
        seen.append(filters["Arrival_Date"])
        ok = "-" in filters["Arrival_Date"] and filters["Commodity"] == "Cotton"
        return {"records": [{"commodity": "Cotton"}] if ok else [], "total": None}
    recs = sources.fetch_variety("k", [date(2026, 12, 4)], fetcher=fetch)
    assert len(recs) == 2  # one per state
    assert "04/12/2026" in seen and "2026-12-04" in seen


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
