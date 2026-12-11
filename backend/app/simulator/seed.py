"""Build the demo world: users, patients, 60 days of simulated insole data, glucose, check-ins,
a trained anomaly model, and assessments/alerts for the recent days.
"""

from __future__ import annotations

import time
from datetime import date, datetime, timedelta

import numpy as np
import pandas as pd
from sqlalchemy import delete, insert, select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..db import Base, engine
from ..ml import registry
from ..ml.train import train_isolation_forest
from ..models import (CarePlan, Checkin, DailyFootSummary, Device, GlucoseReading, InsoleReading, Patient, TouchTest, User)
from ..security import hash_password
from ..services.assessment import assess_day
from ..services.summary import recompute_daily
from .generator import Persona, all_personas, frames_for_day, glucose_series

DEMO_PASSWORD = "demo1234"
DOCTORS = [
    {"name": "Dr. Priya Sharma", "phone": "8000000001", "language": "en"},
    {"name": "Dr. Anil Kapoor", "phone": "8000000002", "language": "en"},
]
STAFF = [{"name": "Nurse Kavya (clinic desk)", "phone": "8000000010", "role": "staff", "language": "hi"},
         {"name": "Admin", "phone": "8000000099", "role": "admin", "language": "en"}]
ASSESS_DAYS = 14


def reset_database() -> None:
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)
    for f in get_settings().models_dir.glob("*.joblib"):
        f.unlink()
    registry._cache.clear()


def daily_dataframe(db: Session) -> pd.DataFrame:
    rows = db.scalars(select(DailyFootSummary)).all()
    return pd.DataFrame([{"patient_id": r.patient_id, "day": r.day, "label": r.scenario_label, **r.features} for r in rows])


def write_today_frames(db: Session, patient: Patient, persona: Persona, rng: np.random.Generator,
                       extra_events=None, label_override: int | None = None) -> int:
    """(Re)generate today's simulated frames, ending now. Live frames are never touched."""
    today = date.today()
    start = datetime.combine(today, datetime.min.time())
    db.execute(delete(InsoleReading).where(InsoleReading.patient_id == patient.id, InsoleReading.ts >= start,
                                           InsoleReading.source == "simulated"))
    frames, label = frames_for_day(persona, today, 0, rng, interval_s=300, end_at=datetime.now().replace(microsecond=0),
                                   extra_events=extra_events)
    if frames:
        db.execute(insert(InsoleReading), [{"patient_id": patient.id, **f} for f in frames])
    recompute_daily(db, patient.id, today, scenario_label=label_override if label_override is not None else label)
    return len(frames)


def seed(days: int | None = None, verbose: bool = True) -> dict:
    t0 = time.time()
    days = days or get_settings().seed_days
    reset_database()
    rng = np.random.default_rng(2026)
    today = date.today()
    pw = hash_password(DEMO_PASSWORD)

    with Session(engine, expire_on_commit=False) as db:
        doctors = [User(role="doctor", password_hash=pw, **d) for d in DOCTORS]
        db.add_all(doctors + [User(password_hash=pw, **s) for s in STAFF])
        db.flush()

        patients: list[tuple[Patient, Persona]] = []
        for i, p in enumerate(all_personas()):
            u = User(role="patient", name=p.name, phone=p.phone, password_hash=pw, language=p.language)
            db.add(u)
            db.flush()
            doctor = doctors[0] if (not p.key.startswith("bg_") or i % 2 == 0) else doctors[1]
            pt = Patient(user_id=u.id, doctor_id=doctor.id, age=p.age, sex=p.sex, diabetes_type=p.diabetes_type,
                         years_since_diagnosis=p.years, past_ulcer=p.past_ulcer, past_amputation=p.past_amputation,
                         neuropathy_known=p.neuropathy_known, risk_group=p.risk_group, shoe_size="8", medicines=p.medicines,
                         city=p.city, persona=p.key, consent_at=datetime.now(), emergency_contact="9xxxxxxxxx",
                         caregiver_name="Family member" if p.age >= 60 else None, caregiver_consent=p.age >= 60)
            db.add(pt)
            db.flush()
            db.add(CarePlan(patient_id=pt.id, massage_enabled=not p.past_ulcer, leg_raise_enabled=not p.past_ulcer,
                            follow_up_instructions="Daily foot inspection. Wear prescribed footwear at all times when walking."))
            for shoe in ("L", "R"):
                db.add(Device(patient_id=pt.id, shoe=shoe, device_id=f"SIM-{pt.id:03d}-{shoe}", transport="simulated",
                              battery_pct=float(rng.uniform(45, 95)), last_sync=datetime.now()))
            patients.append((pt, p))

        # Insole history (10-minute frames) + today (5-minute frames ending now)
        for pt, p in patients:
            batch = []
            labels = {}
            for d in range(days, 0, -1):
                day = today - timedelta(days=d)
                frames, label = frames_for_day(p, day, d, rng)
                labels[day] = label
                batch += [{"patient_id": pt.id, **f} for f in frames]
            db.execute(insert(InsoleReading), batch)
            for day, label in labels.items():
                recompute_daily(db, pt.id, day, scenario_label=label)
            write_today_frames(db, pt, p, rng)

            for g in glucose_series(p, days, today, rng):
                db.add(GlucoseReading(patient_id=pt.id, region=p.city, source="simulated", **g))
            for d in range(ASSESS_DAYS, -1, -1):
                day = today - timedelta(days=d)
                symptoms = p.checkin_symptoms_today if d == 0 else {}
                if p.key == "meena_nonadherent" and d < 4:
                    continue
                db.add(Checkin(patient_id=pt.id, day=day, wore_insole=True, numbness_score=int(rng.integers(1, 5)), **symptoms))
            answers = {f"{side}_{toe}": True for side in ("L", "R") for toe in ("hallux", "toe3", "toe5")}
            for k in list(answers)[: p.touch_test_not_felt]:
                answers[k] = False
            db.add(TouchTest(patient_id=pt.id, day=today - timedelta(days=3), answers=answers, not_felt=p.touch_test_not_felt,
                             numbness_score=int(rng.integers(2, 6))))
        db.commit()

        # Train the anomaly model on everything except the last 14 days (they are "new" data to score)
        daily = daily_dataframe(db)
        train_df = daily[daily["day"] < today - timedelta(days=ASSESS_DAYS)]
        bundle, metrics, params = train_isolation_forest(train_df)
        model = registry.save_model(db, bundle=bundle, kind="isolation_forest", task="anomaly",
                                    dataset_name="seed: simulated insole history", is_synthetic=True,
                                    feature_cols=bundle["feature_cols"], metrics=metrics,
                                    data_quality={"patients": int(train_df["patient_id"].nunique()), "patient_days": int(len(train_df))},
                                    params=params)

        for pt, _ in patients:
            for d in range(ASSESS_DAYS, -1, -1):
                assess_day(db, pt, today - timedelta(days=d), raise_alerts=d <= 1, recompute=False)
        db.commit()

    out = {"patients": len(patients), "days": days, "model": model.version, "metrics": metrics,
           "seconds": round(time.time() - t0, 1)}
    if verbose:
        print(f"Seeded {out['patients']} patients x {days} days in {out['seconds']}s; model {model.version}")
    return out
