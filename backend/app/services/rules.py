"""Deterministic clinical rules from the PRD alert table. These are the safety floor:
they fire regardless of what the ML model says, and the ML can never silence them.
"""

from __future__ import annotations

from datetime import date, datetime, timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..models import Alert, Appointment, CarePlan, Checkin, DailyFootSummary, GlucoseReading, InsoleReading, Patient, TouchTest
from ..sensors import PRESSURE_SITES, TEMP_SITES

RED_FLAG_FIELDS = ("wound", "discharge", "fever")
SUSTAINED_LOAD_MINUTES = 45

# trigger -> (status level, severity for the alert or None = no alert, auto-book a visit?)
RULE_META = {
    "red_flag_symptom": ("urgent", "urgent", False),
    "glucose_low": ("urgent", "urgent", False),
    "glucose_very_high": ("urgent", "urgent", False),
    "hotspot_2day": ("review", "high", True),
    "touch_test_failed": ("review", "high", True),
    "high_pressure": ("review", "medium", False),
    "glucose_high_streak": ("review", "medium", False),
    "symptom_redness": ("review", "high", False),
    "hotspot_1day": ("watch", None, False),
    "sustained_load": ("watch", None, False),
    "high_humidity": ("watch", None, False),
    "symptom_burning": ("watch", None, False),
    "symptom_discomfort": ("watch", None, False),
    "low_wear": ("insufficient_data", "medium", False),
    "no_sync": ("insufficient_data", "medium", False),
    "not_recording": ("insufficient_data", "medium", False),
    "sensor_fault": ("insufficient_data", "low", False),
}


def _hit(trigger: str, message: str, **extra) -> dict:
    level, severity, book = RULE_META[trigger]
    return {"trigger": trigger, "level": level, "severity": severity, "auto_book": book, "message": message, **extra}


def _plan(db: Session, patient: Patient) -> CarePlan:
    plan = db.scalar(select(CarePlan).where(CarePlan.patient_id == patient.id))
    return plan or CarePlan(patient_id=patient.id)


