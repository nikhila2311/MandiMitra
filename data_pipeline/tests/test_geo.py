from geo import district_matches, in_apts, maps_link, sanity_status

GUNTUR = (16.3067, 80.4365)


def test_bbox():
    assert in_apts(*GUNTUR)
    assert in_apts(17.385, 78.4867)          # Hyderabad
    assert not in_apts(20.2961, 85.8245)     # Bhubaneswar
    assert not in_apts(19.076, 72.8777)      # Mumbai
    assert not in_apts(28.61, 77.21)         # Delhi
    assert not in_apts(None, 80) and not in_apts("x", "y")


def test_outside_apts_needs_review():
    assert sanity_status(28.61, 77.21, {"state": "Delhi"}, "Guntur") == "needs_review"
    assert sanity_status(None, None, None, "Guntur") == "needs_review"


def test_inside_ok_and_district_checks():
    addr = {"state": "Andhra Pradesh", "state_district": "Guntur District"}
    assert sanity_status(*GUNTUR, addr, "Guntur") == "ok"
    assert sanity_status(*GUNTUR, {"state": "Andhra Pradesh"}, "Guntur") == "ok"  # no district given
    assert sanity_status(*GUNTUR, {"state": "Andhra Pradesh", "state_district": "Prakasam"},
                         "Guntur") == "needs_review"
    # inside bbox but wrong state (e.g. Karnataka border area)
    assert sanity_status(15.0, 77.0, {"state": "Karnataka"}, "Bellary") == "needs_review"


def test_district_fuzzy():
    assert district_matches("Ranga Reddy", {"state_district": "Rangareddy"})
    assert district_matches("Visakhapatnam", {"county": "Visakhapatnam Urban"})
    assert district_matches("Guntur", {}) is None


def test_maps_link():
    assert maps_link(1.5, 2.5) == "https://www.google.com/maps?q=1.5,2.5"
    assert maps_link(None, 2) == ""
