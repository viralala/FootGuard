<div align="center">

<img src="docs/assets/banner.svg" alt="FootGuard 360 AI: catch it before it opens" width="100%">

# 🦶 FootGuard 360 AI · Save My Foot

**Diabetic-foot monitoring built for the SSETC / Symbiosis hackathon**

![Python](https://img.shields.io/badge/Python-3.12-3776AB?style=for-the-badge&logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-009688?style=for-the-badge&logo=fastapi&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![scikit-learn](https://img.shields.io/badge/scikit--learn-F7931E?style=for-the-badge&logo=scikitlearn&logoColor=white)
![Vite](https://img.shields.io/badge/Vite-646CFF?style=for-the-badge&logo=vite&logoColor=white)
![ESP32](https://img.shields.io/badge/ESP32%20%2F%20Arduino-00979D?style=for-the-badge&logo=arduino&logoColor=white)

[🎬 Demo](#-see-it-in-action) · [✨ Features](#-features) · [🏗️ Architecture](#️-architecture) · [🧠 AI](#-how-the-ai-works) · [🔌 Hardware](#-hardware) · [🚀 Quick start](#-quick-start) · [📚 Docs](#-docs)

</div>

---

> [!IMPORTANT]
> **Concept demo.** FootGuard screens and escalates; it **does not diagnose** and is not a medical device. All data is synthetic unless a real insole is connected, and every reading is tagged `live` or `simulated`.

## 💡 The idea

A person with diabetes may not feel a hot spot or a pressure point on their foot. FootGuard watches for it:

| 👟 Sense | 🧠 Compare | 🚨 Escalate |
|:---:|:---:|:---:|
| A smart insole pair reads pressure, temperature, humidity and steps | The backend learns **each patient's own baseline** | Changes are flagged to the patient and their care team |

## 🎬 See it in action

<div align="center">

<img src="docs/assets/hardware-demo.gif" alt="Animated demo: insole swap, pressure switch, vibration check, family and doctor alerts" width="90%">

▶️ [Watch the full demo video](apps/website/public/media/hardware-demo.mp4)

</div>

## 📸 Screenshots

<div align="center">

### 📱 Patient app and 🩺 doctor portal

<table>
<tr>
<td width="26%" align="center"><img src="docs/assets/app-patient.png" alt="Patient home screen showing today's status"><br><sub><b>Patient home</b></sub></td>
<td width="74%" align="center"><img src="docs/assets/app-doctor.png" alt="Doctor portal listing patients by risk"><br><sub><b>Doctor portal: patients by risk</b></sub></td>
</tr>
</table>

### 🌐 Website and 👋 welcome screen

<table>
<tr>
<td width="50%" align="center"><img src="docs/assets/website-home.png" alt="Marketing website home page"><br><sub><b>Marketing site</b></sub></td>
<td width="50%" align="center"><img src="docs/assets/app-welcome.png" alt="App welcome screen with demo accounts"><br><sub><b>One-tap demo accounts</b></sub></td>
</tr>
</table>

<sub>All names and readings shown are synthetic.</sub>

</div>

## ✨ Features

<table>
<tr>
<td width="50%" valign="top">

### 🙋 For patients
- 🚦 A plain-language status for today, with the reason
- 🗣️ English, हिंदी and मराठी, with voice read-aloud
- 🗺️ Foot heat-map and trends
- ✅ Daily symptom check-in and touch test
- 💬 Chat that hands red flags to a human
- 📅 Appointments and call-back

</td>
<td width="50%" valign="top">

### 👩‍⚕️ For the care team
- 📋 Patients sorted by risk
- 🔔 Alert inbox and call list
- 🎯 Per-patient care plan and thresholds
- 🔬 ML lab: upload, train, activate models
- 🎛️ Demo controls to inject a hot spot live
- ☎️ IVR call flow (mock)

</td>
</tr>
</table>

### 📷 FootGuard Lite (Android)

A second, offline app with no login and no server. It takes a photo of the foot, checks that it is usable (light, skin, sharpness), scores it **on the phone** with a MobileNetV2 model through OpenCV DNN, asks about pain, fever and pus, and builds a report to share.

## 🏗️ Architecture

```mermaid
flowchart LR
    subgraph SHOE["👟 Smart insole pair"]
        S["6 pressure · 3 temperature<br/>humidity · steps"]
    end

    subgraph CLIENTS["📱 Clients"]
        P["Patient app<br/>Flutter"]
        D["Doctor portal<br/>Flutter, wide layout"]
        W["Website<br/>Vite"]
    end

    subgraph API["⚙️ FastAPI backend"]
        direction TB
        A["Auth and role guards"]
        R["Clinical rules"]
        M["Personal-baseline ML"]
        C["Recommendations · Chat · IVR"]
        SIM["Simulator and demo controls"]
    end

    DB[("🗄️ SQLAlchemy<br/>SQLite demo / Postgres")]
    MODELS[("🧠 Model registry<br/>joblib + JSON")]

    S -- "BLE (ESP32) / USB serial (Uno)" --> P
    S -. "gateway: serial_bridge.py" .-> API
    P <-- "HTTP / JSON" --> API
    D <-- "HTTP / JSON" --> API
    API --> DB
    M --> MODELS

    classDef accent fill:#1d4ed8,stroke:#8aa6ff,color:#fff
    classDef store fill:#3f2150,stroke:#b58ad6,color:#fff
    class S,P,D,W accent
    class DB,MODELS store
```

### 🔄 One reading, end to end

```mermaid
sequenceDiagram
    autonumber
    participant I as 👟 Insole
    participant P as 📱 Patient app
    participant B as ⚙️ Backend
    participant K as 🧠 Rules + ML
    participant Dr as 🩺 Doctor

    I->>P: Sensor frame
    P->>B: POST /api/readings/batch
    B->>B: Roll frames into a daily summary
    B->>K: Check rules, score against own baseline
    K-->>B: Status and explanation
    B-->>P: Bilingual recommendations with "why"
    B-->>Dr: Alert and risk-sorted list
```

## 🚦 How a status is decided

```mermaid
flowchart TD
    A["Today's data and check-in"] --> B{"Red-flag symptom<br/>or dangerous glucose?"}
    B -- yes --> U["🔴 urgent"]
    B -- no --> C{"Enough sensor data?"}
    C -- no --> N["⚪ insufficient_data"]
    C -- yes --> D{"Clinical rule fired, or<br/>anomaly for 2+ days?"}
    D -- yes --> R["🟠 review"]
    D -- no --> E{"Single-day change?"}
    E -- yes --> Wt["🟡 watch"]
    E -- no --> Ok["🟢 no_change"]
```

This is a simplified view; the full table is in [docs/02-ARCHITECTURE.md](docs/02-ARCHITECTURE.md). `no_change` means no change from that patient's usual pattern. It never means "healthy".

## 🧠 How the AI works

```mermaid
flowchart LR
    F["Sensor frames"] --> D["27 daily<br/>features"]
    D --> Z["Personal z-scores<br/>previous 28 days"]
    Z --> IF["Isolation Forest"]
    IF --> X["Explanation<br/>today vs usual"]
    X --> MG["Merge with rules<br/>and symptoms"]
```

- 🙍 **Your own normal.** Each day is compared with the same patient's past days only, so there is no look-ahead.
- 🌲 **No labels needed.** Isolation Forest is the default; Random Forest and XGBoost are available when a dataset has labels.
- 🔒 **Rules cannot be silenced.** ML can add findings but never overrides a clinical rule.
- 📏 **Honest numbers.** On *simulated* data (16 patients × 60 days, 4 held out): ROC-AUC ≈ 0.96, PR-AUC ≈ 0.81. This shows the pipeline finds the changes we simulated. It is **not** clinical accuracy.

More in [docs/05-ML-AND-SAFETY.md](docs/05-ML-AND-SAFETY.md).

## 🔌 Hardware

Every path produces the same JSON frame:

```json
{"shoe":"L","p":[210.4,288.0,250.1,170.2,95.0,330.7],"t":[30.1,31.0,null],"rh":63.1,"steps":3,"battery":82,"interval_s":2,"uptime_ms":51234}
```

| Path | Board | Link |
|:---:|---|---|
| 🅰️ Target | ESP32 | Bluetooth LE |
| 🅱️ Parts on hand | Arduino Uno | USB serial |
| 🅲 Gateway | Raspberry Pi | `firmware/serial_bridge.py` |
| 🅳 No hardware | Simulator | Built into the backend |

> The firmware is written but not yet flashed. Pin map, bill of materials and calibration: [docs/04-HARDWARE-AND-BLE.md](docs/04-HARDWARE-AND-BLE.md).

## 🚀 Quick start

### 1️⃣ Backend

First-time setup:

```powershell
cd backend
py -3.12 -m venv .venv
.\.venv\Scripts\python -m pip install -r requirements.txt
```

Run it:

```powershell
.\.venv\Scripts\python -m uvicorn app.main:app --reload --port 8000
```

On first start it builds the demo world (16 patients × 60 days, a trained model, alerts). Then open <http://localhost:8000/docs>.

### 2️⃣ Patient app and doctor portal

```powershell
cd apps/footguard_app
flutter run -d chrome
```

### 3️⃣ Website

```powershell
cd apps/website
npm install
npm run dev
```

### 4️⃣ Lite app (Android phone)

```powershell
cd apps/footguard_lite
flutter run
```

### 🔑 Demo logins (password `demo1234`)

| Role | Phone |
|---|---|
| 🩺 Doctor | `8000000001` |
| 🙋 Patients | `9000000001` to `9000000006` |

Each patient tells a different story; see [docs/03-API.md](docs/03-API.md).

### 🧪 Tests and data

Run these from `backend/`:

```powershell
.\.venv\Scripts\python -m pytest -q
```

```powershell
.\.venv\Scripts\python scripts\seed_demo.py --days 60
```

```powershell
.\.venv\Scripts\python scripts\export_sample_data.py
```

## 🗂️ Project structure

```text
FootGuard/
├── 📱 apps/
│   ├── footguard_app/    Flutter patient app + doctor portal
│   ├── footguard_lite/   Offline Android photo screening
│   └── website/          Vite marketing site
├── ⚙️ backend/           FastAPI, rules, ML, tests (23 passing)
├── 🔌 firmware/          ESP32 BLE, Arduino Uno, serial bridge
├── 🧠 ml_dfu/            Foot-photo model training
├── 🌍 shared/            Translations and clinician content
├── 📊 data/sample/       Simulated datasets
├── 🎬 video/             Hardware demo animation
├── 📊 pitch/             5 minute pitch deck and its builder
├── 📝 survey/            Foot-health survey
└── 📚 docs/              Design and analysis notes
```

## 🛡️ Safety first

- 🚨 Red-flag symptoms mean **urgent**, whatever the sensors say.
- 📖 Recommendations come only from an approved content file; no generated medical text.
- ❓ Missing or faulty sensor data shows as *insufficient data*, never as "fine".
- 👁️ Doctors see only their own patients.
- ✍️ Content and Hindi/Marathi text are drafts that still need clinician and native-speaker review.

## 📚 Docs

| # | Document | What is inside |
|:-:|---|---|
| 01 | [Analysis](docs/01-ANALYSIS.md) | Requirements, hardware reality check, risks |
| 02 | [Architecture](docs/02-ARCHITECTURE.md) | System diagram, data flow, statuses |
| 03 | [API](docs/03-API.md) | Every endpoint and demo account |
| 04 | [Hardware and BLE](docs/04-HARDWARE-AND-BLE.md) | Frame format, wiring paths, parts |
| 05 | [ML and safety](docs/05-ML-AND-SAFETY.md) | Pipeline, leakage controls, safety rules |
| 06 | [Open questions](docs/06-OPEN-QUESTIONS.md) | Decisions still needed |
| 07 | [Design brief](docs/07-DESIGN-BRIEF.md) | Look and feel |
| 08 | [Research](docs/08-RESEARCH.md) | Sources and confidence |

---

<div align="center">

### 🦶 Catch it before it opens

<sub>Built with ❤️ for the SSETC / Symbiosis hackathon · Concept demo, not a medical device</sub>

</div>
