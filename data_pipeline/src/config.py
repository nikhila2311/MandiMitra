"""Shared configuration. Secrets come from the repo-root .env (never logged)."""
import os
from pathlib import Path

from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parents[2]
PIPELINE = ROOT / "data_pipeline"
CACHE_DIR = PIPELINE / "cache"
OUTPUT_DIR = PIPELINE / "output"
RAW_HISTORY_DIR = PIPELINE / "raw_history"

load_dotenv(ROOT / ".env")

DATA_GOV_BASE = "https://api.data.gov.in/resource/"
# "Current Daily Price of Various Commodities from Various Markets (Mandi)"
RES_CURRENT = "9ef84268-d588-465a-a308-a864a43d0070"
# "Variety-wise Daily Market Prices Data of Commodity"
RES_VARIETY = "35985678-0d79-46b4-9ed6-6f13308a1d24"

STATES = ["Andhra Pradesh", "Telangana"]


def env(name: str, required: bool = True) -> str | None:
    val = os.environ.get(name, "").strip()
    if required and not val:
        raise SystemExit(f"Missing required env var {name} (set it in .env)")
    return val or None
