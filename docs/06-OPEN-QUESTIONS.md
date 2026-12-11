# 06 · Open questions and decisions needed

## Needed before UI work

- [ ] **Design language + references** for the app, dashboard and website (you said these are coming).
- [ ] **Frontend stack.** Recommended: React + Vite + TypeScript PWA for app and dashboard, Next.js for the website (reasons in `02-ARCHITECTURE.md`). The prompt said Flutter. Pick one.
- [ ] **Brand name.** PRD says *Save My Foot* (app) + *SoleSense* (shoe); the prompt says *FootGuard 360 AI*. One name is set in `backend/app/config.py` (`app_name`) and nowhere else in the backend.

## Hardware

- [ ] Do you have your own ESP32s? (Sheet says unavailable.) If not, the live demo uses the Uno over USB.
- [ ] Can you get FSRs and DS18B20 probes? Without them, pressure and skin temperature stay simulated.

## From the PRD, still open (defaults used in code)

| Question | Default in code | Where to change |
|---|---|---|
| Exact sensor sites | hallux, met1, met3, met5, midfoot, heel; temperature at hallux, met1, heel | `backend/app/sensors.py` |
| Pressure alert limit | 450 kPa, 95th percentile of the day | Care plan per patient; `config.pressure_limit_kpa` |
| Sustained-load alert | 45 min of standing load without steps | `services/rules.py` |
| Wear target | 6 h/day; alert after 3 low days | Care plan; `config` |
| Sync / offline storage | ESP32 keeps 120 frames | `esp32-insole.ino` |
| Massage + leg-raise default | Off unless the doctor enables it (demo seed enables it for patients without past ulcer) | Care plan |
| Out-of-hours chat | Not modelled | — |
| Business model (free / clinic-paid / bundled) | Not decided; needed for the website | — |

## Content that needs clinician sign-off

`shared/content/recommendations.json`, `knowledge_base.json`, `red_flags.json` are marked **DRAFT**. Hindi strings in `shared/i18n/hi.json` and the content files need a native-speaker check.
