import json
from datetime import date
from pathlib import Path

import pytest

from normalize import (dedupe, map_commodity, norm_market, norm_name, norm_state, normalize_all,
                       normalize_record, parse_date, parse_price)

FIX = Path(__file__).parent / "fixtures"


def page():
    return json.loads((FIX / "current_page.json").read_text())


@pytest.mark.parametrize("s,exp", [
    ("04/12/2026", date(2026, 12, 4)), (" 01/01/2024 ", date(2024, 1, 1)),
    ("2025-03-09", date(2025, 3, 9)),
])
def test_parse_date_ok(s, exp):
    assert parse_date(s) == exp


@pytest.mark.parametrize("s", ["31/02/2026", "13/13/2024", "", None, "04-12-2026",
                                "yesterday", "12/2026", "01/01/1900", 20261204])
def test_parse_date_rejects(s):
    assert parse_date(s) is None


@pytest.mark.parametrize("v,exp", [
    ("2450", 2450.0), (" 2,450.50 ", 2450.5), (3000, 3000.0), (12.5, 12.5),
    ("0", 0.0), (0, 0.0), ("", None), ("  ", None), (None, None), ("NR", None),
    ("abc", None), ("-5", None), (float("nan"), None), (True, None),
])
def test_parse_price(v, exp):
    assert parse_price(v) == exp


@pytest.mark.parametrize("s,exp", [
    ("  guntur  ", "Guntur"), ("GUNTUR", "Guntur"), ("East   Godavari", "East Godavari"),
    ("hyderabad(f&v)", "Hyderabad (F&V)"), ("Hyderabad ( F&V )", "Hyderabad (F&V)"),
    ("m.kavali", "M.Kavali"), (None, ""), ("NTR", "NTR"), ("SPSR Nellore", "SPSR Nellore"),
    ("Dr.B.R.A.Konaseema", "Dr.B.R.A.Konaseema"), ("YSR Kadapa", "YSR Kadapa"),
])
def test_norm_name(s, exp):
    assert norm_name(s) == exp


@pytest.mark.parametrize("s,exp", [
    ("Kurnool APMC", "Kurnool"), ("Puttaparthi  APMC", "Puttaparthi"),
    ("Mahboob Manison APMC", "Mahboob Manison"), ("Kadapa", "Kadapa"),
    ("Hyderabad (F&V) APMC", "Hyderabad (F&V)"), ("APMC Road Market", "APMC Road Market"),
])
def test_norm_market(s, exp):
    assert norm_market(s) == exp


def test_norm_state():
    assert norm_state(" andhra  pradesh ") == "Andhra Pradesh"
    assert norm_state("TELANGANA") == "Telangana"
    assert norm_state("Karnataka") is None


def test_commodity_mapping():
    assert map_commodity("Dry Chillies") == "red_chilli"
    assert map_commodity("  dry   chillies ") == "red_chilli"
    assert map_commodity("Cotton") == "cotton"
    assert map_commodity("Chili Red") == "red_chilli"
    assert map_commodity("Paddy(Common)") == "paddy"
    assert map_commodity("Paddy(Dhan)(Common)") == "paddy"
    for other in ("Green Chilli", "Ground Nut Seed", "Groundnut pods(raw)", "Onion Green"):
        assert map_commodity(other) is None
    assert map_commodity("Bengal Gram") is None
    assert map_commodity("") is None and map_commodity(None) is None


def test_normalize_record_fields():
    row, why = normalize_record(page()["records"][0])
    assert why is None
    assert row == {"mandi": ("Guntur", "Guntur", "Andhra Pradesh"), "crop": "red_chilli",
                   "variety": "Teja", "grade": "FAQ", "arrival_date": "2026-12-04",
                   "min_price": 13000.0, "max_price": 16500.0, "modal_price": 15000.0}


def test_variety_resource_casing():
    raw = {"State": "Telangana", "District": "Warangal", "Market": "Warangal",
           "Commodity": "Cotton", "Variety": "", "Grade": "", "Arrival_Date": "2024-01-15",
           "Min_Price": 6000, "Max_Price": 7000, "Modal_Price": 6500}
    row, why = normalize_record(raw)
    assert why is None and row["arrival_date"] == "2024-01-15"
    assert row["variety"] == "Other" and row["grade"] == "FAQ"


def test_normalize_all_fixture():
    rows, skipped = normalize_all(page()["records"])
    # Guntur dup collapses (last wins), zero modal / bad date / unknown crop dropped
    assert skipped == {"no_modal_price": 1, "bad_date": 1, "unknown_crop": 1}
    assert len(rows) == 3
    guntur = [r for r in rows if r["crop"] == "red_chilli"]
    assert len(guntur) == 1 and guntur[0]["modal_price"] == 15100.0
    vij = [r for r in rows if r["mandi"][0] == "Vijayawada"][0]
    assert vij["min_price"] is None and vij["modal_price"] == 2100.0


def test_dedupe_same_record_twice():
    row, _ = normalize_record(page()["records"][2])
    assert dedupe([row, dict(row)]) == [row]
    other = dict(row, grade="Medium")
    assert len(dedupe([row, other])) == 2


def test_numeric_prices_and_variety_kept():
    """Recent API records send prices as numbers, older ones as strings."""
    base = {"State": "Andhra Pradesh", "District": "Guntur", "Market": "Guntur APMC",
            "Commodity": "Dry Chillies", "Grade": "FAQ", "Arrival_Date": "04/12/2026"}
    red, _ = normalize_record({**base, "Variety": "Red", "Min_Price": 17000,
                               "Max_Price": 28500.0, "Modal_Price": 27500})
    white, _ = normalize_record({**base, "Variety": "White", "Min_Price": "12000",
                                 "Max_Price": "16,000", "Modal_Price": "15500"})
    assert (red["min_price"], red["max_price"], red["modal_price"]) == (17000.0, 28500.0, 27500.0)
    assert white["modal_price"] == 15500.0 and white["max_price"] == 16000.0
    assert red["mandi"] == ("Guntur", "Guntur", "Andhra Pradesh")
    # same mandi/crop/date, different variety -> two rows, both kept
    rows = dedupe([red, white])
    assert sorted((r["variety"], r["modal_price"]) for r in rows) == [("Red", 27500.0), ("White", 15500.0)]
