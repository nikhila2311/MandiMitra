"""Our 6 crops -> exact Agmarknet commodity names (PROVISIONAL, to be confirmed from live API)."""
CROPS: dict[str, list[str]] = {
    "red_chilli": ["Dry Chillies"],
    "cotton": ["Cotton"],
    "paddy": ["Paddy(Dhan)(Common)"],
    "groundnut": ["Groundnut"],
    "tomato": ["Tomato"],
    "onion": ["Onion"],
}

COMMODITY_TO_CROP = {n.lower(): crop for crop, names in CROPS.items() for n in names}
