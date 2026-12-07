"""fetch_runs bookkeeping: stale 'running' rows are closed at the next run's start."""
from datetime import datetime, timedelta, timezone

import db


class FakeQuery:
    def __init__(self, store, op, payload=None):
        self.store, self.op, self.payload, self.filters = store, op, payload, []

    def eq(self, k, v):
        self.filters.append(lambda r: r[k] == v)
        return self

    def lt(self, k, v):
        self.filters.append(lambda r: r[k] < v)
        return self

    def execute(self):
        if self.op == "insert":
            row = {"id": max((r["id"] for r in self.store), default=0) + 1,
                   "started_at": datetime.now(timezone.utc).isoformat(), **self.payload}
            self.store.append(row)
            return type("R", (), {"data": [row]})
        hit = [r for r in self.store if all(f(r) for f in self.filters)]
        for r in hit:
            r.update(self.payload)
        return type("R", (), {"data": hit})


class FakeTable:
    def __init__(self, store):
        self.store = store

    def update(self, payload):
        return FakeQuery(self.store, "update", payload)

    def insert(self, payload):
        return FakeQuery(self.store, "insert", payload)


class FakeClient:
    def __init__(self, rows):
        self.rows = rows

    def table(self, name):
        assert name == "fetch_runs"
        return FakeTable(self.rows)


def ago(hours):
    return (datetime.now(timezone.utc) - timedelta(hours=hours)).isoformat()


def test_start_run_fails_stale_running_rows_only():
    rows = [
        {"id": 14, "status": "running", "started_at": ago(5), "error": None},    # killed run
        {"id": 15, "status": "running", "started_at": ago(1), "error": None},    # still going
        {"id": 16, "status": "success", "started_at": ago(9), "error": None},
        {"id": 17, "status": "failed", "started_at": ago(9), "error": "HTTP 500"},
    ]
    sb = FakeClient(rows)
    new_id = db.start_run(sb, "fetch_prices")
    by_id = {r["id"]: r for r in rows}
    assert by_id[14]["status"] == "failed" and by_id[14]["error"] == "interrupted"
    assert by_id[14]["finished_at"]
    assert by_id[15]["status"] == "running"
    assert by_id[16]["status"] == "success" and "finished_at" not in by_id[16]
    assert by_id[17]["error"] == "HTTP 500"
    assert new_id == 18 and by_id[18]["status"] == "running"


def test_fail_stale_runs_count_and_threshold():
    rows = [{"id": 1, "status": "running", "started_at": ago(2.1)},
            {"id": 2, "status": "running", "started_at": ago(1.9)}]
    assert db.fail_stale_runs(FakeClient(rows)) == 1
    assert [r["status"] for r in rows] == ["failed", "running"]
