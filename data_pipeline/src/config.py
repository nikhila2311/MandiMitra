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

# District spellings exactly as the variety-wise resource returns them (all seen in
# live data, 2026-12-06). Old (pre-split) district names also appear in history rows;
# mandi_aliases maps those to the current mandi.
AGMARKNET_DISTRICTS = {
    "Andhra Pradesh": [
        "Alluri Sitharama Raju", "Anakapally", "Ananthapuramu", "Annamayya", "Bapatla",
        "Chittor", "Dr.B.R.A.Konaseema", "East Godavari", "Eluru", "Guntur", "Kakinada",
        "Krishna", "Kurnool", "Markapuram", "NTR", "Nandyal", "Palnadu",
        "Parvathipuram Manyam", "Prakasam", "SPSR Nellore", "Sri Sathya Sai", "Srikakulam",
        "Tirupathi", "Vijayanagaram", "Visakhapatnam", "West Godavari", "YSR Kadapa",
    ],
    "Telangana": [
        "Adilabad", "Bhadradri Kothagudem", "Hanumakonda", "Hyderabad", "Jogulamba Gadwal",
        "Karimnagar", "Khammam", "Mahbubnagar", "Mancherial", "Medak", "Medchal Malkajgiri",
        "Nagarkurnool", "Nalgonda", "Narayanpet", "Nirmal", "Nizamabad", "Rajanna Siricilla",
        "Ranga Reddy", "Sangareddy", "Siddipet", "Suryapet", "Vikarabad", "Wanaparthy",
        "Warangal",
        "Asifabad", "Bhupalapally", "Jagtial", "Mahabubabad", "Peddapalli",  # seen 04/12/2026
        "Jangaon", "Mulugu", "Yadadri Bhuvanagiri",  # seen in 3-year backfill
        # No "Kamareddy": Agmarknet files its markets (Banswada, Bichkunda, Madnoor,
        # Pitlam, Yellareddy) under Nizamabad (checked 2026-12-06, District=Kamareddy -> 0).
    ],
}


# old (Agmarknet) district -> districts carved out of it (Agmarknet spellings)
LINEAGE = {
    "Telangana": {
        "Adilabad": {"Asifabad", "Mancherial", "Nirmal"},
        "Karimnagar": {"Jagtial", "Peddapalli", "Rajanna Siricilla", "Bhupalapally", "Hanumakonda"},
        "Khammam": {"Bhadradri Kothagudem", "Mahabubabad"},
        "Mahbubnagar": {"Nagarkurnool", "Jogulamba Gadwal", "Wanaparthy", "Narayanpet",
                        "Ranga Reddy", "Vikarabad"},
        "Medak": {"Siddipet", "Sangareddy"},
        "Nalgonda": {"Suryapet", "Yadadri Bhuvanagiri"},
        "Ranga Reddy": {"Vikarabad", "Medchal Malkajgiri"},
        "Warangal": {"Hanumakonda", "Jangaon", "Mahabubabad", "Mulugu", "Bhupalapally"},
        "Hyderabad": {"Ranga Reddy", "Medchal Malkajgiri"},  # city-edge markets relabelled
    },
    "Andhra Pradesh": {
        "Kurnool": {"Nandyal"},
        "Chittor": {"Annamayya", "Tirupathi"},
        "East Godavari": {"Kakinada", "Dr.B.R.A.Konaseema"},
        "West Godavari": {"Eluru"},
        "Krishna": {"NTR", "Eluru"},
        "Visakhapatnam": {"Alluri Sitharama Raju", "Anakapally"},
        "Guntur": {"Palnadu", "Bapatla"},
        "Prakasam": {"Markapuram", "Bapatla"},
        "Ananthapuramu": {"Sri Sathya Sai"},
        "SPSR Nellore": {"Tirupathi"},
        "YSR Kadapa": {"Annamayya"},
    },
}

# Agmarknet district spelling -> other names Nominatim/OSM uses for it.
DISTRICT_GEO_NAMES = {
    "SPSR Nellore": ["Sri Potti Sriramulu Nellore", "Nellore"],
    "Chittor": ["Chittoor"], "Tirupathi": ["Tirupati"], "Ananthapuramu": ["Anantapur"],
    "Vijayanagaram": ["Vizianagaram"], "Anakapally": ["Anakapalli"],
    "Dr.B.R.A.Konaseema": ["Konaseema", "Dr. B.R. Ambedkar Konaseema"],
    "YSR Kadapa": ["Kadapa", "Cuddapah"], "Mahbubnagar": ["Mahabubnagar"],
    "Rajanna Siricilla": ["Rajanna Sircilla", "Sircilla"],
    "Bhupalapally": ["Jayashankar Bhupalapally", "Jayashankar Bhupalpally"],
    "Asifabad": ["Kumuram Bheem Asifabad", "Komaram Bheem Asifabad"],
    "Medchal Malkajgiri": ["Medchal-Malkajgiri", "Medchal Malkajgiri"],
    "Hanumakonda": ["Hanamkonda", "Warangal Urban"], "Warangal": ["Warangal Rural"],
    "Yadadri Bhuvanagiri": ["Yadadri", "Bhuvanagiri"],
    "Nizamabad": ["Kamareddy"],  # Agmarknet files Kamareddy markets under Nizamabad
}


def env(name: str, required: bool = True) -> str | None:
    val = os.environ.get(name, "").strip()
    if required and not val:
        raise SystemExit(f"Missing required env var {name} (set it in .env)")
    return val or None
