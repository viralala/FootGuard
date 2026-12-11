"""Export the simulated data to data/sample/ as CSV and XLSX, for the ML-lab upload demo.

python scripts/export_sample_data.py      (run after the demo DB is seeded)
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

import pandas as pd  # noqa: E402
from sqlalchemy import select  # noqa: E402
from sqlalchemy.orm import Session  # noqa: E402

from app.config import REPO_DIR  # noqa: E402
from app.db import engine  # noqa: E402
from app.models import InsoleReading, Patient  # noqa: E402
from app.simulator.seed import daily_dataframe  # noqa: E402

OUT = REPO_DIR / "data" / "sample"

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    with Session(engine) as db:
        keys = {p.id: p.persona for p in db.scalars(select(Patient)).all()}
        daily = daily_dataframe(db)
        daily.insert(1, "persona", daily["patient_id"].map(keys))
        daily.sort_values(["patient_id", "day"]).to_csv(OUT / "sim_daily_features.csv", index=False)
        daily.sort_values(["patient_id", "day"]).to_excel(OUT / "sim_daily_features.xlsx", index=False)
        cols = [c.name for c in InsoleReading.__table__.columns if c.name != "id"]
        raw = pd.DataFrame([{c: getattr(r, c) for c in cols} for r in db.scalars(select(InsoleReading)).all()])
        raw.to_csv(OUT / "sim_raw_frames.csv", index=False)
        unlabeled = daily.drop(columns=["label"])
        unlabeled.to_csv(OUT / "sim_daily_features_unlabeled.csv", index=False)
    print(f"Wrote {len(daily)} daily rows and {len(raw)} raw frames to {OUT}")
