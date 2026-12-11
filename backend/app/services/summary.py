"""Roll minute frames into one daily_foot_summary row (same feature code as ML training)."""

from __future__ import annotations

from datetime import date, datetime, timedelta

import pandas as pd
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..models import DailyFootSummary, InsoleReading
from ..ml.features import daily_features, summary_fields
from ..sensors import PRESSURE_COLS, TEMP_COLS, VALID_RANGES

FRAME_COLS = ["ts", "shoe", *PRESSURE_COLS, *TEMP_COLS, "humidity", "steps", "interval_s", "battery_pct", "source"]


def day_frames(db: Session, patient_id: int, day: date) -> pd.DataFrame:
    start = datetime.combine(day, datetime.min.time())
    rows = db.scalars(select(InsoleReading).where(
        InsoleReading.patient_id == patient_id, InsoleReading.ts >= start, InsoleReading.ts < start + timedelta(days=1)
    ).order_by(InsoleReading.ts)).all()
    return pd.DataFrame([{c: getattr(r, c) for c in FRAME_COLS} for r in rows], columns=FRAME_COLS)


def frame_quality(frames: pd.DataFrame) -> dict:
    """How trustworthy today's sensor data is. Out-of-range values count as faults."""
    if frames.empty:
        return {"frames": 0, "fault_pct": None, "missing_shoe": ["L", "R"], "live_fraction": 0.0}
    faults = 0
    cells = 0
    for c in PRESSURE_COLS + TEMP_COLS + ["humidity"]:
        key = "pressure_kpa" if c.startswith("p_") else "temp_c" if c.startswith("t_") else "humidity_pct"
        lo, hi = VALID_RANGES[key]
        v = pd.to_numeric(frames[c], errors="coerce")
        faults += int((v.isna() | (v < lo) | (v > hi)).sum())
        cells += len(v)
    return {
        "frames": int(len(frames)),
        "fault_pct": round(100 * faults / max(cells, 1), 2),
        "missing_shoe": [f for f in ("L", "R") if f not in set(frames["shoe"])],
        "live_fraction": round(float((frames["source"] == "live").mean()), 3),
        "last_frame": str(frames["ts"].max()),
    }


def recompute_daily(db: Session, patient_id: int, day: date, scenario_label: int | None = None) -> DailyFootSummary | None:
    frames = day_frames(db, patient_id, day)
    if frames.empty:
        return None
    for c in PRESSURE_COLS + TEMP_COLS + ["humidity"]:  # faults must not leak into features
        key = "pressure_kpa" if c.startswith("p_") else "temp_c" if c.startswith("t_") else "humidity_pct"
        lo, hi = VALID_RANGES[key]
        v = pd.to_numeric(frames[c], errors="coerce")
        frames[c] = v.where((v >= lo) & (v <= hi))
    feat = daily_features(frames)
    head = summary_fields(feat)
    row = db.scalar(select(DailyFootSummary).where(DailyFootSummary.patient_id == patient_id, DailyFootSummary.day == day))
    if row is None:
        row = DailyFootSummary(patient_id=patient_id, day=day, features=feat)
        db.add(row)
    row.features = feat
    for k, v in head.items():
        setattr(row, k, v)
    row.steps = int(feat.get("steps") or 0)
    row.wear_minutes = int(feat.get("wear_minutes") or 0)
    row.live_fraction = round(float((frames["source"] == "live").mean()), 3)
    if scenario_label is not None:
        row.scenario_label = scenario_label
    db.flush()
    return row
