"""Load prices + mandis + crops from Supabase into one DataFrame, cached to disk
(data_pipeline/cache/ml/prices.parquet, gitignored). Read-only."""
import logging
import sys
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from config import CACHE_DIR  # noqa: E402

log = logging.getLogger("ml.load")
ML_CACHE = CACHE_DIR / "ml"
PRICES_FILE = ML_CACHE / "prices.parquet"
COLS = ["mandi_id", "crop", "variety", "grade", "date", "modal", "district", "state"]


def _select_paged(sb, table: str, cols: str, page: int = 1000, **gte) -> list[dict]:
    """Keyset paging on id (fast on 100k+ rows, unlike growing offsets)."""
    out, last = [], 0
    while True:
        q = sb.table(table).select(cols).gt("id", last)
        for k, v in gte.items():
            q = q.gte(k, v)
        rows = q.order("id").limit(page).execute().data
        out += rows
        if len(rows) < page:
            return out
        last = rows[-1]["id"]


def fetch_from_db(since: str | None = None) -> pd.DataFrame:
    import db
    sb = db.client()
    crops = {r["id"]: r["canonical_name"] for r in _select_paged(sb, "crops", "id,canonical_name")}
    mandis = pd.DataFrame(_select_paged(sb, "mandis", "id,district,state"))
    extra = {"arrival_date": since} if since else {}
    p = pd.DataFrame(_select_paged(
        sb, "prices", "id,mandi_id,crop_id,variety,grade,arrival_date,modal_price", **extra))
    return to_frame(p, mandis, crops)


def to_frame(prices: pd.DataFrame, mandis: pd.DataFrame, crops: dict) -> pd.DataFrame:
    df = prices.merge(mandis.rename(columns={"id": "mandi_id"}), on="mandi_id", how="left")
    df["crop"] = df["crop_id"].map(crops)
    df["date"] = pd.to_datetime(df["arrival_date"])
    df["modal"] = df["modal_price"].astype(float)
    return df[COLS].sort_values(["mandi_id", "crop", "variety", "date"]).reset_index(drop=True)


def load_prices(refresh: bool = False) -> pd.DataFrame:
    if PRICES_FILE.exists() and not refresh:
        return pd.read_parquet(PRICES_FILE)
    df = fetch_from_db()
    ML_CACHE.mkdir(parents=True, exist_ok=True)
    df.to_parquet(PRICES_FILE, index=False)
    log.info("cached %d price rows -> %s", len(df), PRICES_FILE)
    return df


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    d = load_prices(refresh=True)
    print(len(d), d["date"].min().date(), d["date"].max().date())
    print(d.groupby("crop").size())
