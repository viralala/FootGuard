"""Sensor ingestion. Transport-agnostic: the patient app relays BLE (ESP32) or Web Serial
(Arduino Uno) frames with the patient's token; a gateway (Raspberry Pi / ESP32 over Wi-Fi)
posts with the shared device key instead.
"""

from datetime import date, datetime

from fastapi import APIRouter, Depends, Header, HTTPException
from sqlalchemy import insert, select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..db import get_db
from ..models import Device, InsoleReading, Patient
from ..schemas import DeviceBatchIn, FrameBatchIn
from ..security import current_patient
from ..sensors import PRESSURE_SITES, TEMP_SITES
from .common import assessment_view, data_mode, foot_map, fresh_assessment

router = APIRouter(prefix="/api/readings", tags=["readings"])


def _ingest(db: Session, patient: Patient, body: FrameBatchIn) -> dict:
    now = datetime.now().replace(microsecond=0)
    rows = []
    for f in body.frames:
        r = {"patient_id": patient.id, "shoe": f.shoe, "ts": (f.ts.replace(tzinfo=None) if f.ts else now),
             "humidity": f.rh, "steps": f.steps, "battery_pct": f.battery, "interval_s": f.interval_s, "source": body.source}
        r.update({f"p_{s}": v for s, v in zip(PRESSURE_SITES, f.p)})
        r.update({f"t_{s}": v for s, v in zip(TEMP_SITES, f.t)})
        rows.append(r)
    db.execute(insert(InsoleReading), rows)

    for shoe in ("L", "R"):
        shoe_frames = [f for f in body.frames if f.shoe == shoe]
        if not shoe_frames:
            continue
        dev = db.scalar(select(Device).where(Device.patient_id == patient.id, Device.shoe == shoe))
        if dev is None:
            dev = Device(patient_id=patient.id, shoe=shoe, device_id=f"{body.transport}-{patient.id}-{shoe}")
            db.add(dev)
        dev.transport = body.transport
        dev.last_sync = now
        if body.device_ids and shoe in body.device_ids:
            dev.device_id = body.device_ids[shoe]
        if body.firmware:
            dev.firmware = body.firmware
        if shoe_frames[-1].battery is not None:
            dev.battery_pct = shoe_frames[-1].battery
    db.flush()

    days = sorted({r["ts"].date() for r in rows})
    lang = patient.user.language
    a = None
    for d in days:
        if d == date.today():
            a = fresh_assessment(db, patient, lang)
    db.commit()
    return {"stored": len(rows), "days": [d.isoformat() for d in days], "source": body.source,
            "assessment": assessment_view(a, lang) if a else None}


@router.post("/batch")
def upload_batch(body: FrameBatchIn, p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    """Patient app relays frames read from the shoes (BLE / Web Serial)."""
    return _ingest(db, p, body)


@router.post("/device")
def upload_from_gateway(body: DeviceBatchIn, x_device_key: str = Header(...), db: Session = Depends(get_db)):
    """Gateway upload (Raspberry Pi or ESP32 Wi-Fi). Auth = shared device key header."""
    if x_device_key != get_settings().device_key:
        raise HTTPException(401, "Bad device key")
    p = db.get(Patient, body.patient_id)
    if p is None:
        raise HTTPException(404, "Patient not found")
    return _ingest(db, p, body)


@router.get("/latest")
def latest(p: Patient = Depends(current_patient), db: Session = Depends(get_db)):
    out = {}
    for shoe in ("L", "R"):
        r = db.scalar(select(InsoleReading).where(InsoleReading.patient_id == p.id, InsoleReading.shoe == shoe)
                      .order_by(InsoleReading.ts.desc()).limit(1))
        out[shoe] = None if r is None else {
            "ts": r.ts.isoformat(), "source": r.source, "battery_pct": r.battery_pct, "humidity": r.humidity, "steps": r.steps,
            "pressure_kpa": {s: getattr(r, f"p_{s}") for s in PRESSURE_SITES},
            "temp_c": {s: getattr(r, f"t_{s}") for s in TEMP_SITES},
        }
    return {**data_mode(), "frames": out, "today": foot_map(db, p.id, date.today(), p.user.language)}
