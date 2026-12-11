"""Score one patient-day against that patient's own baseline and explain the result."""

from __future__ import annotations

from datetime import date, timedelta

import numpy as np
import pandas as pd
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..models import DailyFootSummary, MLModel
from .baseline import MIN_DAYS, WINDOW_DAYS, baseline_stats, model_row, zscores
from .features import FEATURE_COLS, FEATURE_GROUPS, FRIENDLY
from .registry import active_model, load_bundle

EXPLAIN_Z = 2.0  # a feature is "notably different" from the patient's usual at |z| >= 2


def patient_history(db: Session, patient_id: int, day: date, window: int = WINDOW_DAYS) -> pd.DataFrame:
    rows = db.scalars(
        select(DailyFootSummary).where(DailyFootSummary.patient_id == patient_id,
                                       DailyFootSummary.day < day,
                                       DailyFootSummary.day >= day - timedelta(days=window))
        .order_by(DailyFootSummary.day)
    ).all()
    return pd.DataFrame([{"day": r.day, **r.features} for r in rows]) if rows else pd.DataFrame(columns=["day", *FEATURE_COLS])


def explain(features: dict, stats: dict, z: dict, top_k: int = 5) -> list[dict]:
    items = []
    for c in FEATURE_COLS:
        if abs(z[c]) < EXPLAIN_Z or stats[c]["median"] is None:
            continue
        items.append({
            "feature": c, "label": FRIENDLY.get(c, c), "group": FEATURE_GROUPS.get(c, "other"),
            "value": features.get(c), "usual": round(stats[c]["median"], 3), "z": round(z[c], 2),
            "direction": "higher" if z[c] > 0 else "lower",
        })
    items.sort(key=lambda d: abs(d["z"]), reverse=True)
    return items[:top_k]


def score_day(db: Session, patient_id: int, day: date, features: dict) -> dict:
    """Returns {available, reason?, anomaly_score, percentile, is_anomaly, model_version, contributions, baseline_days}."""
    active: MLModel | None = active_model(db, "anomaly")
    hist = patient_history(db, patient_id, day)
    out = {"available": False, "baseline_days": int(len(hist)), "contributions": [], "model_version": None,
           "anomaly_score": None, "percentile": None, "is_anomaly": False}
    if len(hist) < MIN_DAYS:
        out["reason"] = f"Personal baseline needs {MIN_DAYS} days of shoe data; {len(hist)} so far"
        return out
    stats = baseline_stats(hist)
    z = zscores(features, stats)
    out["contributions"] = explain(features, stats, z)
    if active is None:
        out["reason"] = "No trained anomaly model yet; showing baseline comparison only"
        return out

    bundle = load_bundle(active)
    x = np.array([model_row(z)])
    raw = float(-bundle["model"].score_samples(x)[0])
    pct = float(np.searchsorted(bundle["score_quantiles"], raw))  # rank among training days
    out.update({
        "available": True, "model_version": active.version, "anomaly_score": round(raw, 4),
        "percentile": round(min(pct, 100.0), 1), "is_anomaly": bool(raw > bundle["threshold"]),
    })
    return out


def dominant_group(contributions: list[dict]) -> str | None:
    if not contributions:
        return None
    weight: dict[str, float] = {}
    for c in contributions:
        weight[c["group"]] = weight.get(c["group"], 0) + abs(c["z"])
    return max(weight, key=weight.get)
