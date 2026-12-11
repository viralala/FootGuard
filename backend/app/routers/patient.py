"""Patient app API. Every route works on the logged-in patient's own data only."""

from datetime import date, datetime, timedelta

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Alert, Appointment, CarePlan, Checkin, Device, GlucoseReading, Message, Patient, TaskLog, TouchTest
from ..schemas import AppointmentIn, ChatIn, CheckinIn, GlucoseIn, ProfileUpdate, TaskDoneIn, TouchTestIn
from ..security import current_patient
from ..services.chat import handle_patient_message
from .common import (CHECKLIST, assessment_view, checklist, data_mode, foot_map, fresh_assessment, row, trends)

router = APIRouter(prefix="/api/me", tags=["patient"])


def _lang(p: Patient, lang: str | None) -> str:
    return lang or p.user.language or "en"


@router.get("/profile")
def profile(p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    plan = db.scalar(select(CarePlan).where(CarePlan.patient_id == p.id))
    return {"user": row(p.user, exclude=("password_hash",)), "patient": row(p),
            "doctor": {"id": p.doctor.id, "name": p.doctor.name, "phone": p.doctor.phone} if p.doctor else None,
            "care_plan": row(plan) if plan else None, **data_mode()}


@router.patch("/profile")
def update_profile(body: ProfileUpdate, p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    data = body.model_dump(exclude_none=True)
    if "language" in data:
        p.user.language = data.pop("language")
    for k, v in data.items():
        setattr(p, k, v)
    db.commit()
    return {"ok": True}


@router.get("/first-question")
def first_question(p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    """PRD §2: ask for the latest blood report right after login if nothing is recorded for today."""
    has_today = db.scalar(select(GlucoseReading.id).where(GlucoseReading.patient_id == p.id,
                                                          GlucoseReading.taken_on == date.today()).limit(1))
    return {"needs_glucose": has_today is None}


def _classify(value: float, unit: str, plan: CarePlan) -> dict:
    if unit == "%":
        band = "low" if value < 5.7 else "in_range" if value <= 7.0 else "high"
        return {"band": band, "urgent": False}
    if value < plan.glucose_low:
        return {"band": "low", "urgent": True}
    if value > plan.glucose_very_high:
        return {"band": "high", "urgent": True}
    return {"band": "high" if value > plan.glucose_high else "in_range", "urgent": False}


@router.post("/glucose")
def add_glucose(body: GlucoseIn, p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    unit = "%" if body.test_type == "hba1c" else "mg/dL"
    g = GlucoseReading(patient_id=p.id, unit=unit, source="manual", **body.model_dump())
    db.add(g)
    db.flush()
    plan = db.scalar(select(CarePlan).where(CarePlan.patient_id == p.id)) or CarePlan()
    cls = _classify(body.value, unit, plan)
    a = fresh_assessment(db, p, p.user.language)
    lang = p.user.language
    out = {"reading": row(g), **cls, "status": a.status}
    if cls["urgent"]:
        out["urgent_card"] = {"title": {"en": "Get help now", "hi": "अभी मदद लें"}[lang],
                              "text": next((r["text"] for r in a.recommendations if r["id"] == "glucose_urgent"), ""),
                              "clinic_phone": p.doctor.phone if p.doctor else None, "emergency": "112"}
    return out


@router.get("/glucose")
def list_glucose(days: int = 90, p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    rows = db.scalars(select(GlucoseReading).where(GlucoseReading.patient_id == p.id,
                                                   GlucoseReading.taken_on >= date.today() - timedelta(days=days))
                      .order_by(GlucoseReading.taken_on.desc())).all()
    return [row(r) for r in rows]


@router.get("/dashboard")
def dashboard(lang: str | None = Query(None, pattern="^(en|hi)$"), p: Patient = Depends(current_patient),
              db: Session = Depends(get_db)):
    lang = _lang(p, lang)
    a = fresh_assessment(db, p, lang)
    today = date.today()
    devices = db.scalars(select(Device).where(Device.patient_id == p.id)).all()
    g = db.scalar(select(GlucoseReading).where(GlucoseReading.patient_id == p.id).order_by(
        GlucoseReading.taken_on.desc(), GlucoseReading.id.desc()).limit(1))
    fm = foot_map(db, p.id, today, lang)
    return {
        **data_mode(), "language": lang, "name": p.user.name,
        "assessment": assessment_view(a, lang),
        "checklist": checklist(db, p, today),
        "latest": {
            "glucose": row(g) if g else None,
            "max_abs_delta_t": fm["max_abs_delta_t"], "hottest": fm["hottest"], "peak_pressure": fm["peak_pressure"],
            "steps": fm["steps"], "wear_minutes": fm["wear_minutes"], "source": fm["source"],
        },
        "shoes": [{"shoe": d.shoe, "device_id": d.device_id, "transport": d.transport, "battery_pct": d.battery_pct,
                   "last_sync": d.last_sync.isoformat() if d.last_sync else None,
                   "connected": bool(d.last_sync and datetime.now() - d.last_sync < timedelta(minutes=30))} for d in devices],
        "open_alerts": len(db.scalars(select(Alert).where(Alert.patient_id == p.id, Alert.status == "open")).all()),
        "clinic_phone": p.doctor.phone if p.doctor else None, "emergency": "112",
    }


@router.get("/foot")
def foot(day: date | None = None, lang: str | None = Query(None, pattern="^(en|hi)$"),
         p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    return {**data_mode(), **foot_map(db, p.id, day or date.today(), _lang(p, lang))}


@router.get("/trends")
def my_trends(days: int = Query(30, ge=7, le=90), p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    return {**data_mode(), "days": trends(db, p.id, days)}


@router.get("/recommendations")
def my_recommendations(lang: str | None = Query(None, pattern="^(en|hi)$"), p: Patient = Depends(current_patient),
                       db: Session = Depends(get_db)):
    lang = _lang(p, lang)
    return {**data_mode(), **assessment_view(fresh_assessment(db, p, lang), lang)}


@router.post("/checkin")
def checkin(body: CheckinIn, p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    today = date.today()
    ck = db.scalar(select(Checkin).where(Checkin.patient_id == p.id, Checkin.day == today))
    if ck is None:
        ck = Checkin(patient_id=p.id, day=today)
        db.add(ck)
    for k, v in body.model_dump().items():
        setattr(ck, k, v)
    db.flush()
    lang = p.user.language
    a = fresh_assessment(db, p, lang)
    return {"checkin": row(ck), "assessment": assessment_view(a, lang),
            "get_help_now": a.status == "urgent", "clinic_phone": p.doctor.phone if p.doctor else None, "emergency": "112"}


@router.get("/checkin/today")
def checkin_today(p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    ck = db.scalar(select(Checkin).where(Checkin.patient_id == p.id, Checkin.day == date.today()))
    return row(ck) if ck else None


@router.post("/touch-test")
def touch_test(body: TouchTestIn, p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    expected = {f"{s}_{t}" for s in ("L", "R") for t in ("hallux", "toe3", "toe5")}
    if set(body.answers) != expected:
        raise HTTPException(422, f"answers must have exactly these keys: {sorted(expected)}")
    not_felt = sum(1 for v in body.answers.values() if not v)
    tt = TouchTest(patient_id=p.id, day=date.today(), answers=body.answers, not_felt=not_felt, numbness_score=body.numbness_score)
    db.add(tt)
    db.flush()
    a = fresh_assessment(db, p, p.user.language)
    appt = db.scalar(select(Appointment).where(Appointment.patient_id == p.id, Appointment.created_by == "auto_referral",
                                               Appointment.status.in_(["requested", "booked"])))
    return {"not_felt": not_felt, "loss_of_protective_sensation_suspected": not_felt >= 2,
            "next_step": "Clinic will confirm with a 10 g monofilament" if not_felt >= 2 else "Repeat as your doctor schedules",
            "auto_appointment": row(appt) if (not_felt >= 2 and appt) else None, "status": a.status}


@router.post("/tasks/{task}/done")
def task_done(task: str, body: TaskDoneIn, p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    if task not in CHECKLIST:
        raise HTTPException(404, f"Unknown task. One of: {CHECKLIST}")
    plan = db.scalar(select(CarePlan).where(CarePlan.patient_id == p.id))
    if task == "foot_massage" and not (plan and plan.massage_enabled):
        raise HTTPException(403, "Foot massage is switched off by your doctor")
    if task == "leg_raise" and not (plan and plan.leg_raise_enabled):
        raise HTTPException(403, "Leg-raise timer is switched off by your doctor")
    t = db.scalar(select(TaskLog).where(TaskLog.patient_id == p.id, TaskLog.day == date.today(), TaskLog.task == task))
    if t is None:
        db.add(TaskLog(patient_id=p.id, day=date.today(), task=task, minutes=body.minutes))
    db.commit()
    return checklist(db, p, date.today())


@router.get("/alerts")
def my_alerts(p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    return [row(a) for a in db.scalars(select(Alert).where(Alert.patient_id == p.id).order_by(Alert.created_at.desc()).limit(50)).all()]


@router.get("/appointments")
def my_appointments(p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    return [row(a) for a in db.scalars(select(Appointment).where(Appointment.patient_id == p.id).order_by(Appointment.starts_at)).all()]


@router.post("/appointments")
def book(body: AppointmentIn, p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    a = Appointment(patient_id=p.id, doctor_id=p.doctor_id, created_by="patient", status="requested", **body.model_dump())
    db.add(a)
    db.commit()
    return row(a)


@router.post("/appointments/{appt_id}/cancel")
def cancel(appt_id: int, p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    a = db.get(Appointment, appt_id)
    if a is None or a.patient_id != p.id:
        raise HTTPException(404, "Appointment not found")
    a.status = "cancelled"
    db.commit()
    return row(a)


@router.post("/callback")
def talk_to_human(p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    """PRD §5 'Talk to a human now': lands in the clinic queue (IVR is the fallback)."""
    db.add(Alert(patient_id=p.id, rule="callback_request", severity="high", day=date.today(),
                 message="Patient asked for a call back", assigned_to=p.doctor_id))
    db.commit()
    return {"queued": True, "clinic_phone": p.doctor.phone if p.doctor else None}


@router.get("/chat")
def chat_history(p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    return [row(m) for m in db.scalars(select(Message).where(Message.patient_id == p.id).order_by(Message.created_at)).all()]


@router.post("/chat")
def chat_send(body: ChatIn, p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    msgs = handle_patient_message(db, p, body.text, body.language or p.user.language)
    db.commit()
    return [row(m) for m in msgs]

