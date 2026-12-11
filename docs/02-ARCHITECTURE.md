# 02 · Architecture

```
 ┌──────────────┐  BLE (ESP32)        ┌──────────────────┐
 │ Insole pair  │ ──────────────────▶ │  Patient app     │──┐
 │ 6 FSR, 3 T,  │  USB serial (Uno)   │  (PWA, EN/HI)    │  │  HTTPS / JSON
 │ 1 RH, IMU    │ ──────────────────▶ │  Web BT / Serial │  │
 └──────────────┘                     └──────────────────┘  ▼
        │  HTTP POST (Pi / ESP32 Wi-Fi gateway)      ┌─────────────────────────────┐
        └──────────────────────────────────────────▶ │ FastAPI backend             │
                                                     │  auth · rules · ML · recs   │
 ┌──────────────────┐   HTTPS / JSON                 │  chat router · IVR (mock)   │
 │ Doctor dashboard │ ─────────────────────────────▶ │  simulator · demo controls  │
 └──────────────────┘                                └──────────────┬──────────────┘
 ┌──────────────────┐  static, no backend needed                    │ SQLAlchemy
 │ Marketing site   │                                   SQLite (demo) / Postgres (Supabase)
 └──────────────────┘                                   models/ (joblib + JSON metadata)
```

## Repository layout

```
SSETC Hackthon/
├── README.md                 how to run everything
├── docs/                     analysis, architecture, API, BLE protocol, safety, open questions
├── backend/                  FastAPI + ML (Python 3.12)
│   ├── app/
│   │   ├── main.py           FastAPI app, routers, CORS, startup seed
│   │   ├── config.py         settings from env (.env)
│   │   ├── db.py, models.py  SQLAlchemy tables
│   │   ├── schemas.py        Pydantic request/response models
│   │   ├── security.py       password hashing, JWT, role guards
│   │   ├── sensors.py        sensor layout (sites, ranges) — single source of truth
│   │   ├── routers/          auth, patient, readings, doctor, ml, chat, ivr, demo
│   │   ├── services/         rules, daily summary, recommendations, chat, ivr, content
│   │   ├── ml/               preprocess, features, baseline, train, predict, registry
│   │   └── simulator/        synthetic patients + live stream
│   ├── scripts/              seed_demo.py, export_sample_data.py
│   ├── tests/
│   └── requirements.txt
├── apps/
│   ├── patient-app/          (waiting for design language)
│   ├── doctor-dashboard/     (waiting for design language)
│   └── website/              (waiting for design language)
├── shared/
│   ├── i18n/                 en.json, hi.json — every user-facing string
│   └── content/              clinician-approved content library (recommendations, tutorials, red flags)
├── firmware/
│   ├── esp32-insole/         BLE GATT firmware (target)
│   └── arduino-uno-insole/   USB-serial firmware (fallback, parts on hand)
├── data/sample/              exported synthetic CSVs for the ML upload demo
├── video/                    later
└── Parts Available/          hardware photos (as given)
```

## Recommended frontend stack (decide before UI work)

| Part | Recommendation | Why |
|---|---|---|
| Patient app | **React + Vite + TypeScript PWA**, mobile-first, installable | Runs on any phone with no install; Web Bluetooth (ESP32) and Web Serial (Arduino Uno) both work in Chrome; easy to screen-record for the video; shares code and types with the dashboard |
| Doctor dashboard | React + Vite + TypeScript | Same toolchain and API client as the patient app |
| Website | Next.js (static export) or Astro | Marketing pages, SEO, rich visuals, deploys to Vercel |
| Charts / heat-map | Recharts or visx + custom SVG foot | Foot heat-map is a custom SVG either way |
| i18n | i18next reading `shared/i18n/*.json` | Hindi/English without code changes |
| Voice | Web Speech API (`speechSynthesis`, `hi-IN` / `en-IN`) | Free, offline-capable on Android Chrome |

The prompt names Flutter. It works too, but costs a second language, loses Web Serial (the Uno fallback), and slows the shared-code path. The backend does not care: it is plain JSON over HTTP.

## Data flow for one reading

1. Insole (or simulator) produces a frame: `{shoe, ts, p[6] kPa, t[3] °C, rh %, steps, battery, source: live|simulated}`.
2. `POST /api/readings/batch` stores frames in `insole_readings` (source flag kept per row).
3. `services/summary.py` rolls frames into `daily_foot_summary` (ΔT per site, peak pressure per site, forefoot load share, humidity, steps, wear minutes).
4. `services/rules.py` checks the PRD alert rules → `alerts` (+ auto-booked appointment for hot spot / failed touch test).
5. `ml/predict.py` scores the day against the patient's personal baseline with the active Isolation Forest → anomaly score + top contributing features.
6. `services/recommendations.py` merges rules + ML + check-in symptoms + care plan → a monitoring status and bilingual recommendations with "why".
7. Patient app shows status/recs; doctor dashboard shows the same plus the raw explanation.

## Monitoring status (what the UI shows)

| Status | When | Never says |
|---|---|---|
| `urgent` | Red-flag symptom reported (wound, discharge, spreading redness, fever, black/blue toe) or glucose < 70 / > 300 | — |
| `review` | A clinical rule fired (hot spot ΔT > 2.2 °C × 2 days, touch test failed, high pressure) or ML anomaly persisted ≥ 2 days | — |
| `watch` | Single-day anomaly or single-day ΔT breach | — |
| `no_change` | No change vs the patient's usual pattern | "healthy", "safe", "normal foot" |
| `insufficient_data` | Low wear time, no sync, missing sensors | — |

Red flags override everything, regardless of sensor values.
