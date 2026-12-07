"""Supabase helpers (service role; never log the key)."""
from datetime import datetime, timedelta, timezone

import logging

from supabase import Client, create_client

logging.getLogger("httpx").setLevel(logging.WARNING)  # don't log every request URL

from config import env

CHUNK = 500
log = logging.getLogger("db")


def client() -> Client:
    return create_client(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"))


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def select_all(sb: Client, table: str, cols: str, page: int = 1000, **eq) -> list[dict]:
    out, start = [], 0
    while True:
        q = sb.table(table).select(cols)
        for k, v in eq.items():
            q = q.eq(k, v)
        rows = q.order("id").range(start, start + page - 1).execute().data
        out += rows
        if len(rows) < page:
            return out
        start += page


def count(sb: Client, table: str) -> int:
    return sb.table(table).select("id", count="exact").limit(1).execute().count


def sync_crops(sb: Client) -> None:
    """Make crops.agmarknet_names match crops.py (code is the source of truth)."""
    from crops import CROPS
    sb.table("crops").upsert([{"canonical_name": c, "agmarknet_names": names}
                              for c, names in CROPS.items()],
                             on_conflict="canonical_name").execute()


def crop_ids(sb: Client) -> dict[str, int]:
    return {r["canonical_name"]: r["id"] for r in select_all(sb, "crops", "id,canonical_name")}


def mandi_keys(sb: Client) -> dict[tuple, int]:
    """(name, district, state) -> mandi id, including mandi_aliases (old district
    spellings of merged mandis), so history rows never re-create a duplicate."""
    ids = {(r["name"], r["district"], r["state"]): r["id"]
           for r in select_all(sb, "mandis", "id,name,district,state")}
    for a in select_all(sb, "mandi_aliases", "id,name,district,state,mandi_id"):
        ids.setdefault((a["name"], a["district"], a["state"]), a["mandi_id"])
    return ids


def ensure_mandis(sb: Client, keys: set[tuple]) -> dict[tuple, int]:
    """Insert unseen (name, district, state) as pending; return key -> id."""
    ids = mandi_keys(sb)
    new = [{"name": n, "district": d, "state": s, "geocode_status": "pending"}
           for (n, d, s) in sorted(keys - ids.keys())]
    for i in range(0, len(new), CHUNK):
        sb.table("mandis").upsert(new[i:i + CHUNK], on_conflict="name,district,state",
                                  ignore_duplicates=True).execute()
    return mandi_keys(sb) if new else ids


def price_payload(rows: list[dict], cids: dict, mids: dict, source: str, fetched: str) -> list[dict]:
    """DB rows, one per unique key: two source spellings of one mandi (old/new
    district) can map to the same mandi_id - last one wins, like normalize.dedupe."""
    out = {}
    for r in rows:
        p = {"mandi_id": mids[r["mandi"]], "crop_id": cids[r["crop"]], "variety": r["variety"],
             "grade": r["grade"], "arrival_date": r["arrival_date"], "min_price": r["min_price"],
             "max_price": r["max_price"], "modal_price": r["modal_price"], "source": source,
             "fetched_at": fetched}
        out[(p["mandi_id"], p["crop_id"], p["variety"], p["grade"], p["arrival_date"])] = p
    return list(out.values())


def upsert_prices(sb: Client, rows: list[dict], source: str) -> int:
    """rows are normalize.py rows. Returns number of rows sent."""
    cids = crop_ids(sb)
    mids = ensure_mandis(sb, {r["mandi"] for r in rows})
    payload = price_payload(rows, cids, mids, source, now_iso())
    for i in range(0, len(payload), CHUNK):
        sb.table("prices").upsert(payload[i:i + CHUNK],
                                  on_conflict="mandi_id,crop_id,variety,grade,arrival_date").execute()
    return len(payload)


STALE_RUN_HOURS = 2


def fail_stale_runs(sb: Client, hours: float = STALE_RUN_HOURS) -> int:
    """Mark 'running' rows started more than `hours` ago as failed/'interrupted'
    (a run killed mid-way never calls finish_run). -> rows changed."""
    cutoff = (datetime.now(timezone.utc) - timedelta(hours=hours)).isoformat()
    rows = (sb.table("fetch_runs")
            .update({"status": "failed", "error": "interrupted", "finished_at": now_iso()})
            .eq("status", "running").lt("started_at", cutoff).execute().data)
    return len(rows or [])


def start_run(sb: Client, job: str) -> int:
    n = fail_stale_runs(sb)
    if n:
        log.warning("marked %d stale 'running' fetch_runs row(s) as interrupted", n)
    return sb.table("fetch_runs").insert({"job": job, "status": "running"}).execute().data[0]["id"]


def finish_run(sb: Client, run_id: int, status: str, fetched=None, upserted=None, error=None):
    sb.table("fetch_runs").update({
        "finished_at": now_iso(), "status": status, "rows_fetched": fetched,
        "rows_upserted": upserted, "error": (error or None) and str(error)[:2000],
    }).eq("id", run_id).execute()
