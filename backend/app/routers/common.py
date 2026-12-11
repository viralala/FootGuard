"""Shared read models used by both the patient app and the doctor dashboard."""

from __future__ import annotations

from datetime import date, datetime, timedelta

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..ml.baseline import baseline_stats
from ..ml.features import FEATURE_COLS, FEATURE_GROUPS, FRIENDLY
from ..ml.predict import patient_history
from ..models import (Alert, Appointment, Assessment, CarePlan, Checkin, DailyFootSummary, Device, GlucoseReading,
                      InsoleReading, Message, Patient, TaskLog)
from ..sensors import PRESSURE_SITES, SITE_POSITIONS, TEMP_SITES
from ..services.assessment import assess_day
from ..services.content import foot_name, site_name

STATUS_RANK = {"urgent": 0, "review": 1, "watch": 2, "insufficient_data": 3, "no_change": 4}
CHECKLIST = ["sugar_test", "medicines", "foot_check", "nail_skin_check", "foot_massage", "leg_raise", "meals"]


def data_mode() -> dict:
    s = get_settings()
    return {"demo_mode": s.demo_mode, "ribbon": "CONCEPT DEMO – SIMULATED DATA" if s.demo_mode else None}


def row(obj, exclude: tuple = ()) -> dict:
    out = {}
    for c in obj.__table__.columns:
        if c.name in exclude:
            continue
        v = getattr(obj, c.name)
        out[c.name] = v.isoformat() if isinstance(v, (date, datetime)) else v
    return out


def assessment_view(a: Assessment | None, lang: str) -> dict | None:
    if a is None:
        return None
    recs = [{**r, "text": r.get(f"text_{lang}", r["text"])} for r in a.recommendations]
    return {
        "day": a.day.isoformat(), "status": a.status, "is_anomaly": a.is_anomaly, "anomaly_score": a.anomaly_score,
        "anomaly_percentile": a.data_quality.get("anomaly_percentile"), "model_version": a.model_version,
        "explanation": a.contributions, "rule_hits": a.rule_hits, "recommendations": recs, "data_quality": a.data_quality,
        "screening_note": {"en": "This is a screening result. Your doctor decides.",
                           "hi": "यह एक स्क्रीनिंग नतीजा है। फ़ैसला आपके डॉक्टर करेंगे।"}[lang],
    }


def fresh_assessment(db: Session, patient: Patient, lang: str) -> Assessment:
    a = assess_day(db, patient, date.today(), lang=lang)
    db.commit()
    return a


