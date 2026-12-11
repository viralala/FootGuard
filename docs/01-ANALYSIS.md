# 01 · Project analysis

Sources read: `Save My Foot app — PRD.md` (the PRD), the *FootGuard 360 AI* build prompt, and the 7 photos in `Parts Available/` (Symbiosis material requisitions + SSETC hackathon resource sheets).

## What we are building (one sentence)

A diabetic-foot **monitoring and escalation** system: a sensor insole pair + a patient app (EN/HI, voice) + a doctor dashboard + a Python ML backend that learns each patient's personal baseline and flags changes for a clinician. It screens and escalates. It never diagnoses or changes doses.

## Deliverables

| # | Deliverable | Mode | Status |
|---|---|---|---|
| 1 | **Backend + ML** (FastAPI, scikit-learn, XGBoost, Isolation Forest) | Real code, real training and inference, on synthetic data | Built in this pass (`backend/`) |
| 2 | **Patient app** (mobile-first) | Fully functional, demo mode, synthetic data, LIVE/SIMULATED tags | Waiting on design language (`apps/patient-app/`) |
| 3 | **Doctor dashboard** (web) | Fully functional, demo mode | Waiting on design language (`apps/doctor-dashboard/`) |
| 4 | **Marketing website** | Research, market, business model, features, roadmap, visuals | Waiting on design language (`apps/website/`) |
| 5 | **Firmware** for the insole | ESP32 BLE (target) + Arduino Uno USB-serial (fallback) | Skeleton + protocol (`firmware/`) |
| 6 | **Video** | Later | Placeholder (`video/`) |

## How the two specs merge

The PRD (*Save My Foot*) and the prompt (*FootGuard 360 AI*) describe the same product. Where they differ:

| Topic | PRD | Prompt | Decision |
|---|---|---|---|
| Name | Save My Foot app, SoleSense shoe | FootGuard 360 AI | Brand name kept in one config value (`APP_NAME`). **You need to pick one** (see open questions) |
| Sensors per shoe | 6 pressure, 3 temperature, IMU | FSR pressure, temperature, **humidity**, IMU | Union: 6 FSR + 3 temp + 1 humidity + IMU per shoe |
| Intelligence | Fixed rules (ΔT > 2.2 °C ×2 days, etc.) | Real ML: Isolation Forest, RF, XGBoost, personal baselines | **Both.** Rules are the clinical safety floor; ML adds personal-baseline anomaly detection on top. Rules always win |
| Mobile stack | React Native/Expo or **PWA for the hackathon** | Flutter | Recommend a React PWA (see architecture). Your call before UI work starts |
| Backend | Supabase | Python FastAPI + Postgres/Supabase | FastAPI (ML needs Python). SQLite for demo, same code on Postgres/Supabase via `DATABASE_URL` |
| Extras only in PRD | Glucose first-question, touch test, therapy timers, appointments, chat with AI/human lanes, tutorials | — | Kept: they are in the hackathon release plan |
| Extras only in prompt | CSV/Excel upload, training UI, model metrics, data quality | — | Kept: core of the ML story |

## Feature map for the hackathon demo

From PRD "Hackathon demo" row + prompt section 12, all on synthetic data:

**Patient app:** login → glucose first-question → home checklist + progress ring → shoe screen (L/R heat-map, ΔT, humidity, steps, wear, battery, LIVE/SIMULATED tag) → daily check-in (5 symptom questions) → personalised recommendations with "why" and read-aloud → touch test (Ipswich) → therapy timer → chat (AI lane + human lane, red-flag bypass) → history/trends → EN/HI toggle.

**Doctor dashboard:** login → risk-sorted patient list (IWGDF 0–3) → patient detail (heat-maps, ΔT trend vs personal baseline, ML explanation, symptoms, adherence) → alerts inbox (ack/close) → care-plan editor → notes/follow-up instructions → **ML lab** (upload CSV/Excel → data-quality report → train → metrics → predict).

**Backend:** auth (patient/doctor roles), rules engine, ML pipeline, recommendation engine (EN/HI), auto-referral booking, mock IVR, chat red-flag router, demo controls (reset, play scenario).

## The ML story we can tell honestly

- Synthetic data has **no real clinical outcomes**. So the default model is **anomaly detection** (Isolation Forest on features normalised against each patient's own baseline), exactly as the prompt asks.
- RF and XGBoost run **only when an uploaded dataset has a label column**. The synthetic generator emits a `scenario_label` so the supervised path can be demonstrated, and the UI must say those labels are simulated.
- Train/test split is **by patient** (`GroupShuffleSplit` / `GroupKFold`), so no patient appears in both. This answers the "data leakage" requirement directly.
- Every prediction ships with an explanation: which feature moved, by how much vs that patient's usual, plus the clinical rule hits.
- Never claim accuracy as clinical validity. Metrics are shown as "on simulated data".

## Hardware reality check (from the photos)

| Need | Sheet status | Impact |
|---|---|---|
| ESP32-WROOM-32 DevKit | **Unavailable (Exam)** | BLE path at risk. Bring your own ESP32 or fall back to Arduino Uno over USB (Web Serial) |
| Arduino Uno R3 | Available (20) | Fallback controller. No BLE, so stream over USB serial to a laptop/phone (OTG) |
| Raspberry Pi | Available | Could act as a BLE/serial gateway that POSTs to the backend |
| DHT22 | Available (10) | Gives shoe-interior **humidity + temperature**. Too slow/bulky for 3 skin sites per foot |
| FSR pressure sensors | **Not on any list** | Need to source (FSR402/406) or build velostat sensors. Otherwise pressure stays SIMULATED |
| Skin temperature sensors (DS18B20 / NTC) | **Not on any list** | Need to source. Otherwise skin temp stays SIMULATED (DHT22 only gives in-shoe air temp) |
| IMU (MPU6050) | Not on any list | Steps can be simulated, or come from the phone's own pedometer |
| HX711 + load cell, BMP280, piezo | Not Available | Not needed |
| 128 Hz tuning fork, digital thermometer | Requested in medical requisition | Good props for the clinic-confirmation part of the demo |

**Practical plan:** wire 1 shoe with whatever arrives (DHT22 at minimum) and show those readings tagged **LIVE**, everything else **SIMULATED**. The backend and app already handle mixed live/simulated data per reading.

## Risks

1. ESP32 unavailable → mitigated by transport-agnostic ingestion (BLE, Web Serial, HTTP).
2. Scope is large for 24–48 h → backend done first, frontends share one API, demo controls let you replay scenarios on stage.
3. Medical claims → safety copy is built into the API responses, not left to the UI.
4. Hindi quality → all strings in `shared/i18n/*.json`; needs a native-speaker review before the demo.
