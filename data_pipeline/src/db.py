"""Supabase helpers (service role; never log the key)."""
from datetime import datetime, timezone

import logging

from supabase import Client, create_client

logging.getLogger("httpx").setLevel(logging.WARNING)  # don't log every request URL

from config import env

CHUNK = 500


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


def crop_ids(sb: Client) -> dict[str, int]:
    return {r["canonical_name"]: r["id"] for r in select_all(sb, "crops", "id,canonical_name")}


def ensure_mandis(sb: Client, keys: set[tuple]) -> dict[tuple, int]:
    """Insert unseen (name, district, state) as pending; return key -> id."""
    def load():
        return {(r["name"], r["district"], r["state"]): r["id"]
                for r in select_all(sb, "mandis", "id,name,district,state")}
    ids = load()
    new = [{"name": n, "district": d, "state": s, "geocode_status": "pending"}
           for (n, d, s) in sorted(keys - ids.keys())]
    for i in range(0, len(new), CHUNK):
        sb.table("mandis").upsert(new[i:i + CHUNK], on_conflict="name,district,state",
                                  ignore_duplicates=True).execute()
    return load() if new else ids


def upsert_prices(sb: Client, rows: list[dict], source: str) -> int:
    """rows are normalize.py rows. Returns number of rows sent."""
    cids = crop_ids(sb)
    mids = ensure_mandis(sb, {r["mandi"] for r in rows})
    fetched = now_iso()
    payload = [{
        "mandi_id": mids[r["mandi"]], "crop_id": cids[r["crop"]], "variety": r["variety"],
        "grade": r["grade"], "arrival_date": r["arrival_date"], "min_price": r["min_price"],
        "max_price": r["max_price"], "modal_price": r["modal_price"], "source": source,
        "fetched_at": fetched,
    } for r in rows]
    for i in range(0, len(payload), CHUNK):
        sb.table("prices").upsert(payload[i:i + CHUNK],
                                  on_conflict="mandi_id,crop_id,variety,grade,arrival_date").execute()
    return len(payload)


def start_run(sb: Client, job: str) -> int:
    return sb.table("fetch_runs").insert({"job": job, "status": "running"}).execute().data[0]["id"]


def finish_run(sb: Client, run_id: int, status: str, fetched=None, upserted=None, error=None):
    sb.table("fetch_runs").update({
        "finished_at": now_iso(), "status": status, "rows_fetched": fetched,
        "rows_upserted": upserted, "error": (error or None) and str(error)[:2000],
    }).eq("id", run_id).execute()
