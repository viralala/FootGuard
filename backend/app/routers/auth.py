from datetime import datetime

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..db import get_db
from ..models import CarePlan, Device, Patient, User
from ..schemas import LoginIn, RegisterIn
from ..security import create_token, get_current_user, hash_password, verify_password
from .common import data_mode, row

router = APIRouter(prefix="/api/auth", tags=["auth"])
DEMO_OTP = "123456"
CLINIC_CODES = {"DOC1": "8000000001", "DOC2": "8000000002"}


def _session(user: User, db: Session) -> dict:
    out = {"token": create_token(user), "user": row(user, exclude=("password_hash",)), **data_mode()}
    if user.role == "patient":
        p = db.scalar(select(Patient).where(Patient.user_id == user.id))
        out["patient_id"] = p.id if p else None
    return out


@router.post("/login")
def login(body: LoginIn, db: Session = Depends(get_db)):
    user = db.scalar(select(User).where(User.phone == body.phone))
    if user is None or not verify_password(body.password, user.password_hash):
        raise HTTPException(401, "Wrong mobile number or password")
    return _session(user, db)


@router.post("/register")
def register(body: RegisterIn, db: Session = Depends(get_db)):
    if get_settings().demo_mode and body.otp != DEMO_OTP:
        raise HTTPException(400, f"Wrong OTP (demo OTP is {DEMO_OTP})")
    if not body.consent:
        raise HTTPException(400, "Consent is required to create an account")
    if db.scalar(select(User).where(User.phone == body.phone)):
        raise HTTPException(409, "This mobile number is already registered")
    doctor = None
    if body.clinic_code:
        phone = CLINIC_CODES.get(body.clinic_code.upper())
        doctor = db.scalar(select(User).where(User.phone == phone, User.role == "doctor")) if phone else None
        if doctor is None:
            raise HTTPException(400, "Unknown clinic code")
    user = User(role="patient", name=body.name, phone=body.phone, password_hash=hash_password(body.password), language=body.language)
    db.add(user)
    db.flush()
    p = Patient(user_id=user.id, doctor_id=doctor.id if doctor else None, age=body.age, sex=body.sex,
                diabetes_type=body.diabetes_type, years_since_diagnosis=body.years_since_diagnosis,
                past_ulcer=body.past_ulcer, past_amputation=body.past_amputation,
                risk_group=3 if (body.past_ulcer or body.past_amputation) else 1,
                emergency_contact=body.emergency_contact, caregiver_name=body.caregiver_name,
                caregiver_phone=body.caregiver_phone, caregiver_consent=body.caregiver_consent, consent_at=datetime.now())
    db.add(p)
    db.flush()
    db.add(CarePlan(patient_id=p.id))
    for shoe in ("L", "R"):
        db.add(Device(patient_id=p.id, shoe=shoe, device_id=f"UNPAIRED-{p.id}-{shoe}", transport="ble"))
    db.commit()
    return _session(user, db)


@router.get("/me")
def me(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    out = {"user": row(user, exclude=("password_hash",)), **data_mode()}
    if user.role == "patient":
        p = db.scalar(select(Patient).where(Patient.user_id == user.id))
        out["patient_id"] = p.id if p else None
    return out
