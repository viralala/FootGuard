"""Doctor / clinic-staff API. A doctor sees only their own patients; admins see all."""

from datetime import date, datetime

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import (Alert, Appointment, Assessment, CarePlan, Checkin, ClinicalNote, GlucoseReading, IVRCall, Message,
                      Patient, TouchTest, User)
from ..schemas import AppointmentUpdate, CarePlanIn, NoteIn, ReplyIn
from ..security import doctor_patient, require_role
from .common import (assessment_view, baseline_view, data_mode, foot_map, fresh_assessment, patient_card, row, trends)

router = APIRouter(prefix="/api/doctor", tags=["doctor"])
clinician = require_role("doctor", "admin", "staff")
CALL_LIST_RULES = ("low_wear", "no_sync", "not_recording", "ivr_call_list", "callback_request")


def _my_patients(db: Session, user: User) -> list[Patient]:
    q = select(Patient)
    if user.role == "doctor":
        q = q.where(Patient.doctor_id == user.id)
    return db.scalars(q).all()


@router.get("/patients")
def patients(user: User = Depends(clinician), db: Session = Depends(get_db)):
    """Risk-sorted list: status first (urgent on top), then IWGDF risk group, then open alerts."""
    cards = [patient_card(db, p) for p in _my_patients(db, user)]
    cards.sort(key=lambda c: (c["status_rank"], -c["risk_group"], -c["open_alerts"]))
    counts = {}
    for c in cards:
        counts[c["status"]] = counts.get(c["status"], 0) + 1
    return {**data_mode(), "patients": cards, "counts": counts}


@router.get("/patients/{patient_id}")
def patient_detail(patient_id: int, lang: str = Query("en", pattern="^(en|hi)$"), user: User = Depends(clinician),
                   db: Session = Depends(get_db)):
    p = doctor_patient(patient_id, user, db)
    a = db.scalar(select(Assessment).where(Assessment.patient_id == p.id, Assessment.day == date.today()))
    plan = db.scalar(select(CarePlan).where(CarePlan.patient_id == p.id))
    return {
        **data_mode(), "card": patient_card(db, p), "profile": row(p), "user": row(p.user, exclude=("password_hash",)),
        "care_plan": row(plan) if plan else None, "assessment": assessment_view(a, lang),
        "checkins": [row(c) for c in db.scalars(select(Checkin).where(Checkin.patient_id == p.id)
                                                .order_by(Checkin.day.desc()).limit(14)).all()],
        "touch_tests": [row(t) for t in db.scalars(select(TouchTest).where(TouchTest.patient_id == p.id)
                                                   .order_by(TouchTest.day.desc()).limit(5)).all()],
        "glucose": [row(g) for g in db.scalars(select(GlucoseReading).where(GlucoseReading.patient_id == p.id)
                                               .order_by(GlucoseReading.taken_on.desc()).limit(30)).all()],
        "alerts": [row(x) for x in db.scalars(select(Alert).where(Alert.patient_id == p.id).order_by(Alert.created_at.desc()).limit(20)).all()],
        "appointments": [row(x) for x in db.scalars(select(Appointment).where(Appointment.patient_id == p.id)).all()],
        "notes": [row(n) for n in db.scalars(select(ClinicalNote).where(ClinicalNote.patient_id == p.id)
                                             .order_by(ClinicalNote.created_at.desc())).all()],
        "ivr_calls": [row(c) for c in db.scalars(select(IVRCall).where(IVRCall.patient_id == p.id)).all()],
    }


@router.get("/patients/{patient_id}/trends")
def patient_trends(patient_id: int, days: int = Query(30, ge=7, le=90), user: User = Depends(clinician), db: Session = Depends(get_db)):
    p = doctor_patient(patient_id, user, db)
    return {**data_mode(), "days": trends(db, p.id, days)}


@router.get("/patients/{patient_id}/foot")
def patient_foot(patient_id: int, day: date | None = None, user: User = Depends(clinician), db: Session = Depends(get_db)):
    p = doctor_patient(patient_id, user, db)
    return {**data_mode(), **foot_map(db, p.id, day or date.today(), "en")}


@router.get("/patients/{patient_id}/baseline")
def patient_baseline(patient_id: int, day: date | None = None, user: User = Depends(clinician), db: Session = Depends(get_db)):
    """Today vs this patient's usual (median of previous 28 days) for every feature."""
    p = doctor_patient(patient_id, user, db)
    return {**data_mode(), "features": baseline_view(db, p.id, day or date.today())}


@router.post("/patients/{patient_id}/reassess")
def reassess(patient_id: int, user: User = Depends(clinician), db: Session = Depends(get_db)):
    p = doctor_patient(patient_id, user, db)
    return assessment_view(fresh_assessment(db, p, "en"), "en")


