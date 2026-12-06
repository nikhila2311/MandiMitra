"""Merge duplicate mandis created by the 2016 (TS) / 2022 (AP) district splits.

Agmarknet history rows carry the old district (Kesamudram | Warangal), current rows
the new one (Kesamudram | Mahabubabad). A pair is merged only if the two districts
are an old -> new split in LINEAGE, or listed in OVERRIDES; everything else
(e.g. two different villages called Rompicherla) is left alone and reported.

    python data_pipeline/src/merge_mandis.py            # dry run: print plan, write output/merge_plan.json
    python data_pipeline/src/merge_mandis.py --apply    # one merge_mandis() RPC = one transaction
Needs supabase/migrations/004_mandi_merge.sql for --apply.
"""
import argparse
import json
import logging
import sys
from collections import defaultdict
from difflib import SequenceMatcher

from datetime import datetime

from config import LINEAGE, OUTPUT_DIR, PIPELINE

BACKUP_DIR = PIPELINE / "backup"

log = logging.getLogger("merge_mandis")

# (state, from name, from district) -> (to name, to district): Agmarknet data errors
# and spelling variants of the same market. Target = spelling in the most recent data
# (checked 2026-12-06). Chains are fine (A -> B, then B -> C moves A's alias to C).
OVERRIDES = {
    # Khammam towns mis-filed under Mahbubnagar
    ("Telangana", "Enkoor", "Mahbubnagar"): ("Enkoor", "Khammam"),
    ("Telangana", "Madhira", "Mahbubnagar"): ("Madhira", "Khammam"),
    ("Telangana", "Nelakondapally", "Mahbubnagar"): ("Nelakondapally", "Khammam"),
    ("Telangana", "Sathupally", "Mahbubnagar"): ("Sattupally", "Khammam"),
    # spelling variants
    ("Telangana", "Sathupally", "Khammam"): ("Sattupally", "Khammam"),
    ("Telangana", "Sattupalli", "Khammam"): ("Sattupally", "Khammam"),
    ("Telangana", "Badepalli", "Mahbubnagar"): ("Badepally", "Mahbubnagar"),
    ("Telangana", "Laxettipet", "Adilabad"): ("Luxettipet", "Mancherial"),
    ("Telangana", "Mancharial", "Adilabad"): ("Mancherial", "Mancherial"),
    ("Telangana", "Ibrahimputnam", "Ranga Reddy"): ("Ibrahimpatnam", "Ranga Reddy"),
    ("Telangana", "Togguta", "Medak"): ("Thoguta", "Siddipet"),
    ("Telangana", "Huzumnagar (Garidepally)", "Nalgonda"): ("Huzurnagar Garidepally", "Nalgonda"),
    ("Telangana", "Huzurnagar (Matampally)", "Nalgonda"): ("Huzurnagar Matampally", "Nalgonda"),
}


def is_split(state: str, old: str, new: str) -> bool:
    return new in LINEAGE.get(state, {}).get(old, set())


def plan_merges(mandis: list[dict]) -> tuple[list[dict], list[tuple]]:
    """mandis: rows with id, name, district, state. Returns (pairs, unresolved groups).
    pair = {from_id, to_id, from, to, reason}."""
    by_key = {(m["state"], m["name"], m["district"]): m for m in mandis}
    groups = defaultdict(list)
    for m in mandis:
        groups[(m["state"], m["name"])].append(m)
    pairs, unresolved, used = [], [], set()

    for (state, name, dist), (tname, tdist) in OVERRIDES.items():
        src, dst = by_key.get((state, name, dist)), by_key.get((state, tname, tdist))
        if src and dst:
            pairs.append(_pair(src, dst, "agmarknet data error / spelling variant"))
            used.add(src["id"])

    for (state, name), ms in sorted(groups.items()):
        ms = [m for m in ms if m["id"] not in used]
        if len(ms) < 2:
            continue
        dists = {m["district"]: m for m in ms}
        # target = the district no other member's district was split into it from
        news = [d for d in dists if any(is_split(state, o, d) for o in dists if o != d)]
        olds = [d for d in dists if d not in news]
        if len(news) == 1 and all(is_split(state, o, news[0]) for o in olds):
            to = dists[news[0]]
            for o in olds:
                pairs.append(_pair(dists[o], to, f"district split: {o} -> {news[0]}"))
        else:
            unresolved.append((state, name, sorted(dists)))
    return pairs, unresolved


def _pair(src: dict, dst: dict, reason: str) -> dict:
    return {"from_id": src["id"], "to_id": dst["id"], "reason": reason,
            "from": f"{src['name']} | {src['district']}", "to": f"{dst['name']} | {dst['district']}"}


