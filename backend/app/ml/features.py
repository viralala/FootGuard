"""Turn minute-level insole frames into one row of features per patient-day.

Used by the live pipeline (services/summary.py) and by dataset uploads (ml/preprocess.py),
so training and inference always see identical features.
"""

from __future__ import annotations

import numpy as np
import pandas as pd

from ..sensors import FOREFOOT_SITES, PRESSURE_SITES, TEMP_SITES

WORN_TOTAL_KPA = 20.0  # sum of all 6 sites above this => shoe is on a foot
STANDING_LOAD_KPA = 200.0  # a site above this with no steps => sustained load minute

FEATURE_GROUPS: dict[str, str] = {}


def _register(name: str, group: str) -> str:
    FEATURE_GROUPS[name] = group
    return name


DT_FEATURES = [_register(f"dt_{s}", "temperature") for s in TEMP_SITES]
ABS_DT_MAX = _register("abs_dt_max", "temperature")
TMEAN_FEATURES = [_register(f"tmean_{f}", "temperature") for f in ("L", "R")]
PEAK_FEATURES = [_register(f"pk_{f}_{s}", "pressure") for f in ("L", "R") for s in PRESSURE_SITES]
FF_SHARE_FEATURES = [_register(f"ff_share_{f}", "pressure") for f in ("L", "R")]
PRESS_ASYM = _register("press_asym", "pressure")
STEPS = _register("steps", "activity")
WEAR = _register("wear_minutes", "activity")
SUSTAINED = _register("sustained_minutes", "activity")
RH_FEATURES = [_register(f"rh_{f}", "humidity") for f in ("L", "R")]

FEATURE_COLS: list[str] = [
    *DT_FEATURES, ABS_DT_MAX, *TMEAN_FEATURES, *PEAK_FEATURES, *FF_SHARE_FEATURES,
    PRESS_ASYM, STEPS, WEAR, SUSTAINED, *RH_FEATURES,
]

# Minimum spread used when turning a feature into a personal z-score, so a very steady
# patient does not get huge z-scores from tiny changes. Units follow the feature.
SCALE_FLOOR: dict[str, float] = {
    **{c: 0.35 for c in DT_FEATURES}, ABS_DT_MAX: 0.35,
    **{c: 0.4 for c in TMEAN_FEATURES},
    **{c: 20.0 for c in PEAK_FEATURES},
    **{c: 0.025 for c in FF_SHARE_FEATURES}, PRESS_ASYM: 0.03,
    STEPS: 600.0, WEAR: 40.0, SUSTAINED: 6.0,
    **{c: 3.0 for c in RH_FEATURES},
}

FRIENDLY = {
    "dt_hallux": "Big-toe temperature difference (L−R)",
    "dt_met1": "Forefoot temperature difference (L−R)",
    "dt_heel": "Heel temperature difference (L−R)",
    "abs_dt_max": "Largest left–right temperature difference",
    "tmean_L": "Left foot average temperature",
    "tmean_R": "Right foot average temperature",
    "ff_share_L": "Share of left-foot load on the forefoot",
    "ff_share_R": "Share of right-foot load on the forefoot",
    "press_asym": "Left–right pressure imbalance",
    "steps": "Steps",
    "wear_minutes": "Shoe wear time",
    "sustained_minutes": "Minutes of standing load without moving",
    "rh_L": "Humidity in left shoe",
    "rh_R": "Humidity in right shoe",
}
for _f in ("L", "R"):
    for _s in PRESSURE_SITES:
        FRIENDLY[f"pk_{_f}_{_s}"] = f"Peak pressure, {'left' if _f == 'L' else 'right'} {_s}"


def _longest_true_run(mask: np.ndarray, weights: np.ndarray) -> float:
    """Longest unbroken stretch of True, measured in minutes (each frame weighted by its duration)."""
    best = run = 0.0
    for v, w in zip(mask, weights):
        run = run + w if v else 0.0
        best = max(best, run)
    return best


