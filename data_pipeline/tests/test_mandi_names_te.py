"""mandi_names_te.py: no network (Gemini is faked)."""
import csv

import pytest

import mandi_names_te as m

MANDIS = [
    {"id": 1, "name": "Guntur", "district": "Guntur", "state": "Andhra Pradesh"},
    {"id": 2, "name": "Pendurthi", "district": "Visakhapatnam", "state": "Andhra Pradesh"},
    {"id": 3, "name": "Hyderabad (F&V)", "district": "Hyderabad", "state": "Telangana"},
]


def gemini_json(items):
    import json
    return {"candidates": [{"content": {"parts": [{"text": json.dumps(items, ensure_ascii=False)}]}}]}


def test_valid_te():
    assert m.valid_te("గుంటూరు")
    assert m.valid_te("హైదరాబాద్ (పండ్లు, కూరగాయలు)")
    assert not m.valid_te("Guntur")
    assert not m.valid_te("గుంటూరు F&V")
    assert not m.valid_te("")
    assert not m.valid_te("గ" * 81)


def test_parse_response_keeps_only_valid_names_for_batch_ids():
    j = gemini_json([
        {"id": 1, "name_te": " గుంటూరు "},
        {"id": 2, "name_te": "Pendurthi"},       # not Telugu -> dropped (English fallback)
        {"id": 99, "name_te": "వేరే"},            # not in the batch
    ])
    assert m.parse_response(j, MANDIS) == {1: "గుంటూరు"}
    assert m.parse_response({"candidates": [{"content": {"parts": [{"text": "not json"}]}}]}, MANDIS) == {}


def test_dry_run_writes_csv_without_calling_gemini(tmp_path):
    out = tmp_path / "names.csv"

    def boom(_batch):
        raise AssertionError("Gemini must not be called in a dry run")

    rows = m.generate(MANDIS, boom, out=out, dry_run=True)
    assert [r["status"] for r in rows] == ["dry_run"] * 3
    with out.open(encoding="utf-8-sig") as f:
        got = list(csv.DictReader(f))
    assert [r["name"] for r in got] == ["Guntur", "Pendurthi", "Hyderabad (F&V)"]
    assert all(r["name_te"] == "" for r in got)


def test_generate_batches_and_pauses(tmp_path):
    calls, sleeps = [], []

    def fake(batch):
        calls.append([x["id"] for x in batch])
        return {1: "గుంటూరు", 2: "పెందుర్తి"}

    rows = m.generate(MANDIS, fake, out=tmp_path / "n.csv", batch_size=2, sleep=sleeps.append)
    assert calls == [[1, 2], [3]]
    assert sleeps == [m.PAUSE_S]
    assert [(r["name_te"], r["status"]) for r in rows] == [("గుంటూరు", "ok"), ("పెందుర్తి", "ok"), ("", "missing")]


def test_gemini_caller_retries_on_503_and_never_puts_key_in_url():
    class Resp:
        def __init__(self, code, body=None):
            self.status_code, self._b = code, body

        def json(self):
            return self._b

    class Session:
        def __init__(self):
            self.urls, self.headers = [], []
            self.replies = [Resp(503), Resp(200, gemini_json([{"id": 1, "name_te": "గుంటూరు"}]))]

        def post(self, url, json, headers, timeout):
            self.urls.append(url)
            self.headers.append(headers)
            return self.replies.pop(0)

    s = Session()
    call = m.gemini_caller("SECRET", "gemini-3.5-flash-lite", session=s, sleep=lambda _: None)
    assert call(MANDIS[:1]) == {1: "గుంటూరు"}
    assert len(s.urls) == 2
    assert all("SECRET" not in u for u in s.urls)
    assert s.headers[0]["x-goog-api-key"] == "SECRET"


def test_gemini_caller_raises_on_400():
    class S:
        def post(self, *a, **k):
            class R:
                status_code = 400
            return R()

    with pytest.raises(RuntimeError, match="400"):
        m.gemini_caller("k", "x", session=S(), sleep=lambda _: None)(MANDIS)


def test_read_reviewed_and_apply_dry_run(tmp_path, capsys):
    p = tmp_path / "r.csv"
    with p.open("w", newline="", encoding="utf-8-sig") as f:
        w = csv.DictWriter(f, fieldnames=m.FIELDS)
        w.writeheader()
        w.writerow({"id": 1, "name": "Guntur", "name_te": "గుంటూరు", "status": "ok"})
        w.writerow({"id": 2, "name": "Pendurthi", "name_te": "", "status": "missing"})   # empty: ignored
        w.writerow({"id": 3, "name": "Hyderabad (F&V)", "name_te": "Hyd", "status": "ok"})  # invalid: skipped
    updates, problems = m.read_reviewed(p)
    assert updates == [(1, "గుంటూరు")]
    assert len(problems) == 1 and "id 3" in problems[0]

    class NoDb:
        def table(self, _):
            raise AssertionError("dry run must not touch the database")

    assert m.apply(updates, NoDb(), dry_run=True) == 1
    assert "would set mandi 1 name_te = గుంటూరు" in capsys.readouterr().out


def test_apply_writes_each_row():
    done = []

    class Q:
        def __init__(self, vals):
            self.vals = vals

        def eq(self, col, v):
            done.append((v, self.vals["name_te"]))
            return self

        def execute(self):
            return None

    class T:
        def update(self, vals):
            return Q(vals)

    class Db:
        def table(self, name):
            assert name == "mandis"
            return T()

    assert m.apply([(1, "గుంటూరు"), (2, "పెందుర్తి")], Db()) == 2
    assert done == [(1, "గుంటూరు"), (2, "పెందుర్తి")]