def foot_map(db: Session, patient_id: int, day: date, lang: str) -> dict:
    """Heat-map payload: per foot, per site pressure (p95) and temperature, plus ΔT and tags."""
    s = db.scalar(select(DailyFootSummary).where(DailyFootSummary.patient_id == patient_id, DailyFootSummary.day == day))
    latest = db.scalars(select(InsoleReading).where(InsoleReading.patient_id == patient_id)
                        .order_by(InsoleReading.ts.desc()).limit(2)).all()
    feet = {}
    for f in ("L", "R"):
        sites = []
        for site in PRESSURE_SITES:
            x, y = SITE_POSITIONS[site]
            sites.append({
                "site": site, "label": site_name(site, lang), "x": (1 - x) if f == "L" else x, "y": y,
                "pressure_kpa": s.features.get(f"pk_{f}_{site}") if s else None,
                "temp_c": None,
            })
        feet[f] = {"label": foot_name(f, lang), "sites": sites,
                   "forefoot_share": s.features.get(f"ff_share_{f}") if s else None,
                   "humidity_pct": s.features.get(f"rh_{f}") if s else None,
                   "mean_temp_c": s.features.get(f"tmean_{f}") if s else None}
    # per-site temperatures come from today's frames (the summary stores only ΔT)
    frames = db.scalars(select(InsoleReading).where(
        InsoleReading.patient_id == patient_id,
        InsoleReading.ts >= datetime.combine(day, datetime.min.time()),
        InsoleReading.ts < datetime.combine(day + timedelta(days=1), datetime.min.time()))).all()
    for f in ("L", "R"):
        fr = [r for r in frames if r.shoe == f]
        for site_obj in feet[f]["sites"]:
            if site_obj["site"] in TEMP_SITES and fr:
                vals = sorted(getattr(r, f"t_{site_obj['site']}") for r in fr if getattr(r, f"t_{site_obj['site']}") is not None)
                site_obj["temp_c"] = round(vals[len(vals) // 2], 2) if vals else None
    delta = [{"site": t, "label": site_name(t, lang), "delta_t_c": s.features.get(f"dt_{t}") if s else None} for t in TEMP_SITES]
    return {
        "day": day.isoformat(), "feet": feet, "delta_t": delta,
        "max_abs_delta_t": s.max_abs_delta_t if s else None, "delta_t_threshold_c": get_settings().delta_t_threshold_c,
        "hottest": {"foot": s.hottest_foot, "site": s.hottest_site} if s else None,
        "peak_pressure": {"foot": s.peak_pressure_foot, "site": s.peak_pressure_site, "kpa": s.peak_pressure_kpa} if s else None,
        "steps": s.steps if s else 0, "wear_minutes": s.wear_minutes if s else 0,
        "source": ("live" if s and s.live_fraction >= 0.99 else "mixed" if s and s.live_fraction > 0 else "simulated"),
        "live_fraction": s.live_fraction if s else 0,
        "last_frame": latest[0].ts.isoformat() if latest else None,
    }


def trends(db: Session, patient_id: int, days: int) -> list[dict]:
    since = date.today() - timedelta(days=days)
    sums = {r.day: r for r in db.scalars(select(DailyFootSummary).where(
        DailyFootSummary.patient_id == patient_id, DailyFootSummary.day >= since).order_by(DailyFootSummary.day)).all()}
    asmts = {a.day: a for a in db.scalars(select(Assessment).where(Assessment.patient_id == patient_id, Assessment.day >= since)).all()}
    gl = db.scalars(select(GlucoseReading).where(GlucoseReading.patient_id == patient_id, GlucoseReading.taken_on >= since,
                                                 GlucoseReading.test_type == "fasting")).all()
    gmap = {g.taken_on: g.value for g in gl}
    out = []
    for d in sorted(set(sums) | set(asmts)):
        s, a = sums.get(d), asmts.get(d)
        out.append({
            "day": d.isoformat(),
            **({f"dt_{t}": s.features.get(f"dt_{t}") for t in TEMP_SITES} if s else {}),
            "max_abs_delta_t": s.max_abs_delta_t if s else None,
            "peak_pressure_kpa": s.peak_pressure_kpa if s else None,
            "ff_share_L": s.features.get("ff_share_L") if s else None, "ff_share_R": s.features.get("ff_share_R") if s else None,
            "steps": s.steps if s else None, "wear_minutes": s.wear_minutes if s else None,
            "humidity_L": s.features.get("rh_L") if s else None, "humidity_R": s.features.get("rh_R") if s else None,
            "fasting_glucose": gmap.get(d),
            "status": a.status if a else None, "anomaly_score": a.anomaly_score if a else None,
            "is_anomaly": a.is_anomaly if a else None, "live_fraction": s.live_fraction if s else None,
        })
    return out


def baseline_view(db: Session, patient_id: int, day: date) -> list[dict]:
    hist = patient_history(db, patient_id, day)
    today = db.scalar(select(DailyFootSummary).where(DailyFootSummary.patient_id == patient_id, DailyFootSummary.day == day))
    stats = baseline_stats(hist) if len(hist) else {}
    out = []
    for c in FEATURE_COLS:
        st = stats.get(c, {})
        v = today.features.get(c) if today else None
        z = None
        if v is not None and st.get("median") is not None:
            z = round((v - st["median"]) / st["scale"], 2)
        out.append({"feature": c, "label": FRIENDLY.get(c, c), "group": FEATURE_GROUPS.get(c), "today": v,
                    "usual": round(st["median"], 3) if st.get("median") is not None else None,
                    "spread": round(st["scale"], 3) if st.get("scale") is not None else None, "z": z,
                    "baseline_days": st.get("n", 0)})
    return out


def checklist(db: Session, patient: Patient, day: date) -> dict:
    plan = db.scalar(select(CarePlan).where(CarePlan.patient_id == patient.id))
    tasks = [t for t in CHECKLIST if not ((t == "foot_massage" and not (plan and plan.massage_enabled))
                                          or (t == "leg_raise" and not (plan and plan.leg_raise_enabled)))]
    done = {t.task: t for t in db.scalars(select(TaskLog).where(TaskLog.patient_id == patient.id, TaskLog.day == day)).all()}
    if "sugar_test" not in done and db.scalar(select(GlucoseReading.id).where(GlucoseReading.patient_id == patient.id,
                                                                              GlucoseReading.taken_on == day).limit(1)):
        done["sugar_test"] = None
    if "foot_check" not in done and db.scalar(select(Checkin.id).where(Checkin.patient_id == patient.id, Checkin.day == day)):
        done["foot_check"] = None
    items = [{"task": t, "done": t in done,
              "minutes": (plan.massage_minutes if t == "foot_massage" else plan.leg_raise_minutes if t == "leg_raise" else None) if plan else None}
             for t in tasks]
    streak = 0
    d = day - timedelta(days=1)
    while db.scalar(select(Checkin.id).where(Checkin.patient_id == patient.id, Checkin.day == d)) and streak < 365:
        streak += 1
        d -= timedelta(days=1)
    if "foot_check" in done:
        streak += 1
    return {"items": items, "done": sum(i["done"] for i in items), "total": len(items),
            "progress": round(sum(i["done"] for i in items) / max(len(items), 1), 2), "streak_days": streak}


def patient_card(db: Session, p: Patient) -> dict:
    today = date.today()
    a = db.scalar(select(Assessment).where(Assessment.patient_id == p.id).order_by(Assessment.day.desc()).limit(1))
    g = db.scalar(select(GlucoseReading).where(GlucoseReading.patient_id == p.id, GlucoseReading.unit == "mg/dL")
                  .order_by(GlucoseReading.taken_on.desc(), GlucoseReading.id.desc()).limit(1))
    last_sync = db.scalar(select(func.max(InsoleReading.ts)).where(InsoleReading.patient_id == p.id))
    open_alerts = db.scalars(select(Alert).where(Alert.patient_id == p.id, Alert.status == "open")).all()
    unread = db.scalar(select(func.count(Message.id)).where(Message.patient_id == p.id, Message.sender_id == p.user_id,
                                                           Message.created_at >= datetime.now() - timedelta(days=2))) or 0
    s = db.scalar(select(DailyFootSummary).where(DailyFootSummary.patient_id == p.id, DailyFootSummary.day == today))
    devices = db.scalars(select(Device).where(Device.patient_id == p.id)).all()
    appt = db.scalar(select(Appointment).where(Appointment.patient_id == p.id, Appointment.status.in_(["requested", "booked"]))
                     .order_by(Appointment.starts_at).limit(1))
    return {
        "id": p.id, "name": p.user.name, "age": p.age, "sex": p.sex, "diabetes_type": p.diabetes_type,
        "risk_group": p.risk_group, "persona": p.persona, "language": p.user.language,
        "status": a.status if a else None, "status_rank": STATUS_RANK.get(a.status if a else "", 9),
        "is_anomaly": a.is_anomaly if a else None, "anomaly_percentile": a.data_quality.get("anomaly_percentile") if a else None,
        "last_glucose": {"value": g.value, "type": g.test_type, "on": g.taken_on.isoformat()} if g else None,
        "last_sync": last_sync.isoformat() if last_sync else None,
        "max_abs_delta_t": s.max_abs_delta_t if s else None, "wear_minutes_today": s.wear_minutes if s else 0,
        "open_alerts": len(open_alerts), "top_alert": max(open_alerts, key=lambda x: ["low", "medium", "high", "urgent"].index(x.severity)).message if open_alerts else None,
        "recent_patient_messages": unread,
        "battery": {d.shoe: d.battery_pct for d in devices},
        "next_appointment": row(appt) if appt else None,
    }
