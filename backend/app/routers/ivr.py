"""IVR (mock). Same request/response shape a real Exotel/Twilio webhook handler would use."""

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import User
from ..schemas import IVRIn
from ..security import doctor_patient, require_role
from ..services import ivr
from .common import row

router = APIRouter(prefix="/api/ivr", tags=["ivr"])
clinic = require_role("doctor", "staff", "admin")


@router.get("/script")
def script(lang: str = Query("hi", pattern="^(en|hi)$")):
    return {"language": lang, "steps": ivr.script(lang),
            "rules": "A 'yes' to wound, or no answer after 2 tries, puts the patient on the clinic call list."}


@router.post("/simulate")
def simulate(body: IVRIn, user: User = Depends(clinic), db: Session = Depends(get_db)):
    p = doctor_patient(body.patient_id, user, db)
    call = ivr.process(db, p, body.reason, body.answers, body.attempts, p.user.language)
    db.commit()
    return {"call": row(call), "script": ivr.script(p.user.language)}