@router.put("/patients/{patient_id}/care-plan")
def update_care_plan(patient_id: int, body: CarePlanIn, user: User = Depends(require_role("doctor", "admin")),
                     db: Session = Depends(get_db)):
    p = doctor_patient(patient_id, user, db)
    plan = db.scalar(select(CarePlan).where(CarePlan.patient_id == p.id)) or CarePlan(patient_id=p.id)
    db.add(plan)
    for k, v in body.model_dump(exclude_none=True).items():
        setattr(plan, k, v)
    plan.updated_by = user.id
    db.flush()
    fresh_assessment(db, p, "en")
    return row(plan)


@router.post("/patients/{patient_id}/notes")
def add_note(patient_id: int, body: NoteIn, user: User = Depends(require_role("doctor", "admin")), db: Session = Depends(get_db)):
    p = doctor_patient(patient_id, user, db)
    n = ClinicalNote(patient_id=p.id, doctor_id=user.id, text=body.text)
    db.add(n)
    db.commit()
    return row(n)


@router.get("/patients/{patient_id}/chat")
def patient_chat(patient_id: int, user: User = Depends(clinician), db: Session = Depends(get_db)):
    p = doctor_patient(patient_id, user, db)
    return [row(m) for m in db.scalars(select(Message).where(Message.patient_id == p.id).order_by(Message.created_at)).all()]


@router.post("/patients/{patient_id}/chat")
def reply(patient_id: int, body: ReplyIn, user: User = Depends(clinician), db: Session = Depends(get_db)):
    p = doctor_patient(patient_id, user, db)
    m = Message(patient_id=p.id, sender_id=user.id, lane="human", text=body.text, language=p.user.language)
    db.add(m)
    db.commit()
    return row(m)


@router.get("/alerts")
def alerts(status: str = Query("open", pattern="^(open|acknowledged|closed|all)$"), user: User = Depends(clinician),
           db: Session = Depends(get_db)):
    ids = [p.id for p in _my_patients(db, user)]
    q = select(Alert).where(Alert.patient_id.in_(ids))
    if status != "all":
        q = q.where(Alert.status == status)
    rank = {"urgent": 0, "high": 1, "medium": 2, "low": 3}
    names = {p.id: p.user.name for p in _my_patients(db, user)}
    out = [{**row(a), "patient_name": names.get(a.patient_id)} for a in db.scalars(q).all()]
    out.sort(key=lambda a: (rank.get(a["severity"], 9), a["created_at"]))
    return {**data_mode(), "alerts": out}


def _alert_for(alert_id: int, user: User, db: Session) -> Alert:
    a = db.get(Alert, alert_id)
    if a is None:
        raise HTTPException(404, "Alert not found")
    doctor_patient(a.patient_id, user, db)
    return a


@router.post("/alerts/{alert_id}/ack")
def ack(alert_id: int, user: User = Depends(clinician), db: Session = Depends(get_db)):
    a = _alert_for(alert_id, user, db)
    a.status, a.acknowledged_at = "acknowledged", datetime.now()
    db.commit()
    return row(a)


@router.post("/alerts/{alert_id}/close")
def close(alert_id: int, user: User = Depends(clinician), db: Session = Depends(get_db)):
    a = _alert_for(alert_id, user, db)
    a.status, a.closed_at = "closed", datetime.now()
    db.commit()
    return row(a)


@router.get("/call-list")
def call_list(user: User = Depends(clinician), db: Session = Depends(get_db)):
    """Clinic staff / ASHA call list: patients who are not recording, not wearing shoes, or flagged by IVR."""
    ids = [p.id for p in _my_patients(db, user)]
    items = db.scalars(select(Alert).where(Alert.patient_id.in_(ids), Alert.rule.in_(CALL_LIST_RULES), Alert.status != "closed")).all()
    by_patient: dict[int, dict] = {}
    for a in items:
        p = db.get(Patient, a.patient_id)
        entry = by_patient.setdefault(p.id, {"patient_id": p.id, "name": p.user.name, "phone": p.user.phone,
                                             "language": p.user.language, "reasons": []})
        entry["reasons"].append({"rule": a.rule, "message": a.message, "alert_id": a.id})
    return {**data_mode(), "call_list": list(by_patient.values())}


@router.get("/appointments")
def appointments(user: User = Depends(clinician), db: Session = Depends(get_db)):
    ids = {p.id: p.user.name for p in _my_patients(db, user)}
    rows = db.scalars(select(Appointment).where(Appointment.patient_id.in_(ids)).order_by(Appointment.starts_at)).all()
    return [{**row(a), "patient_name": ids[a.patient_id]} for a in rows]


@router.patch("/appointments/{appt_id}")
def update_appointment(appt_id: int, body: AppointmentUpdate, user: User = Depends(clinician), db: Session = Depends(get_db)):
    a = db.get(Appointment, appt_id)
    if a is None:
        raise HTTPException(404, "Appointment not found")
    doctor_patient(a.patient_id, user, db)
    for k, v in body.model_dump(exclude_none=True).items():
        setattr(a, k, v)
    db.commit()
    return row(a)