def _shoe_stats(frames: pd.DataFrame) -> dict:
    p_cols = [f"p_{s}" for s in PRESSURE_SITES]
    t_cols = [f"t_{s}" for s in TEMP_SITES]
    frames = frames.sort_values("ts")
    minutes = (frames["interval_s"].fillna(60) / 60.0) if "interval_s" in frames else pd.Series(1.0, index=frames.index)
    total = frames[p_cols].sum(axis=1, min_count=1)
    worn_mask = total > WORN_TOTAL_KPA
    worn = frames[worn_mask]
    out: dict = {"worn_minutes": float(minutes[worn_mask].sum()), "steps": int(frames["steps"].fillna(0).sum())}
    if worn.empty:
        return out
    for s in PRESSURE_SITES:
        out[f"pk_{s}"] = float(worn[f"p_{s}"].quantile(0.95))
    for s in TEMP_SITES:
        out[f"t_{s}"] = float(worn[f"t_{s}"].median())
    means = worn[p_cols].mean()
    out["ff_share"] = float(means[[f"p_{s}" for s in FOREFOOT_SITES]].sum() / max(means.sum(), 1e-6))
    out["load_total"] = float(means.sum())
    out["tmean"] = float(np.nanmean([out[f"t_{s}"] for s in TEMP_SITES]))
    out["rh"] = float(worn["humidity"].mean()) if "humidity" in worn else np.nan
    standing = (worn[p_cols].max(axis=1) > STANDING_LOAD_KPA) & (worn["steps"].fillna(0) == 0)
    out["sustained"] = _longest_true_run(standing.to_numpy(), minutes[worn_mask].to_numpy())
    _ = t_cols
    return out


def daily_features(frames: pd.DataFrame) -> dict:
    """Features for ONE patient-day. `frames` holds both shoes' minute frames for that day."""
    shoes = {f: _shoe_stats(frames[frames["shoe"] == f]) for f in ("L", "R")}
    L, R = shoes["L"], shoes["R"]
    feat: dict = {c: np.nan for c in FEATURE_COLS}

    for s in TEMP_SITES:
        if f"t_{s}" in L and f"t_{s}" in R:
            feat[f"dt_{s}"] = L[f"t_{s}"] - R[f"t_{s}"]
    dts = [abs(feat[c]) for c in DT_FEATURES if not pd.isna(feat[c])]
    feat[ABS_DT_MAX] = max(dts) if dts else np.nan

    for f, st in shoes.items():
        feat[f"tmean_{f}"] = st.get("tmean", np.nan)
        feat[f"ff_share_{f}"] = st.get("ff_share", np.nan)
        feat[f"rh_{f}"] = st.get("rh", np.nan)
        for s in PRESSURE_SITES:
            feat[f"pk_{f}_{s}"] = st.get(f"pk_{s}", np.nan)

    if "load_total" in L and "load_total" in R:
        feat[PRESS_ASYM] = abs(L["load_total"] - R["load_total"]) / max((L["load_total"] + R["load_total"]) / 2, 1e-6)
    feat[STEPS] = (L["steps"] + R["steps"]) / 2
    feat[WEAR] = (L["worn_minutes"] + R["worn_minutes"]) / 2
    feat[SUSTAINED] = max(L.get("sustained", 0), R.get("sustained", 0))
    return {k: (None if pd.isna(v) else round(float(v), 4)) for k, v in feat.items()}


def frames_to_daily(frames: pd.DataFrame) -> pd.DataFrame:
    """Many patients, many days of frames -> one feature row per (patient_id, day)."""
    frames = frames.copy()
    frames["ts"] = pd.to_datetime(frames["ts"])
    frames["day"] = frames["ts"].dt.date
    rows = []
    for (pid, day), g in frames.groupby(["patient_id", "day"], sort=True):
        row = {"patient_id": pid, "day": day, **daily_features(g)}
        if "source" in g:
            row["live_fraction"] = round(float((g["source"] == "live").mean()), 3)
        rows.append(row)
    return pd.DataFrame(rows)


def summary_fields(feat: dict) -> dict:
    """Headline numbers for the daily summary row and the UI."""
    out = {"max_abs_delta_t": feat.get(ABS_DT_MAX), "hottest_site": None, "hottest_foot": None,
           "peak_pressure_kpa": None, "peak_pressure_site": None, "peak_pressure_foot": None}
    best = None
    for s in TEMP_SITES:
        v = feat.get(f"dt_{s}")
        if v is not None and (best is None or abs(v) > abs(best[1])):
            best = (s, v)
    if best:
        out["hottest_site"], out["hottest_foot"] = best[0], ("L" if best[1] > 0 else "R")
    peak = None
    for f in ("L", "R"):
        for s in PRESSURE_SITES:
            v = feat.get(f"pk_{f}_{s}")
            if v is not None and (peak is None or v > peak[2]):
                peak = (f, s, v)
    if peak:
        out["peak_pressure_foot"], out["peak_pressure_site"], out["peak_pressure_kpa"] = peak
    return out
