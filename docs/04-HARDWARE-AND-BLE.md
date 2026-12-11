# 04 · Hardware and the shoe link

## One frame format everywhere

Every path (ESP32 BLE, Arduino USB serial, Raspberry Pi gateway, simulator) produces the same JSON line:

```json
{"shoe":"L","p":[210.4,288.0,250.1,170.2,95.0,330.7],"t":[30.1,31.0,null],"rh":63.1,"steps":3,"battery":82,"interval_s":2,"uptime_ms":51234}
```

| Field | Meaning |
|---|---|
| `p` | Peak pressure in kPa during the frame: hallux, met1, met3, met5, midfoot, heel |
| `t` | Skin temperature °C: hallux, met1 (forefoot), heel. `null` if that probe is not fitted |
| `rh` | In-shoe relative humidity % (DHT22) |
| `steps` | Heel-strike count during the frame (no IMU needed) |
| `interval_s` | Frame length. Backend weights wear time and standing-load time by it |
| `uptime_ms` | Board clock. Lets a receiver back-date frames sent from the offline backlog |

## Paths

| Path | Board | Link | Where it lands |
|---|---|---|---|
| A (target) | ESP32 | BLE notify, service `6e400001-…`, char `6e400003-…`, name `FootGuard-L/R` | Patient PWA via Web Bluetooth → `POST /api/readings/batch` |
| B (parts on hand) | Arduino Uno | USB serial 115200 | Patient PWA via Web Serial → `/api/readings/batch`, or `firmware/serial_bridge.py` → `/api/readings/device` |
| C | Raspberry Pi | Reads A or B | `serial_bridge.py` → `/api/readings/device` with `X-Device-Key` |
| D | none | Simulator | Backend generates frames itself, tagged SIMULATED |

The ESP32 keeps up to 120 frames while no phone is connected and sends them on reconnect (PRD: "no day is lost").

## Bill of materials vs the SSETC sheets

| Part | Qty (pair) | Status on sheet | Notes |
|---|---|---|---|
| ESP32-WROOM-32 DevKit | 2 | Unavailable (Exam) | Bring your own, or use the Uno |
| Arduino Uno R3 | 2 | Available | Path B. Uno has exactly 6 analog pins = 6 FSRs |
| FSR402 (or velostat DIY) | 12 | Not listed | Must source. Each needs a 10 kΩ resistor |
| DS18B20 waterproof probe | 6 | Not listed | Optional; skin temperature. 4.7 kΩ pull-up |
| DHT22 | 2 | Available | Humidity (+ air temperature) |
| Breadboard, jumpers, resistors, headers | — | Available | |
| Raspberry Pi | 1 | Available | Optional gateway |
| 128 Hz tuning fork | — | Requested (medical) | Prop for the clinic-confirmation step |

## Minimum viable live demo

One Uno + DHT22 + whatever FSRs arrive, in one shoe. Run `serial_bridge.py` for a demo patient. Those values show as LIVE; the other shoe and the missing sensors stay SIMULATED. The backend reports a per-day `live_fraction`, and the UI should tag each reading.

## Calibration (to do with the team)

- FSR → kPa uses the FSR402 datasheet curve and a 12.7 mm active area. Calibrate with known weights (e.g. 1, 2, 5 kg on a coin) and adjust `fsrToKpa`.
- Heel-strike threshold `HEEL_STRIKE_KPA = 120`: tune by walking 20 steps and counting.
- The pressure alert limit (450 kPa placeholder) must come from the podiatrist (open question).
