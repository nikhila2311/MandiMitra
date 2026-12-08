"""Telugu mandi names (mandis.name_te, migration 014) for Telugu voice answers.

  python data_pipeline/src/mandi_names_te.py generate [--all] [--batch 60] [--dry-run]
      -> mandis without name_te (or --all), transliterated by Gemini (lite model) in
         batches, saved to data_pipeline/output/mandi_names_te.csv for a human to
         review/edit. Nothing is written to the database.
         --dry-run: no Gemini call; the CSV lists the mandis with an empty name_te.
  python data_pipeline/src/mandi_names_te.py apply [--dry-run]
      -> writes the reviewed CSV's name_te to mandis (rows with an empty or invalid
         name_te are skipped: the app falls back to the English name).
         --dry-run: prints what would change, writes nothing.

GEMINI_API_KEY (and optional GEMINI_MODEL) come from the repo-root .env (gitignored,
never logged). Only mandi/district names go to Gemini. Polite: small batches with a
pause, retry with backoff on 429/5xx."""
import argparse
import csv
import json
import re
import sys
import time
from pathlib import Path

import requests

from config import OUTPUT_DIR, env

CSV_PATH = OUTPUT_DIR / "mandi_names_te.csv"
FIELDS = ["id", "name", "district", "state", "name_te", "status"]
DEFAULT_MODEL = "gemini-3.5-flash-lite"
GEMINI_URL = "https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
PAUSE_S = 2.0
MAX_LEN = 80

_TELUGU = re.compile(r"[ఀ-౿]")
_ALLOWED = re.compile(r"^[ఀ-౿0-9 ()./,'‌‍-]+$")

PROMPT = """Transliterate these Indian agricultural market (mandi) names from Andhra Pradesh and
Telangana into Telugu script, the way a local farmer writes them (e.g. "Guntur" -> "గుంటూరు",
"Pendurthi" -> "పెందుర్తి", "Kurnool" -> "కర్నూలు", "Warangal" -> "వరంగల్").
Use the district only to recognise the place; output only the mandi name.
Words in brackets: translate common words ("Chilli Yard" -> "మిర్చి యార్డ్", "F&V" -> "పండ్లు, కూరగాయలు",
"Rythu Bazar" -> "రైతు బజార్"), transliterate place names. No English letters in the output.
Return a JSON array with one object per input: {"id": <same id>, "name_te": "<Telugu>"}.
Input:
"""

SCHEMA = {
    "type": "array",
    "items": {
        "type": "object",
        "properties": {"id": {"type": "integer"}, "name_te": {"type": "string"}},
        "required": ["id", "name_te"],
    },
}


def valid_te(name: str | None) -> bool:
    """Telugu script (plus digits, spaces, brackets, a few marks), <= 80 chars. Same rule as 014."""
    if not name:
        return False
    s = name.strip()
    return 0 < len(s) <= MAX_LEN and bool(_TELUGU.search(s)) and bool(_ALLOWED.match(s))


def request_body(batch: list[dict]) -> dict:
    items = [{"id": m["id"], "name": m["name"], "district": m.get("district", "")} for m in batch]
    return {
        "contents": [{"role": "user", "parts": [{"text": PROMPT + json.dumps(items, ensure_ascii=False)}]}],
        "generationConfig": {
            "temperature": 0,
            "responseMimeType": "application/json",
            "responseJsonSchema": SCHEMA,
        },
    }


def parse_response(j: dict, batch: list[dict]) -> dict[int, str]:
    """id -> Telugu name, only for ids in the batch with a valid name."""
    parts = (((j.get("candidates") or [{}])[0].get("content") or {}).get("parts")) or []
    text = "".join(p.get("text", "") for p in parts if not p.get("thought")).strip()
    text = re.sub(r"^```(?:json)?\s*|```$", "", text).strip()
    try:
        items = json.loads(text)
    except json.JSONDecodeError:
        return {}
    ids = {m["id"] for m in batch}
    out = {}
    for it in items if isinstance(items, list) else []:
        if not isinstance(it, dict):
            continue
        i, n = it.get("id"), it.get("name_te")
        if i in ids and isinstance(n, str) and valid_te(n):
            out[i] = re.sub(r"\s+", " ", n.strip())
    return out


