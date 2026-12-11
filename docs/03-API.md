# 03 · API contract

Base URL `http://localhost:8000`. Interactive docs at **`/docs`** (Swagger) once the server runs.
Auth: `Authorization: Bearer <token>` from `/api/auth/login`. Every response from data routes
carries `demo_mode` + `ribbon`, and every HTTP response has an `X-Data-Mode` header.

## Demo logins (password `demo1234`, OTP `123456`)

| Who | Phone | Story |
|---|---|---|
| Dr. Priya Sharma | 8000000001 | Owns the 6 main personas + half the background patients |
| Dr. Anil Kapoor | 8000000002 | Owns the other background patients (shows access isolation) |
| Nurse Kavya (staff) | 8000000010 | Clinic call list, IVR |
| Admin | 8000000099 | Sees everything |
| Ramesh Patil | 9000000001 | **review**: left forefoot ΔT > 2.2 °C for 2 days + rising pressure; touch test 2/6 missed; auto-booked visit |
| Sunita Deshmukh | 9000000002 | **review**: pressure concentrating under right met3 |
| Arjun Mehta | 9000000003 | **no_change** (with "not a healthy verdict" disclaimer). Use for the live inject demo |
| Meena Kulkarni | 9000000004 | **insufficient_data**: stopped wearing shoes, no sugar logged → call list / IVR |
| Farhan Shaikh | 9000000005 | **watch**: big walking day + one-day heel warmth (ML-only finding) |
| Lakshmi Iyer | 9000000006 | **urgent**: sensors usual, but reported a wound with discharge |

`GET /api/demo/info` returns this list as JSON for a login-screen "demo accounts" picker.

## Patient app (`/api/me/*`, role patient)

| Method | Path | Purpose |
|---|---|---|
| POST | `/api/auth/register` | Sign-up with OTP, consent, clinic code (`DOC1`/`DOC2`) |
| POST | `/api/auth/login` | `{phone, password}` → token |
| GET | `/api/me/first-question` | `needs_glucose` → show the blood-report screen first |
| POST/GET | `/api/me/glucose` | Add (returns band + `urgent_card`) / list |
| GET | `/api/me/dashboard?lang=hi` | Everything for Home: status, recommendations, checklist, latest values, shoes |
| GET | `/api/me/foot` | Heat-map payload: both feet, 6 sites (x/y), pressure, temperature, ΔT, source tag |
| GET | `/api/me/trends?days=30` | Daily series for charts |
| GET | `/api/me/recommendations?lang=` | Status + bilingual recommendations + "why" + explanation |
| POST/GET | `/api/me/checkin`, `/api/me/checkin/today` | 5+2 symptom questions; red flags → `get_help_now` |
| POST | `/api/me/touch-test` | Ipswich 6 answers → LOPS suspected + auto visit |
| POST | `/api/me/tasks/{task}/done` | Checklist / therapy timers (blocked if the doctor switched them off) |
| GET | `/api/me/alerts`, `/api/me/appointments` | Lists |
| POST | `/api/me/appointments`, `/api/me/appointments/{id}/cancel`, `/api/me/callback` | Booking, "talk to a human now" |
| GET/POST | `/api/me/chat` | Two-lane chat; red-flag words bypass AI |
| PATCH | `/api/me/profile` | Language, caregiver, medicines |

## Shoe data

| Method | Path | Purpose |
|---|---|---|
| POST | `/api/readings/batch` | Patient app relays frames (BLE / Web Serial). `source: live|simulated` |
| POST | `/api/readings/device` | Gateway upload with `X-Device-Key` (Raspberry Pi / ESP32 Wi-Fi / serial_bridge.py) |
| GET | `/api/readings/latest` | Last frame per shoe + today's map |

Frame: `{shoe, ts?, p:[6 kPa], t:[3 °C|null], rh, steps, battery, interval_s}`. Order: see `backend/app/sensors.py`.

## Doctor dashboard (`/api/doctor/*`, role doctor/staff/admin)

| Method | Path | Purpose |
|---|---|---|
| GET | `/api/doctor/patients` | Risk-sorted list + counts per status |
| GET | `/api/doctor/patients/{id}` | Full record: assessment, explanation, check-ins, touch tests, glucose, alerts, notes, IVR |
| GET | `/api/doctor/patients/{id}/trends`, `/foot`, `/baseline` | Charts, heat-map, today-vs-usual for every feature |
| PUT | `/api/doctor/patients/{id}/care-plan` | Targets, pressure limit, ΔT threshold, timers on/off, follow-up instructions |
| POST | `/api/doctor/patients/{id}/notes`, `/chat`, `/reassess` | Notes, human-lane reply, recompute |
| GET | `/api/doctor/alerts?status=open` | Alert inbox; `POST /alerts/{id}/ack`, `/close` |
| GET | `/api/doctor/call-list` | Staff/ASHA call list |
| GET/PATCH | `/api/doctor/appointments` | Schedule |

## ML lab (`/api/ml/*`, role doctor/admin)

| Method | Path | Purpose |
|---|---|---|
| GET | `/api/ml/sample-dataset?fmt=daily|raw` | Download simulated data as CSV |
| POST | `/api/ml/upload` (multipart `file`) | CSV/XLSX → cleaned daily features + data-quality report → `dataset_id` |
| POST | `/api/ml/train` | `{dataset_id or "seed", kind: isolation_forest|random_forest|xgboost}` → metrics |
| GET | `/api/ml/models`, `POST /api/ml/models/{id}/activate` | Registry |
| POST | `/api/ml/predict` | Latest day per patient vs their own baseline → flag + explanation |

## IVR + demo controls

| Method | Path | Purpose |
|---|---|---|
| GET | `/api/ivr/script?lang=hi` | Call script |
| POST | `/api/ivr/simulate` | Keypad answers → outcome, call list on "wound" or 2 no-answers |
| POST | `/api/demo/reset` | Rebuild the demo world (~35 s) |
| POST | `/api/demo/inject` | `{patient_id, kind: hotspot|forefoot_load|activity_spike|low_wear|clear, foot, site, magnitude, days}` |
| POST | `/api/demo/tick/{id}` | Bring today's simulated data up to now |
| GET | `/api/demo/live/{id}` | One fresh simulated frame pair for animating the shoe screen |
