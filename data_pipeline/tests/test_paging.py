from datagov import iter_records


def fake(pages, total=None):
    calls = []

    def fetch(filters, offset, limit):
        calls.append(offset)
        i = len(calls) - 1
        recs = pages[i] if i < len(pages) else []
        return {"records": recs, "total": total}
    return fetch, calls


def recs(n, start=0):
    return [{"i": start + k} for k in range(n)]


def test_stops_on_short_page():
    f, calls = fake([recs(3), recs(3, 3), recs(1, 6)])
    out = list(iter_records(f, {}, page_size=3, delay=0))
    assert [r["i"] for r in out] == list(range(7)) and calls == [0, 3, 6]


def test_stops_on_empty_page_when_exact_multiple():
    f, calls = fake([recs(3), recs(3, 3), []])
    assert len(list(iter_records(f, {}, page_size=3, delay=0))) == 6 and len(calls) == 3


def test_stops_when_total_reached():
    f, calls = fake([recs(3), recs(3, 3), recs(3, 6)], total=6)
    assert len(list(iter_records(f, {}, page_size=3, delay=0))) == 6 and calls == [0, 3]


def test_total_as_string_and_max_pages():
    f, calls = fake([recs(2)] * 100, total="garbage")
    assert len(list(iter_records(f, {}, page_size=2, delay=0, max_pages=5))) == 10


def test_sleeps_between_pages_only():
    slept = []
    f, _ = fake([recs(2), recs(1)])
    list(iter_records(f, {}, page_size=2, delay=0.5, sleep=slept.append))
    assert slept == [0.5]
