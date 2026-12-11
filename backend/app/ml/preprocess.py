"""Load an uploaded CSV/Excel dataset, clean it and report data quality.

Two accepted shapes (detected automatically):
  * raw frames : patient_id, ts, shoe (L/R), p_<site>..., t_<site>..., humidity, steps[, source, interval_s]
  * daily rows : patient_id, day, and any of the engineered feature columns (see features.FEATURE_COLS)
Either shape may carry a label column (label / outcome / target / ulcer / scenario_label).
"""

from __future__ import annotations

import io
import re

import numpy as np
import pandas as pd

from ..sensors import PRESSURE_COLS, TEMP_COLS, VALID_RANGES
from .features import FEATURE_COLS, frames_to_daily

ALIASES = {
    "patient": "patient_id", "patientid": "patient_id", "pid": "patient_id", "subject": "patient_id", "subject_id": "patient_id",
    "timestamp": "ts", "time": "ts", "datetime": "ts", "date_time": "ts",
    "date": "day",
    "foot": "shoe", "side": "shoe",
    "rh": "humidity", "humidity_pct": "humidity",
    "step_count": "steps",
}
LABEL_CANDIDATES = ("label", "outcome", "target", "ulcer", "y", "scenario_label")
# Feature names are case-sensitive (tmean_L, pk_R_met1); map lower-cased headers back to them.
_CANON = {c.lower(): c for c in FEATURE_COLS}


def _norm(col: str) -> str:
    c = re.sub(r"[^0-9a-zA-Z]+", "_", str(col).strip().lower()).strip("_")
    return _CANON.get(c) or ALIASES.get(c, c)


def read_table(content: bytes, filename: str) -> pd.DataFrame:
    name = filename.lower()
    if name.endswith((".xlsx", ".xls")):
        return pd.read_excel(io.BytesIO(content))
    if name.endswith(".csv") or name.endswith(".txt"):
        return pd.read_csv(io.BytesIO(content))
    raise ValueError("Upload a .csv or .xlsx file")


def detect_label(df: pd.DataFrame) -> str | None:
    for c in LABEL_CANDIDATES:
        if c in df.columns and df[c].dropna().nunique() == 2:
            return c
    return None


