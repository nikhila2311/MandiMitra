from merge_mandis import plan_merges, similar_names

TS, AP = "Telangana", "Andhra Pradesh"


def m(i, name, dist, state=TS):
    return {"id": i, "name": name, "district": dist, "state": state}


def test_split_pairs_merge_into_new_district():
    pairs, unresolved = plan_merges([
        m(1, "Kesamudram", "Warangal"), m(2, "Kesamudram", "Mahabubabad"),
        m(3, "Madanapalli", "Chittor", AP), m(4, "Madanapalli", "Annamayya", AP),
        m(5, "Guntur", "Guntur", AP),
    ])
    assert {(p["from_id"], p["to_id"]) for p in pairs} == {(1, 2), (3, 4)}
    assert unresolved == []


def test_unrelated_districts_are_not_merged():
    pairs, unresolved = plan_merges([
        m(1, "Rompicherla", "Chittor", AP), m(2, "Rompicherla", "Palnadu", AP),
        m(3, "Ibrahimpatnam", "Ranga Reddy"), m(4, "Ibrahimpatnam", "Karimnagar"),
    ])
    assert pairs == []
    assert {u[1] for u in unresolved} == {"Rompicherla", "Ibrahimpatnam"}


def test_overrides_for_data_errors_and_spelling():
    pairs, unresolved = plan_merges([
        m(1, "Madhira", "Mahbubnagar"), m(2, "Madhira", "Khammam"),
        m(3, "Badepalli", "Mahbubnagar"), m(4, "Badepally", "Mahbubnagar"),
    ])
    assert {(p["from_id"], p["to_id"]) for p in pairs} == {(1, 2), (3, 4)}
    assert unresolved == []


def test_three_way_split_all_old_into_one_new():
    pairs, _ = plan_merges([m(1, "Jangaon", "Warangal"), m(2, "Jangaon", "Jangaon")])
    assert [(p["from_id"], p["to_id"]) for p in pairs] == [(1, 2)]


def test_similar_names_reported():
    assert similar_names([m(1, "Badepalli", "Mahbubnagar"), m(2, "Badepally", "Mahbubnagar"),
                          m(3, "Guntur", "Guntur", AP)]) == [("Mahbubnagar", "Badepalli", "Badepally")]
