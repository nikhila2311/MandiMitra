"""Our 6 crops -> exact Agmarknet commodity names, confirmed from the live
variety-wise resource on 2026-12-06 (AP + TS, 05/12/2026).

Deliberately excluded (different product, not comparable prices):
  'Green Chilli' (fresh), 'Ground Nut Seed' (kernels, ~Rs 10-14.5k),
  'Groundnut pods(raw)' (wet pods, ~Rs 3.5-4k), 'Onion Green', 'Rice'.
'Paddy(Dhan)(Common)' is the older Agmarknet name, kept for history rows."""
CROPS: dict[str, list[str]] = {
    "red_chilli": ["Dry Chillies", "Chili Red"],
    "cotton": ["Cotton"],
    "paddy": ["Paddy(Common)", "Paddy(Dhan)(Common)"],
    "groundnut": ["Groundnut"],
    "tomato": ["Tomato"],
    "onion": ["Onion"],
}

COMMODITY_TO_CROP = {n.lower(): crop for crop, names in CROPS.items() for n in names}