def evaluate(db: Session, patient: Patient, day: date, quality: dict | None = None) -> list[dict]:
    s = get_settings()
    plan = _plan(db, patient)
    hits: list[dict] = []

    summaries = {r.day: r for r in db.scalars(select(DailyFootSummary).where(
        DailyFootSummary.patient_id == patient.id, DailyFootSummary.day > day - timedelta(days=s.low_wear_days + 1),
        DailyFootSummary.day <= day)).all()}
    today = summaries.get(day)
    yday = summaries.get(day - timedelta(days=1))

    # --- Temperature asymmetry (PRD: |ΔT| > 2.2 °C at the same site on 2 days in a row) ---
    thr = plan.delta_t_threshold_c or s.delta_t_threshold_c
    if today is not None:
        for site in TEMP_SITES:
            dt_today = today.features.get(f"dt_{site}")
            if dt_today is None or abs(dt_today) <= thr:
                continue
            foot = "L" if dt_today > 0 else "R"
            dt_y = yday.features.get(f"dt_{site}") if yday else None
            if dt_y is not None and abs(dt_y) > thr and (dt_y > 0) == (dt_today > 0):
                hits.append(_hit("hotspot_2day", f"{foot} {site} warmer than the other foot by {abs(dt_today):.1f} °C "
                                 f"today and {abs(dt_y):.1f} °C yesterday (limit {thr} °C)",
                                 foot=foot, site=site, value=round(abs(dt_today), 2)))
            else:
                hits.append(_hit("hotspot_1day", f"{foot} {site} warmer by {abs(dt_today):.1f} °C today (first day)",
                                 foot=foot, site=site, value=round(abs(dt_today), 2)))

        # --- Peak pressure above the patient's limit (95th percentile of the day ≈ "most steps") ---
        for foot in ("L", "R"):
            for site in PRESSURE_SITES:
                v = today.features.get(f"pk_{foot}_{site}")
                if v is not None and v > plan.pressure_limit_kpa:
                    hits.append(_hit("high_pressure", f"{foot} {site} peak pressure {v:.0f} kPa above limit {plan.pressure_limit_kpa:.0f} kPa",
                                     foot=foot, site=site, value=round(v, 1)))
        if (today.features.get("sustained_minutes") or 0) > SUSTAINED_LOAD_MINUTES:
            site = today.peak_pressure_site
            hits.append(_hit("sustained_load", f"{today.features['sustained_minutes']:.0f} min of standing load without a break",
                             foot=today.peak_pressure_foot, site=site, value=today.features["sustained_minutes"]))
        rh = [today.features.get(f"rh_{f}") for f in ("L", "R")]
        rh = [v for v in rh if v is not None]
        if rh and max(rh) > s.humidity_high_pct:
            hits.append(_hit("high_humidity", f"In-shoe humidity {max(rh):.0f}% (limit {s.humidity_high_pct:.0f}%)", value=max(rh)))

    # --- Wear time under target on N days in a row ---
    target_min = (plan.wear_target_hours or s.wear_target_hours) * 60
    recent = [summaries.get(day - timedelta(days=i)) for i in range(s.low_wear_days)]
    if all((r is None or r.wear_minutes < target_min) for r in recent):
        hits.append(_hit("low_wear", f"Shoes worn under {target_min / 60:.0f} h on each of the last {s.low_wear_days} days",
                         wear_target=plan.wear_target_hours))

    # --- No sync ---
    last = db.scalar(select(InsoleReading.ts).where(InsoleReading.patient_id == patient.id).order_by(InsoleReading.ts.desc()).limit(1))
    day_end = datetime.combine(day, datetime.max.time())
    if last is None or (min(day_end, datetime.now()) - last) > timedelta(hours=s.no_sync_hours):
        hits.append(_hit("no_sync", f"No shoe data for over {s.no_sync_hours} h"))

    if quality and quality.get("fault_pct") is not None and quality["fault_pct"] > 20:
        hits.append(_hit("sensor_fault", f"{quality['fault_pct']:.0f}% of today's sensor values were missing or out of range",
                         value=quality["fault_pct"]))

    # --- Blood sugar ---
    gl = db.scalars(select(GlucoseReading).where(GlucoseReading.patient_id == patient.id, GlucoseReading.unit == "mg/dL",
                                                 GlucoseReading.taken_on <= day)
                    .order_by(GlucoseReading.taken_on.desc(), GlucoseReading.id.desc()).limit(3)).all()
    if gl and gl[0].taken_on >= day - timedelta(days=1):
        v = gl[0].value
        if v < plan.glucose_low:
            hits.append(_hit("glucose_low", f"Blood sugar {v:.0f} mg/dL is below {plan.glucose_low:.0f}", value=v))
        elif v > plan.glucose_very_high:
            hits.append(_hit("glucose_very_high", f"Blood sugar {v:.0f} mg/dL is above {plan.glucose_very_high:.0f}", value=v))
    if len(gl) == 3 and all(g.value > plan.glucose_high for g in gl):
        hits.append(_hit("glucose_high_streak", f"3 readings in a row above {plan.glucose_high:.0f} mg/dL", value=gl[0].value))
    if not gl or gl[0].taken_on < day - timedelta(days=2):
        hits.append(_hit("not_recording", "No blood sugar recorded for 3 days"))

    # --- Symptoms from today's check-in (red flags override every sensor result) ---
    ck = db.scalar(select(Checkin).where(Checkin.patient_id == patient.id, Checkin.day == day))
    if ck:
        flags = [f for f in RED_FLAG_FIELDS if getattr(ck, f)]
        if flags or (ck.redness and ck.fever):
            hits.append(_hit("red_flag_symptom", "Patient reported: " + ", ".join(flags or ["redness with fever"]), symptoms=flags))
        elif ck.redness:
            hits.append(_hit("symptom_redness", "Patient reported redness or swelling"))
        if ck.burning:
            hits.append(_hit("symptom_burning", "Patient reported burning or tingling"))
        if ck.discomfort:
            hits.append(_hit("symptom_discomfort", "Patient reported unusual discomfort"))

    # --- Touch test (2+ of 6 not felt), if done in the last 30 days ---
    tt = db.scalar(select(TouchTest).where(TouchTest.patient_id == patient.id, TouchTest.day <= day,
                                           TouchTest.day > day - timedelta(days=30)).order_by(TouchTest.day.desc()).limit(1))
    if tt and tt.not_felt >= 2:
        hits.append(_hit("touch_test_failed", f"Touch test on {tt.day}: {tt.not_felt} of 6 touches not felt", value=tt.not_felt))

    return hits


def raise_alerts(db: Session, patient: Patient, day: date, hits: list[dict]) -> list[Alert]:
    """Create alerts (one open alert per rule per patient) and auto-book visits for referral rules."""
    created = []
    for h in hits:
        if h["severity"] is None:
            continue
        existing = db.scalar(select(Alert).where(Alert.patient_id == patient.id, Alert.rule == h["trigger"],
                                                 Alert.status != "closed"))
        if existing:
            existing.message, existing.value, existing.day = h["message"], h.get("value"), day
            continue
        a = Alert(patient_id=patient.id, rule=h["trigger"], severity=h["severity"], day=day, value=h.get("value"),
                  message=h["message"], details={k: v for k, v in h.items() if k not in ("message",)},
                  assigned_to=patient.doctor_id)
        db.add(a)
        created.append(a)
        if h["auto_book"]:
            auto_book(db, patient, reason=f"Auto-referral: {h['message']}")
    db.flush()
    return created


def auto_book(db: Session, patient: Patient, reason: str) -> Appointment:
    pending = db.scalar(select(Appointment).where(Appointment.patient_id == patient.id, Appointment.created_by == "auto_referral",
                                                  Appointment.status.in_(["requested", "booked"])))
    if pending:
        return pending
    tomorrow_10 = datetime.combine(datetime.now().date() + timedelta(days=1), datetime.min.time()) + timedelta(hours=10)
    appt = Appointment(patient_id=patient.id, doctor_id=patient.doctor_id, starts_at=tomorrow_10, kind="in_person",
                       status="requested", created_by="auto_referral", reason=reason)
    db.add(appt)
    return appt
