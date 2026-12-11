"""Daily pipeline: summary -> rules -> ML -> recommendations -> saved Assessment (+ alerts)."""

from __future__ import annotations

from datetime import date, timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..models import Assessment, DailyFootSummary, Patient
from ..ml.predict import score_day
from . import recommendations, rules
from .summary import day_frames, frame_quality, recompute_daily

MIN_WEAR_FOR_ML = 120  # minutes; less than this is a data gap, not a pattern change


def assess_day(db: Session, patient: Patient, day: date, lang: str | None = None, raise_alerts: bool = True,
               recompute: bool = True) -> Assessment:
    lang = lang or (patient.user.language if patient.user else "en")
    quality = frame_quality(day_frames(db, patient.id, day))
    summary = recompute_daily(db, patient.id, day) if recompute else db.scalar(
        select(DailyFootSummary).where(DailyFootSummary.patient_id == patient.id, DailyFootSummary.day == day))

    hits = rules.evaluate(db, patient, day, quality)

    ml = {"available": False, "contributions": [], "reason": "No shoe data today"}
    if summary is not None and summary.wear_minutes < MIN_WEAR_FOR_ML:
        ml["reason"] = f"Shoes worn {summary.wear_minutes} min today; at least {MIN_WEAR_FOR_ML} min needed to compare with baseline"
    elif summary is not None:
        ml = score_day(db, patient.id, day, summary.features)
        prev = db.scalar(select(Assessment).where(Assessment.patient_id == patient.id, Assessment.day == day - timedelta(days=1)))
        hits += recommendations.ml_hits(ml, persisted=bool(prev and prev.is_anomaly))

    result = recommendations.build(hits, lang)
    if raise_alerts:
        rules.raise_alerts(db, patient, day, hits)

    a = db.scalar(select(Assessment).where(Assessment.patient_id == patient.id, Assessment.day == day))
    if a is None:
        a = Assessment(patient_id=patient.id, day=day, status=result["status"])
        db.add(a)
    a.status = result["status"]
    a.anomaly_score = ml.get("anomaly_score")
    a.is_anomaly = bool(ml.get("is_anomaly"))
    a.model_version = ml.get("model_version")
    a.contributions = ml.get("contributions", [])
    a.rule_hits = hits
    a.recommendations = result["recommendations"]
    a.data_quality = {**quality, "ml_available": ml.get("available", False), "ml_reason": ml.get("reason"),
                      "baseline_days": ml.get("baseline_days"), "anomaly_percentile": ml.get("percentile")}
    db.flush()
    return a