def clean(df_in: pd.DataFrame) -> tuple[pd.DataFrame, dict]:
    """Return (daily feature table, data-quality report)."""
    df = df_in.copy()
    df.columns = [_norm(c) for c in df.columns]
    report: dict = {"rows_in": int(len(df)), "columns_in": list(df.columns), "warnings": []}

    if "patient_id" not in df.columns:
        raise ValueError("Dataset needs a patient_id column (or patient / subject_id). "
                         "Patient IDs are required so training and testing can be split by patient.")

    is_raw = "ts" in df.columns and "shoe" in df.columns and any(c in df.columns for c in PRESSURE_COLS + TEMP_COLS)
    report["format"] = "raw_frames" if is_raw else "daily_features"
    label_col = detect_label(df)
    report["label_column"] = label_col

    before = len(df)
    df = df.drop_duplicates()
    report["duplicates_removed"] = int(before - len(df))
    df = df[df["patient_id"].notna()]

    out_of_range: dict[str, int] = {}
    if is_raw:
        df["ts"] = pd.to_datetime(df["ts"], errors="coerce")
        bad_ts = int(df["ts"].isna().sum())
        if bad_ts:
            report["warnings"].append(f"{bad_ts} rows had an unreadable timestamp and were dropped")
        df = df[df["ts"].notna()]
        df["shoe"] = df["shoe"].astype(str).str.upper().str[0].map({"L": "L", "R": "R"})
        df = df[df["shoe"].notna()]
        for c, key in [*[(c, "pressure_kpa") for c in PRESSURE_COLS], *[(c, "temp_c") for c in TEMP_COLS], ("humidity", "humidity_pct")]:
            if c not in df.columns:
                df[c] = np.nan
                continue
            df[c] = pd.to_numeric(df[c], errors="coerce")
            lo, hi = VALID_RANGES[key]
            mask = (df[c] < lo) | (df[c] > hi)
            if mask.any():
                out_of_range[c] = int(mask.sum())
                df.loc[mask, c] = np.nan
        df["steps"] = pd.to_numeric(df.get("steps", 0), errors="coerce").fillna(0)
        if "interval_s" in df.columns:
            df["interval_s"] = pd.to_numeric(df["interval_s"], errors="coerce").fillna(60)
        sensor_cols = PRESSURE_COLS + TEMP_COLS + ["humidity"]
        report["missing_pct_raw"] = {c: round(float(df[c].isna().mean() * 100), 2) for c in sensor_cols}
        if "source" in df.columns:
            report["source_mix"] = df["source"].astype(str).str.lower().value_counts(normalize=True).round(3).to_dict()
        labels = None
        if label_col:
            df["_day"] = df["ts"].dt.date
            labels = df.groupby(["patient_id", "_day"])[label_col].max().rename("label").reset_index().rename(columns={"_day": "day"})
        daily = frames_to_daily(df)
        if labels is not None:
            daily = daily.merge(labels, on=["patient_id", "day"], how="left")
    else:
        if "day" not in df.columns:
            raise ValueError("Daily-format datasets need a day/date column")
        df["day"] = pd.to_datetime(df["day"], errors="coerce").dt.date
        df = df[df["day"].notna()]
        present = [c for c in FEATURE_COLS if c in df.columns]
        if len(present) < 3:
            raise ValueError(f"Found only {len(present)} known feature columns. Expected names like: {', '.join(FEATURE_COLS[:6])}...")
        for c in FEATURE_COLS:
            df[c] = pd.to_numeric(df[c], errors="coerce") if c in df.columns else np.nan
        keep = ["patient_id", "day", *FEATURE_COLS] + ([label_col] if label_col else [])
        daily = df[keep].rename(columns={label_col: "label"} if label_col else {})
        daily = daily.groupby(["patient_id", "day"], as_index=False).mean(numeric_only=True)

    if "label" in daily.columns:
        daily["label"] = pd.to_numeric(daily["label"], errors="coerce")
        uniq = sorted(daily["label"].dropna().unique())
        if len(uniq) == 2 and uniq != [0, 1]:
            daily["label"] = (daily["label"] == uniq[1]).astype(float)

    missing = {c: round(float(daily[c].isna().mean() * 100), 2) for c in FEATURE_COLS}
    all_missing = [c for c, v in missing.items() if v == 100.0]
    if all_missing:
        report["warnings"].append(f"{len(all_missing)} feature(s) are absent and will be treated as 'no change': {', '.join(all_missing[:8])}")

    per_patient_days = daily.groupby("patient_id")["day"].nunique()
    short = per_patient_days[per_patient_days < 8]
    if len(short):
        report["warnings"].append(f"{len(short)} patient(s) have fewer than 8 days; they cannot form a personal baseline yet")
    if daily["patient_id"].nunique() < 4:
        report["warnings"].append("Fewer than 4 patients: a patient-separated test set will be very small")

    report.update({
        "patients": int(daily["patient_id"].nunique()),
        "patient_days": int(len(daily)),
        "date_range": [str(daily["day"].min()), str(daily["day"].max())] if len(daily) else None,
        "out_of_range_values_removed": out_of_range,
        "missing_pct_features": missing,
        "label_distribution": (daily["label"].value_counts().to_dict() if "label" in daily.columns else None),
        "days_per_patient": {"min": int(per_patient_days.min()), "median": float(per_patient_days.median()),
                             "max": int(per_patient_days.max())} if len(per_patient_days) else None,
    })
    if report["label_distribution"]:
        report["label_distribution"] = {str(int(k)): int(v) for k, v in report["label_distribution"].items()}
    return daily, report
