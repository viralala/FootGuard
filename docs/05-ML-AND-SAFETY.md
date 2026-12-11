# 05 · How the ML works (and what it does not claim)

Written so it can be lifted into the website and the pitch.

## Pipeline

1. **Frames → daily features** (`ml/features.py`). 27 per patient-day: ΔT (L−R) at hallux, forefoot and heel; largest |ΔT|; mean foot temperatures; 95th-percentile peak pressure at 6 sites × 2 feet; forefoot load share per foot; L/R pressure imbalance; steps; wear time; longest standing-load stretch; in-shoe humidity per foot. Out-of-range sensor values are removed before features are built.
2. **Personal baseline** (`ml/baseline.py`). For each day, the median and robust spread (MAD) of the same patient's previous 28 days (minimum 7). Each feature becomes a personal z-score. Only past days are used, so there is no look-ahead.
3. **Group deviation features.** The largest |z| within temperature, pressure, activity and humidity, plus the mean |z|. Without these, one big change (e.g. steps at +10 SD) gets diluted across 27 inputs. Adding them moved a clear one-day change from the 94th percentile to flagged.
4. **Isolation Forest** (default, no labels). Trained across many patients on personal z-scores, so "unusual for you" transfers between people. Output: anomaly score, its percentile among training days, and a flag.
5. **Random Forest / XGBoost** (only if the dataset has a binary label). Same inputs. Class balancing, held-out patients, plus GroupKFold ROC-AUC.
6. **Explanation.** The features at |z| ≥ 2, with today's value next to the patient's usual value, grouped by sensor type. Example: "Forefoot temperature difference 3.31 °C, usual 0.31 °C, z = 8.6".
7. **Merge with rules and symptoms** (`services/assessment.py`). PRD clinical rules + ML + check-in → one status and template recommendations.

## Leakage controls

- Train/test split by **patient** (`GroupShuffleSplit`), plus `GroupKFold` cross-validation for classifiers. A test enforces that no patient is on both sides.
- Baselines use only days **before** the day being scored.
- On seed, the model is trained on days older than 14 days; the last 14 days are scored as unseen data.

## Current numbers (simulated data, 16 patients × 60 days)

Isolation Forest, 4 held-out patients: ROC-AUC ≈ 0.96 and PR-AUC ≈ 0.81 against the simulated change days. Exact values are printed by `scripts/seed_demo.py` and shown in the ML lab.

**Say this on stage:** these numbers show the pipeline finds the changes we simulated. They are not clinical accuracy, and the app never claims they are.

## Safety rules enforced in code (not left to the UI)

| Rule | Where |
|---|---|
| Red-flag symptoms (wound, discharge, fever, redness + fever) → `urgent`, whatever the sensors say | `services/rules.py` |
| Clinical rules always fire; ML can add findings but can never silence a rule | `services/assessment.py` |
| "No change" always carries "this does not mean your feet are healthy" | `shared/content/recommendations.json` + test |
| Recommendations come only from the approved content file; no generated medical text | `services/recommendations.py` |
| Chat: red-flag words skip the AI lane, raise an urgent alert and show 112 + clinic | `services/chat.py` (whole-word matching, tested) |
| AI lane answers only from the approved knowledge base; dose questions are handed to a human | `shared/content/knowledge_base.json` |
| Missing/faulty sensor data → `insufficient_data`, never "fine" | `services/summary.py`, `rules.py` |
| Days with < 2 h wear are not scored by ML (a data gap is not a pattern change) | `services/assessment.py` |
| Massage / leg-raise timers are off unless the doctor enables them | `CarePlan`, `/api/me/tasks` |
| Doctor sees only their own patients | `security.doctor_patient` + test |
| Every reading is tagged live or simulated; every response says demo mode | `InsoleReading.source`, `data_mode()` |
