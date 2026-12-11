"""Mock IVR. Produces the call script and processes keypad answers exactly as a real
provider webhook would (Exotel / Twilio), so swapping in a real provider only changes transport.
"""

from __future__ import annotations

from datetime import date

from sqlalchemy.orm import Session

from ..models import Alert, IVRCall, Patient

SCRIPT = [
    {"id": "sugar", "en": "Did you check your sugar today? Press 1 for yes, 2 for no.",
     "hi": "क्या आपने आज अपनी शुगर जाँची? हाँ के लिए 1 दबाएँ, नहीं के लिए 2 दबाएँ।"},
    {"id": "wound", "en": "Do you have any wound on your foot? Press 1 for yes, 2 for no.",
     "hi": "क्या आपके पैर पर कोई घाव है? हाँ के लिए 1 दबाएँ, नहीं के लिए 2 दबाएँ।"},
    {"id": "shoes", "en": "Did you wear your smart shoes today? Press 1 for yes, 2 for no.",
     "hi": "क्या आपने आज अपने स्मार्ट जूते पहने? हाँ के लिए 1 दबाएँ, नहीं के लिए 2 दबाएँ।"},
]


def script(lang: str) -> list[dict]:
    return [{"id": s["id"], "prompt": s[lang]} for s in SCRIPT]


def process(db: Session, patient: Patient, reason: str, answers: dict, attempts: int, lang: str) -> IVRCall:
    """answers: {"sugar": "1"|"2", "wound": ..., "shoes": ...}; empty = no answer."""
    if not answers:
        outcome = "needs_human" if attempts >= 2 else "no_answer"
    elif answers.get("wound") == "1":
        outcome = "needs_human"
    else:
        outcome = "ok"
    call = IVRCall(patient_id=patient.id, language=lang, reason=reason, answers=answers, attempts=attempts, outcome=outcome)
    db.add(call)
    if outcome == "needs_human":
        why = "reported a foot wound on the IVR call" if answers.get("wound") == "1" else f"no answer after {attempts} IVR attempts"
        db.add(Alert(patient_id=patient.id, rule="ivr_call_list", severity="urgent" if answers.get("wound") == "1" else "medium",
                     day=date.today(), message=f"Add to clinic call list: {why}", details={"answers": answers},
                     assigned_to=patient.doctor_id))
    db.flush()
    return call
