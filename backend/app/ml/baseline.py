"""Personal baselines: each patient is compared with their own usual days, not a population norm.

Baseline for day D = median and MAD of that patient's previous `window` days (D excluded),
needing at least `min_days`. A feature becomes a personal z-score:

    z = (x - median) / max(1.4826 * MAD, floor)
"""

from __future__ import annotations

import numpy as np
import pandas as pd

from .features import FEATURE_COLS, FEATURE_GROUPS, SCALE_FLOOR

WINDOW_DAYS = 28
MIN_DAYS = 7
Z_CLIP = 10.0


def baseline_stats(history: pd.DataFrame, cols: list[str] = FEATURE_COLS) -> dict[str, dict]:
    """Median / robust scale per feature from a patient's history rows."""
    stats = {}
    for c in cols:
        vals = pd.to_numeric(history[c], errors="coerce").dropna() if c in history else pd.Series(dtype=float)
        if len(vals) == 0:
            stats[c] = {"median": None, "scale": None, "n": 0}
            continue
        med = float(vals.median())
        mad = float((vals - med).abs().median())
        stats[c] = {"median": med, "scale": max(1.4826 * mad, SCALE_FLOOR.get(c, 1e-3)), "n": int(len(vals))}
    return stats


def zscores(row: dict | pd.Series, stats: dict[str, dict], cols: list[str] = FEATURE_COLS) -> dict[str, float]:
    z = {}
    for c in cols:
        x, s = row.get(c), stats.get(c, {})
        if x is None or (isinstance(x, float) and np.isnan(x)) or s.get("median") is None:
            z[c] = 0.0  # missing => "no evidence of change"; data-quality flags carry the gap
        else:
            z[c] = float(np.clip((float(x) - s["median"]) / s["scale"], -Z_CLIP, Z_CLIP))
    return z


def rolling_personal_z(daily: pd.DataFrame, window: int = WINDOW_DAYS, min_days: int = MIN_DAYS) -> pd.DataFrame:
    """For every patient-day with enough prior history, its features as personal z-scores.

    Uses only days BEFORE each row, so there is no look-ahead leakage.
    Returns columns: patient_id, day, z_<feature>..., plus any label columns passed through.
    """
    out = []
    daily = daily.sort_values(["patient_id", "day"])
    passthrough = [c for c in daily.columns if c not in FEATURE_COLS and c not in ("patient_id", "day")]
    for pid, g in daily.groupby("patient_id", sort=False):
        g = g.reset_index(drop=True)
        for i in range(len(g)):
            hist = g.iloc[max(0, i - window):i]
            if len(hist) < min_days:
                continue
            stats = baseline_stats(hist)
            z = zscores(g.iloc[i], stats)
            row = {"patient_id": pid, "day": g.at[i, "day"], **{f"z_{k}": v for k, v in z.items()}}
            for c in passthrough:
                row[c] = g.at[i, c]
            out.append(row)
    return pd.DataFrame(out)


Z_COLS = [f"z_{c}" for c in FEATURE_COLS]

GROUPS = sorted(set(FEATURE_GROUPS.values()))
AGG_COLS = [f"zmax_{g}" for g in GROUPS] + ["zmean_abs"]
MODEL_COLS = Z_COLS + AGG_COLS


def with_aggregates(z: pd.DataFrame) -> pd.DataFrame:
    """Add per-group 'largest personal deviation' features.

    A big change in one sensor group (say, steps at +10 SD) can be diluted across 27 inputs;
    the group maxima let the Isolation Forest isolate such days directly.
    """
    z = z.copy()
    for g in GROUPS:
        cols = [f"z_{c}" for c in FEATURE_COLS if FEATURE_GROUPS[c] == g]
        z[f"zmax_{g}"] = z[cols].abs().max(axis=1)
    z["zmean_abs"] = z[Z_COLS].abs().mean(axis=1)
    return z


def model_row(z: dict[str, float]) -> list[float]:
    """Same as with_aggregates for a single day's z dict (keys = raw feature names)."""
    frame = pd.DataFrame([{f"z_{k}": v for k, v in z.items()}])
    return with_aggregates(frame)[MODEL_COLS].iloc[0].tolist()
