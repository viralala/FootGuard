"""ML lab: upload a dataset, check its quality, train, compare models, predict."""

from __future__ import annotations

import json
import uuid

import numpy as np
import pandas as pd
from fastapi import APIRouter, Depends, File, HTTPException, UploadFile
from fastapi.responses import Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..db import get_db
from ..ml import registry
from ..ml.baseline import MIN_DAYS, MODEL_COLS, rolling_personal_z, with_aggregates
from ..ml.features import FEATURE_COLS
from ..ml.predict import EXPLAIN_Z
from ..ml.preprocess import clean, read_table
from ..ml.train import train_classifier, train_isolation_forest
from ..models import InsoleReading, MLModel, User
from ..schemas import PredictIn, TrainIn
from ..security import require_role
from ..simulator.seed import daily_dataframe
from .common import row

router = APIRouter(prefix="/api/ml", tags=["ml"])
clinician = require_role("doctor", "admin")
UPLOADS = get_settings().uploads_dir
MAX_UPLOAD_BYTES = 50 * 1024 * 1024


def _dataset(dataset_id: str, db: Session) -> tuple[pd.DataFrame, dict, str, bool]:
    if dataset_id == "seed":
        df = daily_dataframe(db)
        return df, {"source": "demo database (simulated)", "patients": int(df["patient_id"].nunique()),
                    "patient_days": int(len(df))}, "seed: simulated insole history", True
    path = UPLOADS / f"{dataset_id}.pkl"
    if not path.exists():
        raise HTTPException(404, "Dataset not found. Upload it again.")
    meta = json.loads((UPLOADS / f"{dataset_id}.json").read_text())
    return pd.read_pickle(path), meta["report"], meta["filename"], meta.get("is_synthetic", False)


@router.post("/upload")
async def upload(file: UploadFile = File(...), _: User = Depends(clinician)):
    content = await file.read()
    if len(content) > MAX_UPLOAD_BYTES:
        raise HTTPException(413, "File too large (50 MB max)")
    try:
        raw = read_table(content, file.filename or "upload.csv")
        daily, report = clean(raw)
    except ValueError as e:
        raise HTTPException(422, str(e))
    UPLOADS.mkdir(exist_ok=True)
    dataset_id = uuid.uuid4().hex[:12]
    daily.to_pickle(UPLOADS / f"{dataset_id}.pkl")
    is_synth = "source" in raw.columns and raw["source"].astype(str).str.lower().eq("simulated").all()
    (UPLOADS / f"{dataset_id}.json").write_text(json.dumps({"filename": file.filename, "report": report, "is_synthetic": bool(is_synth)},
                                                           default=str))
    return {"dataset_id": dataset_id, "filename": file.filename, "is_synthetic": bool(is_synth), "data_quality": report,
            "can_train": {"isolation_forest": report["patients"] >= 2,
                          "random_forest": bool(report.get("label_column")), "xgboost": bool(report.get("label_column"))},
            "preview": json.loads(daily.head(5).to_json(orient="records", date_format="iso"))}


@router.post("/train")
def train(req: TrainIn, _: User = Depends(clinician), db: Session = Depends(get_db)):
    daily, quality, name, synthetic = _dataset(req.dataset_id, db)
    try:
        if req.kind == "isolation_forest":
            bundle, metrics, params = train_isolation_forest(daily)
            task = "anomaly"
        else:
            bundle, metrics, params = train_classifier(daily, req.kind)
            task = "classify"
    except ValueError as e:
        raise HTTPException(422, str(e))
    m = registry.save_model(db, bundle=bundle, kind=req.kind, task=task, dataset_name=name, is_synthetic=synthetic,
                            feature_cols=bundle["feature_cols"], metrics=metrics, data_quality=quality, params=params,
                            activate=req.activate)
    return {"model": row(m), "metrics": metrics,
            "disclaimer": "Metrics are on simulated data and are not clinical validation." if synthetic else
                          "Metrics describe this dataset only; they are not clinical validation."}


@router.get("/models")
def models(_: User = Depends(clinician), db: Session = Depends(get_db)):
    return [row(m) for m in db.scalars(select(MLModel).order_by(MLModel.created_at.desc())).all()]


@router.post("/models/{model_id}/activate")
def activate(model_id: int, _: User = Depends(clinician), db: Session = Depends(get_db)):
    m = db.get(MLModel, model_id)
    if m is None:
        raise HTTPException(404, "Model not found")
    registry.activate_model(db, m)
    db.commit()
    return row(m)


@router.post("/predict")
def predict(req: PredictIn, _: User = Depends(clinician), db: Session = Depends(get_db)):
    """Score the LATEST day of each patient in a dataset against that patient's own earlier days."""
    daily, _q, _n, _s = _dataset(req.dataset_id, db)
    m = (db.scalar(select(MLModel).where(MLModel.version == req.model_version)) if req.model_version
         else registry.active_model(db, "anomaly"))
    if m is None:
        raise HTTPException(404, "No model to predict with")
    bundle = registry.load_bundle(m)
    z = rolling_personal_z(daily)
    if z.empty:
        raise HTTPException(422, f"No patient has {MIN_DAYS}+ days, so there is no baseline to compare with")
    latest = with_aggregates(z.sort_values("day").groupby("patient_id").tail(1))
    X = latest[MODEL_COLS].to_numpy()
    out = []
    if m.task == "anomaly":
        scores = -bundle["model"].score_samples(X)
        flags = scores > bundle["threshold"]
        probs = [None] * len(X)
    else:
        probs = bundle["model"].predict_proba(X)[:, 1]
        flags = probs >= 0.5
        scores = [None] * len(X)
    for (_, r), score, flag, prob in zip(latest.iterrows(), scores, flags, probs):
        contrib = sorted(({"feature": c, "label": bundle["friendly"].get(c, c), "z": round(float(r[f"z_{c}"]), 2)}
                          for c in FEATURE_COLS if abs(r[f"z_{c}"]) >= EXPLAIN_Z), key=lambda d: -abs(d["z"]))[:5]
        out.append({"patient_id": str(r["patient_id"]), "day": str(r["day"]), "flagged": bool(flag),
                    "anomaly_score": None if score is None else round(float(score), 4),
                    "probability": None if prob is None else round(float(prob), 4), "explanation": contrib})
    return {"model": m.version, "kind": m.kind, "predictions": out,
            "note": "Flags are for clinician review, not a diagnosis."}


@router.get("/sample-dataset")
def sample_dataset(fmt: str = "daily", _: User = Depends(clinician), db: Session = Depends(get_db)):
    """Download the simulated data as CSV, to try the upload flow. fmt=daily (features+label) or raw (frames)."""
    if fmt == "raw":
        rows = db.scalars(select(InsoleReading).limit(60000)).all()
        df = pd.DataFrame([{c.name: getattr(r, c.name) for c in InsoleReading.__table__.columns if c.name != "id"} for r in rows])
        name = "footguard_sim_raw_frames.csv"
    else:
        df = daily_dataframe(db).replace({np.nan: None})
        name = "footguard_sim_daily_features.csv"
    return Response(df.to_csv(index=False), media_type="text/csv", headers={"Content-Disposition": f'attachment; filename="{name}"'})