def similar_names(mandis: list[dict], threshold: float = 0.85) -> list[tuple]:
    """Same district, near-identical names (possible spelling variants) - report only."""
    out = []
    by = defaultdict(list)
    for m in mandis:
        by[(m["state"], m["district"])].append(m["name"])
    for (state, dist), names in by.items():
        names = sorted(set(names))
        for i, a in enumerate(names):
            for b in names[i + 1:]:
                if SequenceMatcher(None, a.lower(), b.lower()).ratio() >= threshold:
                    out.append((dist, a, b))
    return out


def stats(sb, mandi_id: int) -> tuple[int, str | None]:
    r = sb.table("prices").select("arrival_date", count="exact").eq("mandi_id", mandi_id) \
        .order("arrival_date", desc=True).limit(1).execute()
    return r.count or 0, (r.data[0]["arrival_date"] if r.data else None)


def backup(sb, db, pairs: list[dict]) -> "Path":
    """Write mandis, mandi_aliases, the plan and every price row of every mandi in the
    plan (both sides) to data_pipeline/backup/merge_<timestamp>/. Verifies counts."""
    out = BACKUP_DIR / f"merge_{datetime.now():%Y%m%d_%H%M%S}"
    out.mkdir(parents=True, exist_ok=False)
    mandis = db.select_all(sb, "mandis", "*")
    aliases = db.select_all(sb, "mandi_aliases", "*")
    ids = sorted({p["from_id"] for p in pairs} | {p["to_id"] for p in pairs})
    prices = []
    for i in range(0, len(ids), 50):
        chunk, start = ids[i:i + 50], 0
        while True:
            rows = sb.table("prices").select("*").in_("mandi_id", chunk).order("id")                 .range(start, start + 999).execute().data
            prices += rows
            if len(rows) < 1000:
                break
            start += 1000
    expected = sum(p["from_rows"] for p in pairs) + sum(
        {p["to_id"]: p["to_rows"] for p in pairs}.values())
    if len(prices) != expected or len({r["id"] for r in prices}) != len(prices):
        raise SystemExit(f"backup check failed: got {len(prices)} price rows, expected {expected}")
    for name, data in (("mandis", mandis), ("mandi_aliases", aliases), ("plan", pairs),
                       ("prices_affected", prices)):
        (out / f"{name}.json").write_text(json.dumps(data, ensure_ascii=False), "utf-8")
    log.info("backup: %s (mandis %d, aliases %d, affected price rows %d)",
             out, len(mandis), len(aliases), len(prices))
    return out


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true", help="run the merge (one transaction)")
    a = ap.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    import db
    sb = db.client()
    mandis = db.select_all(sb, "mandis", "id,name,district,state")
    pairs, unresolved = plan_merges(mandis)
    rows_before = db.count(sb, "prices")

    print(f"{'FROM (old)':42} {'rows':>6} {'latest':>10}  ->  {'TO (kept)':42} {'rows':>6} {'latest':>10}")
    for p in pairs:
        fn, fl = stats(sb, p["from_id"])
        tn, tl = stats(sb, p["to_id"])
        p.update(from_rows=fn, from_latest=fl, to_rows=tn, to_latest=tl)
        print(f"{p['from']:42} {fn:>6} {fl or '-':>10}  ->  {p['to']:42} {tn:>6} {tl or '-':>10}")
    print(f"\n{len(pairs)} merges, {sum(p['from_rows'] for p in pairs)} price rows to move "
          f"(prices now {rows_before}, mandis now {len(mandis)} -> {len(mandis) - len(pairs)})")
    print("Not merged (no known split between these districts):")
    for st, name, dists in unresolved:
        print(f"  {name} ({st}): {dists}")
    print("Possible spelling variants in one district (not merged):")
    covered = {(d, n) for (_, n, d) in OVERRIDES}
    for dist, x, y in similar_names(mandis):
        if (dist, x) in covered or (dist, y) in covered:
            continue
        print(f"  {dist}: {x!r} / {y!r}")

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    (OUTPUT_DIR / "merge_plan.json").write_text(json.dumps(pairs, indent=1), "utf-8")
    if not a.apply:
        print("\nDRY RUN - nothing changed. Re-run with --apply to merge.")
        return 0
    backup(sb, db, pairs)
    res = sb.rpc("merge_mandis", {"plan": [{k: p[k] for k in ("from_id", "to_id", "reason")}
                                           for p in pairs]}).execute().data
    log.info("merge result: %s | prices %d -> %d | mandis %d -> %d", res, rows_before,
             db.count(sb, "prices"), len(mandis), db.count(sb, "mandis"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
