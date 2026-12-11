"""Training. Every split is BY PATIENT, so no person appears in both train and test.

* Isolation Forest (default, no labels needed): learns what "a usual day relative to your own
  baseline" looks like across many patients, then flags days that are unusual for that patient.
* Random Forest / XGBoost (only when the dataset has a binary label): supervised classifiers on
  the same personal-baseline features. On synthetic data the label is a simulated scenario flag.
"""

from __future__ import annotations

import numpy as np
import pandas as pd
from sklearn.ensemble import IsolationForest, RandomForestClassifier
from sklearn.metrics import (accuracy_score, average_precision_score, confusion_matrix, f1_score,
                             precision_score, recall_score, roc_auc_score)
from sklearn.model_selection import GroupKFold, GroupShuffleSplit
from xgboost import XGBClassifier

from .baseline import MIN_DAYS, MODEL_COLS, WINDOW_DAYS, Z_COLS, rolling_personal_z, with_aggregates
from .features import FEATURE_COLS, FEATURE_GROUPS, FRIENDLY

RANDOM_STATE = 42
CONTAMINATION = 0.06


def _group_split(df: pd.DataFrame, test_size: float = 0.25) -> tuple[np.ndarray, np.ndarray]:
    groups = df["patient_id"].astype(str).to_numpy()
    if len(np.unique(groups)) < 2:
        raise ValueError("Need at least 2 patients to make a patient-separated test set")
    gss = GroupShuffleSplit(n_splits=1, test_size=test_size, random_state=RANDOM_STATE)
    tr, te = next(gss.split(df, groups=groups))
    return tr, te


def _binary_metrics(y_true, y_pred, y_score) -> dict:
    m = {
        "accuracy": accuracy_score(y_true, y_pred),
        "precision": precision_score(y_true, y_pred, zero_division=0),
        "recall": recall_score(y_true, y_pred, zero_division=0),
        "f1": f1_score(y_true, y_pred, zero_division=0),
        "confusion_matrix": confusion_matrix(y_true, y_pred, labels=[0, 1]).tolist(),
        "positives_in_test": int(np.sum(y_true)),
        "n_test": int(len(y_true)),
    }
    if len(np.unique(y_true)) == 2:
        m["roc_auc"] = roc_auc_score(y_true, y_score)
        m["pr_auc"] = average_precision_score(y_true, y_score)
    return {k: (round(float(v), 4) if isinstance(v, (float, np.floating)) else v) for k, v in m.items()}


def build_training_frame(daily: pd.DataFrame) -> pd.DataFrame:
    z = rolling_personal_z(daily)
    if z.empty:
        raise ValueError(f"No patient has {MIN_DAYS}+ days of history, so no personal baseline can be built")
    return with_aggregates(z)


def train_isolation_forest(daily: pd.DataFrame) -> tuple[dict, dict, dict]:
    """Returns (bundle, metrics, params)."""
    z = build_training_frame(daily)
    X = z[MODEL_COLS].to_numpy()
    tr, te = _group_split(z)
    params = {"n_estimators": 300, "contamination": CONTAMINATION, "random_state": RANDOM_STATE,
              "baseline_window_days": WINDOW_DAYS, "baseline_min_days": MIN_DAYS}
    model = IsolationForest(n_estimators=300, contamination=CONTAMINATION, random_state=RANDOM_STATE)
    model.fit(X[tr])

    test_scores = -model.score_samples(X[te])  # higher = more unusual
    test_pred = (model.predict(X[te]) == -1).astype(int)
    metrics: dict = {
        "split": "GroupShuffleSplit by patient (25% of patients held out)",
        "train_patients": int(z.iloc[tr]["patient_id"].nunique()), "test_patients": int(z.iloc[te]["patient_id"].nunique()),
        "train_rows": int(len(tr)), "test_rows": int(len(te)),
        "test_anomaly_rate": round(float(test_pred.mean()), 4),
    }
    if "label" in z.columns and z.iloc[te]["label"].notna().any():
        y = z.iloc[te]["label"].fillna(0).astype(int).to_numpy()
        metrics["vs_labels"] = _binary_metrics(y, test_pred, test_scores)
        metrics["vs_labels"]["note"] = "Isolation Forest never sees labels; this only checks how well 'unusual' matches the labelled change days."

    # Deploy a model fitted on all patients; keep the training score distribution for percentiles.
    final = IsolationForest(n_estimators=300, contamination=CONTAMINATION, random_state=RANDOM_STATE).fit(X)
    train_scores = -final.score_samples(X)
    bundle = {
        "model": final, "kind": "isolation_forest", "feature_cols": FEATURE_COLS, "model_cols": MODEL_COLS,
        "score_quantiles": np.quantile(train_scores, np.linspace(0, 1, 101)).tolist(),
        "threshold": float(-final.offset_),
        "feature_groups": FEATURE_GROUPS, "friendly": FRIENDLY,
    }
    return bundle, metrics, params


