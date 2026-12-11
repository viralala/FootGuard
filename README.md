# FootGuard 360 AI · Save My Foot

Diabetic-foot monitoring for the SSETC / Symbiosis hackathon: a sensor insole pair, a patient app (English/Hindi, voice), a doctor dashboard, and a Python backend. The backend learns each patient's own baseline and flags changes for a clinician. It screens and escalates; it does not diagnose.

> **Demo mode.** All data is synthetic unless a real insole is connected. Every response and every reading is tagged.

## What is here

| Folder | What | Status |
|---|---|---|
| `backend/` | FastAPI + SQLAlchemy + scikit-learn + XGBoost. Auth, clinical rules, personal-baseline ML, bilingual recommendations, chat router, IVR mock, demo controls | **Working, 23 tests passing** |
| `shared/` | `i18n/en.json`, `i18n/hi.json`; clinician content (recommendations, red flags, chat knowledge base) | Draft, needs clinician + Hindi review |
| `firmware/` | ESP32 BLE sketch, Arduino Uno serial sketch, `serial_bridge.py` | Written, not yet flashed |
| `apps/website/` | Vite multi-page marketing site | Ready to deploy on Vercel |
| `data/sample/` | Simulated datasets (CSV/XLSX) for the ML-lab upload demo | Generated |
| `docs/` | Analysis, architecture, API, hardware, ML & safety, open questions | |
| `video/` | Later | |

## Run the backend

```powershell
cd backend
.\.venv\Scripts\python -m uvicorn app.main:app --reload --port 8000
```

On first start it builds the demo world: 16 patients × 60 days, a trained model, alerts. That takes about 35 s. Then open http://localhost:8000/docs.

Fresh setup on another machine:

```powershell
cd backend
py -3.12 -m venv .venv
.\.venv\Scripts\python -m pip install -r requirements.txt
```

Useful commands:

```powershell
.\.venv\Scripts\python -m pytest -q
```

```powershell
.\.venv\Scripts\python scripts\seed_demo.py --days 60
```

```powershell
.\.venv\Scripts\python scripts\export_sample_data.py
```

Logins (password `demo1234`): doctor `8000000001`, patients `9000000001`–`9000000006`. The full table is in `docs/03-API.md`.

## Docs

1. `docs/01-ANALYSIS.md`: how the PRD and the build prompt merge, the hardware reality check, risks
2. `docs/02-ARCHITECTURE.md`: system diagram, repo layout, recommended frontend stack, monitoring statuses
3. `docs/03-API.md`: every endpoint, demo accounts
4. `docs/04-HARDWARE-AND-BLE.md`: frame format, BLE/serial paths, bill of materials vs the parts sheets
5. `docs/05-ML-AND-SAFETY.md`: the ML pipeline, leakage controls, current numbers, safety rules in code
6. `docs/06-OPEN-QUESTIONS.md`: decisions needed from the team
