"""Serial -> backend bridge for the Arduino Uno insole (or an ESP32 on USB).

Runs on a laptop or a Raspberry Pi. Reads JSON lines from one or two serial ports and posts them
as LIVE frames to the backend's gateway endpoint.

    pip install pyserial httpx
    python serial_bridge.py --patient 3 --port COM5            # one shoe
    python serial_bridge.py --patient 3 --port COM5 --port COM6 # both shoes

The patient app can do the same thing in the browser with Web Serial; this script is the
fallback for stage demos and for the Raspberry Pi gateway.
"""

from __future__ import annotations

import argparse
import json
import threading
import time
from datetime import datetime

import httpx
import serial

BATCH_SECONDS = 4


def reader(port: str, baud: int, out: list, lock: threading.Lock) -> None:
    with serial.Serial(port, baud, timeout=2) as ser:
        print(f"[{port}] open")
        while True:
            line = ser.readline().decode(errors="ignore").strip()
            if not line.startswith("{"):
                continue
            try:
                frame = json.loads(line)
            except json.JSONDecodeError:
                continue
            frame["ts"] = datetime.now().isoformat(timespec="seconds")
            with lock:
                out.append(frame)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--patient", type=int, required=True)
    ap.add_argument("--port", action="append", required=True)
    ap.add_argument("--baud", type=int, default=115200)
    ap.add_argument("--api", default="http://localhost:8000")
    ap.add_argument("--device-key", default="dev-device-key")
    args = ap.parse_args()

    pending: list[dict] = []
    lock = threading.Lock()
    for port in args.port:
        threading.Thread(target=reader, args=(port, args.baud, pending, lock), daemon=True).start()

    client = httpx.Client(base_url=args.api, timeout=20)
    while True:
        time.sleep(BATCH_SECONDS)
        with lock:
            batch, pending[:] = list(pending), []
        if not batch:
            continue
        body = {"patient_id": args.patient, "source": "live", "transport": "serial", "frames": batch}
        try:
            r = client.post("/api/readings/device", json=body, headers={"X-Device-Key": args.device_key})
            status = r.json().get("assessment", {}) or {}
            print(f"{datetime.now():%H:%M:%S} sent {len(batch)} frames -> {r.status_code} status={status.get('status')}")
        except httpx.HTTPError as e:
            print("send failed, keeping frames:", e)
            with lock:
                pending[:0] = batch  # retry next round


if __name__ == "__main__":
    main()
