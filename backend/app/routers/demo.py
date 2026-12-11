"""Stage controls for the demo. Only available when DEMO_MODE is on.

Lets the presenter reset the world, advance today's simulated data to "now", or inject a change
(e.g. make the stable patient develop a hot spot) and watch rules, ML and alerts react live.
"""

from __future__ import annotations

from datetime import date, datetime, timedelta

import numpy as np
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import delete, insert
from sqlalchemy.orm import Session

from ..config import get_settings
from ..db import get_db
from ..models import InsoleReading, Patient
from ..schemas import InjectIn
from ..sensors import PRESSURE_SITES, TEMP_SITES
from ..services.summary import recompute_daily
from ..simulator.generator import Event, all_personas, frames_for_day, persona_by_key
from ..simulator.seed import DEMO_PASSWORD, DOCTORS, STAFF, seed, write_today_frames
from .common import assessment_view, fresh_assessment

router = APIRouter(prefix="/api/demo", tags=["demo"])
_injected: dict[int, list[Event]] = {}


def demo_only():
    if not get_settings().demo_mode:
        raise HTTPException(403, "Demo controls are off (DEMO_MODE=false)")


def _persona(p: Patient):
    persona = persona_by_key(p.persona)
    if persona is None:
        raise HTTPException(400, "This patient has no simulator persona (registered by hand); send real frames instead")
    return persona


@router.get("/info")
def info():
    return {
        "demo_mode": get_settings().demo_mode, "password": DEMO_PASSWORD, "otp": "123456",
        "doctors": [{"name": d["name"], "phone": d["phone"]} for d in DOCTORS],
        "staff": [{"name": s["name"], "phone": s["phone"], "role": s["role"]} for s in STAFF],
        "patients": [{"key": p.key, "name": p.name, "phone": p.phone, "language": p.language, "story": p.story}
                     for p in all_personas() if not p.key.startswith("bg_")],
        "clinic_codes": ["DOC1", "DOC2"],
    }


@router.post("/reset", dependencies=[Depends(demo_only)])
def reset():
    _injected.clear()
    return seed(verbose=False)


@router.post("/tick/{patient_id}", dependencies=[Depends(demo_only)])
def tick(patient_id: int, db: Session = Depends(get_db)):
    """Regenerate today's simulated frames up to the current time and re-assess."""
    p = db.get(Patient, patient_id)
    if p is None:
        raise HTTPException(404, "Patient not found")
    n = write_today_frames(db, p, _persona(p), np.random.default_rng(), extra_events=_injected.get(p.id))
    a = fresh_assessment(db, p, p.user.language)
    return {"frames": n, "assessment": assessment_view(a, p.user.language)}


@router.post("/inject", dependencies=[Depends(demo_only)])
def inject(body: InjectIn, db: Session = Depends(get_db)):
    p = db.get(Patient, body.patient_id)
    if p is None:
        raise HTTPException(404, "Patient not found")
    persona = _persona(p)
    if body.kind != "clear" and body.site not in set(PRESSURE_SITES) | set(TEMP_SITES):
        raise HTTPException(422, f"site must be one of {sorted(set(PRESSURE_SITES) | set(TEMP_SITES))}")
    if body.kind == "clear":
        _injected.pop(p.id, None)
    else:
        _injected.setdefault(p.id, []).append(Event(body.kind, start_days_ago=body.days - 1, end_days_ago=0,
                                                    foot=body.foot, site=body.site, magnitude=body.magnitude))
    events = _injected.get(p.id, [])
    rng = np.random.default_rng()
    today = date.today()
    for d in range(max(body.days - 1, 0), 0, -1):  # earlier days of the injected change
        day = today - timedelta(days=d)
        start = datetime.combine(day, datetime.min.time())
        db.execute(delete(InsoleReading).where(InsoleReading.patient_id == p.id, InsoleReading.ts >= start,
                                               InsoleReading.ts < start + timedelta(days=1), InsoleReading.source == "simulated"))
        frames, label = frames_for_day(persona, day, d, rng, extra_events=events)
        if frames:
            db.execute(insert(InsoleReading), [{"patient_id": p.id, **f} for f in frames])
        recompute_daily(db, p.id, day, scenario_label=label)
    write_today_frames(db, p, persona, rng, extra_events=events)
    a = fresh_assessment(db, p, p.user.language)
    return {"injected": [e.__dict__ for e in events], "assessment": assessment_view(a, p.user.language)}


@router.get("/live/{patient_id}", dependencies=[Depends(demo_only)])
def live_frame(patient_id: int, db: Session = Depends(get_db)):
    """One fresh pair of frames for animating the shoe screen. Not stored. Tagged SIMULATED."""
    p = db.get(Patient, patient_id)
    if p is None:
        raise HTTPException(404, "Patient not found")
    frames, _ = frames_for_day(_persona(p), date.today(), 0, np.random.default_rng(), interval_s=60,
                               end_at=datetime.now().replace(microsecond=0), extra_events=_injected.get(p.id))
    pair = {f["shoe"]: f for f in frames[-2:]} if frames else {}
    return {"source": "simulated", "ts": datetime.now().isoformat(),
            "shoes": {s: {"pressure_kpa": {k: f[f"p_{k}"] for k in PRESSURE_SITES},
                          "temp_c": {k: f[f"t_{k}"] for k in TEMP_SITES},
                          "humidity": f["humidity"], "steps": f["steps"], "battery_pct": f["battery_pct"]}
                      for s, f in pair.items()}}