def train_classifier(daily: pd.DataFrame, kind: str) -> tuple[dict, dict, dict]:
    if "label" not in daily.columns or daily["label"].dropna().nunique() != 2:
        raise ValueError("Supervised training needs a binary label column (label / outcome / target / ulcer). "
                         "Without outcome labels use Isolation Forest (anomaly detection).")
    z = build_training_frame(daily)
    z = z[z["label"].notna()].reset_index(drop=True)
    X, y = z[MODEL_COLS].to_numpy(), z["label"].astype(int).to_numpy()
    groups = z["patient_id"].astype(str).to_numpy()
    tr, te = _group_split(z)
    pos = max(int(y[tr].sum()), 1)
    neg = max(int(len(tr) - y[tr].sum()), 1)

    def make():
        if kind == "random_forest":
            return RandomForestClassifier(n_estimators=300, max_depth=8, min_samples_leaf=3,
                                          class_weight="balanced", random_state=RANDOM_STATE, n_jobs=-1)
        if kind == "xgboost":
            return XGBClassifier(n_estimators=300, max_depth=4, learning_rate=0.05, subsample=0.9,
                                 colsample_bytree=0.8, scale_pos_weight=neg / pos, eval_metric="logloss",
                                 random_state=RANDOM_STATE, n_jobs=2)
        raise ValueError(f"Unknown model kind: {kind}")

    model = make().fit(X[tr], y[tr])
    proba = model.predict_proba(X[te])[:, 1]
    metrics: dict = {
        "split": "GroupShuffleSplit by patient (25% of patients held out)",
        "train_patients": int(len(np.unique(groups[tr]))), "test_patients": int(len(np.unique(groups[te]))),
        "train_rows": int(len(tr)), "test_rows": int(len(te)),
        "test": _binary_metrics(y[te], (proba >= 0.5).astype(int), proba),
    }

    n_groups = len(np.unique(groups))
    if n_groups >= 4:
        cv_auc = []
        for ftr, fte in GroupKFold(n_splits=min(5, n_groups)).split(X, y, groups):
            if len(np.unique(y[fte])) < 2 or len(np.unique(y[ftr])) < 2:
                continue
            m = make().fit(X[ftr], y[ftr])
            cv_auc.append(roc_auc_score(y[fte], m.predict_proba(X[fte])[:, 1]))
        if cv_auc:
            metrics["group_kfold_roc_auc"] = {"mean": round(float(np.mean(cv_auc)), 4), "std": round(float(np.std(cv_auc)), 4),
                                              "folds": len(cv_auc)}

    importances = getattr(model, "feature_importances_", None)
    if importances is not None:
        order = np.argsort(importances)[::-1][:10]
        names = [c.removeprefix("z_") for c in MODEL_COLS]
        metrics["top_features"] = [{"feature": names[i], "label": FRIENDLY.get(names[i], names[i]),
                                    "importance": round(float(importances[i]), 4)} for i in order]

    final = make().fit(X, y)
    bundle = {"model": final, "kind": kind, "feature_cols": FEATURE_COLS, "model_cols": MODEL_COLS,
              "feature_groups": FEATURE_GROUPS, "friendly": FRIENDLY}
    params = {"kind": kind, "baseline_window_days": WINDOW_DAYS, "baseline_min_days": MIN_DAYS,
              "class_balance": {"pos": int(y.sum()), "neg": int(len(y) - y.sum())}}
    return bundle, metrics, params
