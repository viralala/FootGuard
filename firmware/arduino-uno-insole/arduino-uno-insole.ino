/*
  FootGuard insole — Arduino Uno version (USB serial). One board per shoe.
  Uses parts that are actually on the SSETC "Available" list, plus FSRs you need to source.

  Wiring (per shoe)
    FSR x6        A0..A5 = hallux, met1, met3, met5, midfoot, heel
                  each FSR: 5V -> FSR -> analog pin -> 10k resistor -> GND
    DHT22         data -> D2 (10k pull-up to 5V). In-shoe humidity + air temperature.
    DS18B20 x3    (optional, if sourced) data -> D3 (4.7k pull-up), order: hallux, met1, heel
                  If not fitted, skin temperature is sent as null and the app shows it SIMULATED.
  No IMU needed: steps are counted from heel-strike edges on the heel FSR.

  Output: one JSON line per frame, exactly the backend's Frame schema:
    {"shoe":"L","p":[..6 kPa..],"t":[..3 °C or null..],"rh":61.2,"steps":12,"battery":null,"interval_s":2}
  Read it with Web Serial in the patient app, or firmware/serial_bridge.py on a laptop / Raspberry Pi.

  Libraries: "DHT sensor library" (Adafruit), "OneWire", "DallasTemperature".
*/

#include <DHT.h>
#include <OneWire.h>
#include <DallasTemperature.h>

// ---------- configure per board ----------
const char SHOE = 'L';                 // 'L' or 'R'
const bool HAS_DS18B20 = false;        // set true once skin-temperature probes are wired
const unsigned long FRAME_MS = 2000;   // frame length; backend accepts any interval_s
// FSR calibration: kPa = FSR_GAIN * force_N / AREA_M2 / 1000. Calibrate with known weights.
const float FSR_AREA_M2 = 1.27e-4;     // FSR402 active area (12.7 mm dia)
const float R_DIVIDER = 10000.0;
// -----------------------------------------

const uint8_t FSR_PINS[6] = {A0, A1, A2, A3, A4, A5};
const int HEEL = 5;
const float HEEL_STRIKE_KPA = 120.0;   // rising edge above this = one step

DHT dht(2, DHT22);
OneWire oneWire(3);
DallasTemperature skin(&oneWire);

float peak[6];
unsigned int steps = 0;
bool heelDown = false;
unsigned long frameStart = 0;

float fsrToKpa(int adc) {
  if (adc < 5) return 0.0;
  float v = adc * 5.0 / 1023.0;
  float rFsr = R_DIVIDER * (5.0 - v) / v;          // ohms
  float conductance = 1e6 / rFsr;                  // micro-mhos
  float forceN = conductance <= 1000 ? conductance / 80.0 : (conductance - 1000) / 30.0;  // FSR402 datasheet curve
  return forceN / FSR_AREA_M2 / 1000.0;
}

void printNum(float x, int digits) {
  if (isnan(x)) Serial.print(F("null")); else Serial.print(x, digits);
}

void setup() {
  Serial.begin(115200);
  dht.begin();
  if (HAS_DS18B20) skin.begin();
  for (int i = 0; i < 6; i++) peak[i] = 0;
  frameStart = millis();
}

void loop() {
  // sample fast (~50 Hz), keep the peak per site and count heel strikes
  for (int i = 0; i < 6; i++) {
    float kpa = fsrToKpa(analogRead(FSR_PINS[i]));
    if (kpa > peak[i]) peak[i] = kpa;
    if (i == HEEL) {
      if (!heelDown && kpa > HEEL_STRIKE_KPA) { steps++; heelDown = true; }
      if (heelDown && kpa < HEEL_STRIKE_KPA * 0.5) heelDown = false;
    }
  }
  delay(20);

  if (millis() - frameStart < FRAME_MS) return;

  float t[3] = {NAN, NAN, NAN};
  if (HAS_DS18B20) {
    skin.requestTemperatures();
    for (int i = 0; i < 3; i++) {
      float c = skin.getTempCByIndex(i);
      t[i] = (c == DEVICE_DISCONNECTED_C) ? NAN : c;
    }
  }
  float rh = dht.readHumidity();

  Serial.print(F("{\"shoe\":\"")); Serial.print(SHOE); Serial.print(F("\",\"p\":["));
  for (int i = 0; i < 6; i++) { printNum(peak[i], 1); if (i < 5) Serial.print(','); }
  Serial.print(F("],\"t\":["));
  for (int i = 0; i < 3; i++) { printNum(t[i], 2); if (i < 2) Serial.print(','); }
  Serial.print(F("],\"rh\":")); printNum(rh, 1);
  Serial.print(F(",\"steps\":")); Serial.print(steps);
  Serial.print(F(",\"battery\":null,\"interval_s\":")); Serial.print(FRAME_MS / 1000);
  Serial.print(F(",\"uptime_ms\":")); Serial.print(millis());
  Serial.println('}');

  for (int i = 0; i < 6; i++) peak[i] = 0;
  steps = 0;
  frameStart = millis();
}
