from normalize import norm_name, norm_state
from seed_mandis import SEED, seed_rows


def test_seed_size_and_unique_keys():
    rows = seed_rows()
    assert 25 <= len(rows) <= 35
    keys = [(r["name"], r["district"], r["state"]) for r in rows]
    assert len(set(keys)) == len(keys)


def test_seed_matches_fetch_normalisation():
    """Same strings fetch_prices would store, so the daily job upserts onto them."""
    for r in seed_rows():
        assert r["name"] == norm_name(r["name"])
        assert r["district"] == norm_name(r["district"])
        assert r["state"] in ("Andhra Pradesh", "Telangana")
        assert norm_state(r["state"]) == r["state"]


def test_both_states_and_key_markets_present():
    names = {n for n, *_ in SEED}
    assert {"Guntur", "Warangal", "Khammam", "Kurnool", "Bowenpally"} <= names
    assert {s for _, _, s, _ in SEED} == {"Andhra Pradesh", "Telangana"}


def test_missing_seeds_skips_markets_from_real_data():
    from seed_mandis import missing_seeds
    rows = seed_rows()
    existing = {("Guntur", "Guntur", "Andhra Pradesh"), ("Warangal", "Warangal", "Telangana")}
    todo, have = missing_seeds(rows, existing)
    assert len(have) == 2 and len(todo) == len(rows) - 2
    assert ("Guntur", "Guntur", "Andhra Pradesh") not in {(r["name"], r["district"], r["state"]) for r in todo}
