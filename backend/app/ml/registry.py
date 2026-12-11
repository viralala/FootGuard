"""Save, load and activate trained models (joblib file + a row in ml_models)."""

from __future__ import annotations

from datetime import datetime
from pathlib import Path
from typing import Any

import joblib
from sqlalchemy import select, update
from sqlalchemy.orm import Session

from ..config import get_settings
from ..models import MLModel

_cache: dict[str, Any] = {}


def save_model(db: Session, *, bundle: dict, kind: str, task: str, dataset_name: str, is_synthetic: bool,
               feature_cols: list[str], metrics: dict, data_quality: dict, params: dict, activate: bool = True) -> MLModel:
    models_dir: Path = get_settings().models_dir
    models_dir.mkdir(parents=True, exist_ok=True)
    version = f"{kind}-{datetime.now().strftime('%Y%m%d-%H%M%S-%f')}"
    path = models_dir / f"{version}.joblib"
    joblib.dump(bundle, path)
    row = MLModel(version=version, kind=kind, task=task, path=str(path), dataset_name=dataset_name,
                  is_synthetic=is_synthetic, feature_cols=feature_cols, metrics=metrics,
                  data_quality=data_quality, params=params, is_active=False)
    db.add(row)
    db.flush()
    if activate:
        activate_model(db, row)
    db.commit()
    return row


def activate_model(db: Session, row: MLModel) -> None:
    """One active model per task (anomaly / classify)."""
    db.execute(update(MLModel).where(MLModel.task == row.task).values(is_active=False))
    row.is_active = True


def active_model(db: Session, task: str = "anomaly") -> MLModel | None:
    return db.scalar(select(MLModel).where(MLModel.task == task, MLModel.is_active.is_(True)))


def load_bundle(row: MLModel) -> dict:
    if row.version not in _cache:
        _cache[row.version] = joblib.load(row.path)
    return _cache[row.version]
