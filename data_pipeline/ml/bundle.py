"""Save/load the trained model bundle (data_pipeline/models/current, gitignored).
Written to a temp folder then swapped in, so predict.py never reads half a bundle."""
import json
import shutil
from pathlib import Path

import lightgbm as lgb

from dataset import HORIZONS
from model import QUANTILES

MODELS_DIR = Path(__file__).resolve().parents[1] / "models"
CURRENT = MODELS_DIR / "current"


def _qname(q: float) -> str:
    return f"q{int(round(q * 100)):02d}"


def save(models_by_h: dict, meta: dict, target: Path = CURRENT) -> Path:
    tmp = target.with_name(target.name + ".tmp")
    shutil.rmtree(tmp, ignore_errors=True)
    tmp.mkdir(parents=True)
    offsets = {}
    for h, models in models_by_h.items():
        for q in QUANTILES:
            models[q].save_model(str(tmp / f"h{h}_{_qname(q)}.txt"))
        offsets[str(h)] = models.get("offsets", {})
    (tmp / "meta.json").write_text(json.dumps({**meta, "offsets": offsets}, indent=1),
                                   encoding="utf-8")
    old = target.with_name(target.name + ".old")
    shutil.rmtree(old, ignore_errors=True)
    if target.exists():
        target.rename(old)
    tmp.rename(target)
    shutil.rmtree(old, ignore_errors=True)
    return target


def load(source: Path = CURRENT) -> tuple[dict, dict]:
    """-> (models_by_h, meta). models_by_h[h] = {0.1: Booster, ..., 'offsets': {...}}"""
    meta_file = source / "meta.json"
    if not meta_file.exists():
        raise FileNotFoundError(f"no trained model at {source} - run data_pipeline/ml/train.py")
    meta = json.loads(meta_file.read_text(encoding="utf-8"))
    models = {}
    for h in HORIZONS:
        m = {q: lgb.Booster(model_file=str(source / f"h{h}_{_qname(q)}.txt")) for q in QUANTILES}
        m["offsets"] = meta["offsets"].get(str(h), {})
        models[h] = m
    return models, meta
