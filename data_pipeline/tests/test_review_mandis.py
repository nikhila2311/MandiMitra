"""review_mandis: name variants, query list, scoring, decisions (no network)."""
import pytest

import review_mandis as rv


def test_spelling_fixes_and_cleanup():
    assert rv.name_variants("Gooti")[0] == "Gooty"
    assert "Huzurabad" in rv.name_variants("Huzzurabad")
    v = rv.name_variants("Excise Colony,RBZ")
    assert v[0] == "Hanamkonda" and "Excise Colony" in v
    assert "Dindi" in rv.name_variants("Devarkonda (Dindi)")
    assert "Avanigadda" in rv.name_variants("Divi (HQ-Avanigadda)")
    assert rv.name_variants("Guramkonda Sub-Yard Of AMC Valmikipuram")[0] == "Guramkonda"
    assert "Mehdipatnam" in rv.name_variants("Mehndipatnam (Rythu Bazar)")


def test_generic_suffix_variants():
    assert {"Medipalli", "Medipalle"} <= set(rv.name_variants("Medipally AMC"))
    assert "Garidepalli" in rv.name_variants("Huzurnagar Garidepally")  # village = last word
    assert "Sullurpeta" in rv.name_variants("Sullurpet")


def test_query_templates_and_cap():
    qs = rv.query_list("Gooti", "Ananthapuramu", "Andhra Pradesh")
    assert qs[0] == "Gooty market yard, Ananthapuramu, Andhra Pradesh, India"
    assert "Gooty APMC, Andhra Pradesh, India" in qs
    assert "Gooty, Ananthapuramu, Andhra Pradesh, India" in qs
    assert "Gooty, Anantapur, Andhra Pradesh, India" in qs  # OSM district spelling
    assert "Gooty, Andhra Pradesh, India" in qs  # town only
    assert len(qs) <= 14 and len(qs) == len(set(qs))


VERIFIED = [
    {"name": "Anantapur", "district": "Ananthapuramu", "state": "Andhra Pradesh", "lat": 14.68, "lng": 77.60},
    {"name": "Tadipatri", "district": "Ananthapuramu", "state": "Andhra Pradesh", "lat": 14.91, "lng": 78.01},
    {"name": "Kalyandurg", "district": "Ananthapuramu", "state": "Andhra Pradesh", "lat": 14.55, "lng": 77.11},
]


def hit(lat, lng, district, name, state="Andhra Pradesh"):
    return {"lat": lat, "lng": lng, "name": name, "display_name": f"{name}, {district}, {state}",
            "address": {"state_district": district, "state": state}}


def test_scoring():
    anchor = rv.district_anchor("Ananthapuramu", "Andhra Pradesh", VERIFIED)
    assert anchor == (14.68, 77.6)
    # right town, right district, near the district's mandis
    assert rv.score(hit(15.12, 77.63, "Anantapur", "Gooty"), "Gooty", "Ananthapuramu", "Andhra Pradesh",
                    anchor)[0] == "high"
    # right district but a different place name -> medium
    assert rv.score(hit(15.0, 77.7, "Anantapur", "Pamidi"), "Gooty", "Ananthapuramu", "Andhra Pradesh",
                    anchor)[0] == "medium"
    # same name in another district, far away -> low
    assert rv.score(hit(17.4, 78.4, "Hyderabad", "Gooty", "Telangana"), "Gooty", "Ananthapuramu",
                    "Andhra Pradesh", anchor)[0] == "low"
    # outside AP/TS -> none
    assert rv.score(hit(12.9, 75.0, "Udupi", "Gooty", "Karnataka"), "Gooty", "Ananthapuramu",
                    "Andhra Pradesh", anchor)[0] == "none"


def test_district_split_counts_as_match():
    # Huzurabad is filed under Karimnagar but OSM says Hanumakonda (split from Karimnagar)
    h = hit(18.20, 79.40, "Hanumakonda", "Huzurabad", "Telangana")
    conf, _ = rv.score(h, "Huzurabad", "Karimnagar", "Telangana", (18.30, 79.20))
    assert conf == "high"


def test_suggest_one_picks_best_and_stops_at_high():
    class FakeNom:
        def __init__(self):
            self.calls = []

        def search_many(self, q):
            self.calls.append(q)
            if q.startswith("Gooty market yard"):
                return [hit(17.4, 78.4, "Hyderabad", "Gooty", "Telangana")]  # low
            if q.startswith("Gooty APMC"):
                return [hit(15.12, 77.63, "Anantapur", "Gooty")]  # high
            return []

    nom = FakeNom()
    s = rv.suggest_one(nom, {"name": "Gooti", "district": "Ananthapuramu", "state": "Andhra Pradesh"},
                       (14.68, 77.6))
    assert (s["confidence"], s["lat"], s["lng"]) == ("high", 15.12, 77.63)
    assert nom.calls[-1].startswith("Gooty APMC")  # stopped after the high hit


def test_parse_decisions():
    assert rv.parse_decision("12=ok") == (12, "ok", None)
    assert rv.parse_decision(" 7 = skip ") == (7, "skip", None)
    assert rv.parse_decision("34=16.30,80.45") == (34, "set", (16.30, 80.45))
    with pytest.raises(ValueError):
        rv.parse_decision("34=28.6,77.2")  # Delhi: outside AP/TS
    with pytest.raises(ValueError):
        rv.parse_decision("34=maybe")


def test_progress_target():
    ms = [{"geocode_status": "ok"}] * 312 + [{"geocode_status": "needs_review"}] * 60
    assert rv.progress(ms) == (312, 372, 23)  # 90% of 372 -> 335 needed