def gemini_caller(key: str, model: str, session=None, sleep=time.sleep):
    """Returns batch -> {id: name_te}. Key in a header, never printed."""
    s = session or requests.Session()
    url = GEMINI_URL.format(model=model)

    def call(batch: list[dict]) -> dict[int, str]:
        for attempt in range(3):
            r = s.post(url, json=request_body(batch), headers={"x-goog-api-key": key}, timeout=60)
            if r.status_code == 200:
                return parse_response(r.json(), batch)
            if r.status_code == 429 or r.status_code >= 500:
                sleep(5 * (attempt + 1))
                continue
            raise RuntimeError(f"Gemini HTTP {r.status_code}")
        raise RuntimeError("Gemini busy after 3 tries")

    return call


def generate(mandis: list[dict], call, out: Path = CSV_PATH, batch_size: int = 60, dry_run: bool = False,
             sleep=time.sleep) -> list[dict]:
    """Transliterates [mandis] (id, name, district, state) and writes the review CSV."""
    rows = []
    for k in range(0, len(mandis), batch_size):
        batch = mandis[k:k + batch_size]
        got = {} if dry_run else call(batch)
        for m in batch:
            te = got.get(m["id"], "")
            rows.append({
                "id": m["id"], "name": m["name"], "district": m.get("district", ""), "state": m.get("state", ""),
                "name_te": te, "status": "dry_run" if dry_run else ("ok" if te else "missing"),
            })
        if not dry_run and k + batch_size < len(mandis):
            sleep(PAUSE_S)
    out.parent.mkdir(parents=True, exist_ok=True)
    with out.open("w", newline="", encoding="utf-8-sig") as f:  # BOM: Excel shows Telugu correctly
        w = csv.DictWriter(f, fieldnames=FIELDS)
        w.writeheader()
        w.writerows(rows)
    return rows


def read_reviewed(path: Path = CSV_PATH) -> tuple[list[tuple[int, str]], list[str]]:
    """(id, name_te) pairs to write, and problems (invalid rows are skipped, empty rows ignored)."""
    updates, problems = [], []
    with path.open(newline="", encoding="utf-8-sig") as f:
        for n, row in enumerate(csv.DictReader(f), start=2):
            te = (row.get("name_te") or "").strip()
            if not te:
                continue
            try:
                i = int(row["id"])
            except (KeyError, ValueError):
                problems.append(f"line {n}: bad id")
                continue
            if not valid_te(te):
                problems.append(f"line {n}: id {i} name_te is not plain Telugu: {te!r}")
                continue
            updates.append((i, te))
    return updates, problems


def apply(updates: list[tuple[int, str]], sb, dry_run: bool = False) -> int:
    for i, te in updates:
        if dry_run:
            print(f"would set mandi {i} name_te = {te}")
        else:
            sb.table("mandis").update({"name_te": te}).eq("id", i).execute()
    return len(updates)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    g = sub.add_parser("generate")
    g.add_argument("--all", action="store_true", help="also mandis that already have name_te")
    g.add_argument("--batch", type=int, default=60)
    g.add_argument("--dry-run", action="store_true")
    a = sub.add_parser("apply")
    a.add_argument("--dry-run", action="store_true")
    args = ap.parse_args(argv)

    from db import client, select_all
    sb = client()
    if args.cmd == "generate":
        mandis = [m for m in select_all(sb, "mandis", "id, name, district, state, name_te")
                  if args.all or not m.get("name_te")]
        call = None if args.dry_run else gemini_caller(env("GEMINI_API_KEY"), env("GEMINI_MODEL", required=False) or DEFAULT_MODEL)
        rows = generate(mandis, call, batch_size=args.batch, dry_run=args.dry_run)
        ok = sum(1 for r in rows if r["name_te"])
        print(f"{len(rows)} mandis -> {CSV_PATH} ({ok} with a Telugu name). Review it, then run: apply")
    else:
        updates, problems = read_reviewed()
        for p in problems:
            print("skipped:", p, file=sys.stderr)
        n = apply(updates, sb, dry_run=args.dry_run)
        print(f"{'would write' if args.dry_run else 'wrote'} name_te for {n} mandis ({len(problems)} skipped)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
