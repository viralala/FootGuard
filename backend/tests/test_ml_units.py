from datetime import date, timedelta

import numpy as np
import pandas as pd
import pytest

from app.ml.baseline import rolling_personal_z
from app.ml.features import FEATURE_COLS, frames_to_daily
from app.ml.preprocess import clean
from app.ml.train import _group_split, train_classifier, train_isolation_forest
from app.simulator.generator import Event, PERSONAS, background_personas, frames_for_day


def _frames(persona, days=20, events=None):
    rng = np.random.default_rng(0)
    rows = []
    for d in range(days, 0, -1):
        fr, label = frames_for_day(persona, date.today() - timedelta(days=d), d, rng, extra_events=events)
        rows += [{"patient_id": persona.key, "label": label, **f} for f in fr]
    return pd.DataFrame(rows)


def test_hotspot_shows_as_positive_left_minus_right():
    stable = next(p for p in PERSONAS if p.key == "arjun_stable")
    df = _frames(stable, days=3, events=[Event("hotspot", start_days_ago=3, end_days_ago=1, foot="L", site="met1", magnitude=3.0)])
    daily = frames_to_daily(df)
    assert (daily["dt_met1"] > 2.0).all()
    assert (daily["dt_heel"].abs() < 1.0).all()


def test_baseline_uses_only_past_days():
    stable = next(p for p in PERSONAS if p.key == "arjun_stable")
    daily = frames_to_daily(_frames(stable, days=12))
    z = rolling_personal_z(daily)
    assert len(z) == len(daily) - 7  # first 7 days only build the baseline
    assert set(z["day"]) <= set(daily["day"].iloc[7:])


def test_split_never_shares_a_patient():
    df = pd.DataFrame({"patient_id": np.repeat([f"p{i}" for i in range(8)], 10)})
    tr, te = _group_split(df)
    assert not set(df.iloc[tr]["patient_id"]) & set(df.iloc[te]["patient_id"])


def test_preprocess_raw_frames_flags_out_of_range_and_duplicates():
    persona = PERSONAS[0]  # Ramesh: has labelled change days in the last week
    raw = _frames(persona, days=9)
    raw = pd.concat([raw, raw.iloc[:5]])  # duplicates
    raw.loc[raw.index[10], "t_heel"] = 99.0  # impossible skin temperature
    raw = raw.rename(columns={"patient_id": "Patient ID", "ts": "Timestamp"})
    daily, report = clean(raw)
    assert report["format"] == "raw_frames"
    assert report["duplicates_removed"] >= 5
    assert report["out_of_range_values_removed"].get("t_heel", 0) >= 1
    assert report["label_column"] == "label"
    assert set(FEATURE_COLS) <= set(daily.columns)


def test_preprocess_requires_patient_ids():
    with pytest.raises(ValueError, match="patient_id"):
        clean(pd.DataFrame({"day": ["2026-01-01"], "steps": [100]}))


def test_models_train_on_synthetic_cohort():
    frames = pd.concat([_frames(p, days=25) for p in PERSONAS[:4] + background_personas(6)])
    daily, _ = clean(frames)
    _, m_if, _ = train_isolation_forest(daily)
    assert m_if["test_patients"] >= 1 and 0 <= m_if["test_anomaly_rate"] <= 0.5
    for kind in ("random_forest", "xgboost"):
        _, m, _ = train_classifier(daily, kind)
        assert "test" in m and m["train_patients"] > m["test_patients"] >= 1


def test_supervised_refuses_without_labels():
    frames = pd.concat([_frames(p, days=10) for p in PERSONAS[:3]]).drop(columns=["label"])
    daily, _ = clean(frames)
    with pytest.raises(ValueError, match="label"):
        train_classifier(daily, "random_forest")
