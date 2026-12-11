/*
  FootGuard insole — ESP32 version (BLE). One board per shoe. Target design from the PRD.
  NOTE: the SSETC sheet lists ESP32-WROOM-32 as "Unavailable (Exam)"; bring your own, or use
  the Arduino Uno sketch. Both send the identical JSON frame, so the app/backend do not change.

  Wiring (per shoe, 3.3 V logic!)
    FSR x6        ADC1 pins 36, 39, 34, 35, 32, 33 = hallux, met1, met3, met5, midfoot, heel
                  each FSR: 3V3 -> FSR -> pin -> 10k -> GND   (ADC1 only: ADC2 conflicts with radio)
    DHT22         data -> GPIO 4
    DS18B20 x3    data -> GPIO 5 (4.7k pull-up), order: hallux, met1, heel
    Battery       optional: LiPo via 100k/100k divider -> any free ADC1 pin (set BATTERY_PIN), else -1

  BLE (see docs/05-BLE-PROTOCOL.md)
    Device name   "FootGuard-L" / "FootGuard-R"
    Service       6e400001-b5a3-f393-e0a9-e50e24dcca9e   (Nordic UART-style)
    Notify char   6e400003-b5a3-f393-e0a9-e50e24dcca9e   one JSON frame per notification
    Needs MTU >= 185 (Web Bluetooth on Android Chrome negotiates 247+).
  Libraries: ESP32 Arduino core (BLEDevice), "DHT sensor library", "OneWire", "DallasTemperature".
*/

#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLE2902.h>
#include <DHT.h>
#include <OneWire.h>
#include <DallasTemperature.h>

const char SHOE = 'L';
const bool HAS_DS18B20 = true;
const unsigned long FRAME_MS = 2000;
const float FSR_AREA_M2 = 1.27e-4;
const float R_DIVIDER = 10000.0;
const int BATTERY_PIN = -1;  // set to an ADC1 pin wired to a divider, or -1 if none

const int FSR_PINS[6] = {36, 39, 34, 35, 32, 33};
const int HEEL = 5;
const float HEEL_STRIKE_KPA = 120.0;

#define SERVICE_UUID "6e400001-b5a3-f393-e0a9-e50e24dcca9e"
#define NOTIFY_UUID  "6e400003-b5a3-f393-e0a9-e50e24dcca9e"

DHT dht(4, DHT22);
OneWire oneWire(5);
DallasTemperature skin(&oneWire);
BLECharacteristic *notifyChar;
bool connected = false;

// Frames are kept while no phone is connected and sent on reconnect (PRD: "no day is lost").
const int BUF_FRAMES = 120;
String backlog[BUF_FRAMES];
int head = 0, count = 0;

float peak[6];
unsigned int steps = 0;
bool heelDown = false;
unsigned long frameStart = 0;

class Callbacks : public BLEServerCallbacks {
  void onConnect(BLEServer *) override { connected = true; }
  void onDisconnect(BLEServer *s) override { connected = false; s->getAdvertising()->start(); }
};

float fsrToKpa(int adc) {
  if (adc < 10) return 0.0;
  float v = adc * 3.3 / 4095.0;
  float rFsr = R_DIVIDER * (3.3 - v) / v;
  float conductance = 1e6 / rFsr;
  float forceN = conductance <= 1000 ? conductance / 80.0 : (conductance - 1000) / 30.0;
  return forceN / FSR_AREA_M2 / 1000.0;
}

String num(float x, int digits) { return isnan(x) ? String("null") : String(x, digits); }

float batteryPct() {
  if (BATTERY_PIN < 0) return NAN;
  float v = analogRead(BATTERY_PIN) * 3.3 / 4095.0 * 2.0;   // 1:2 divider
  return constrain((v - 3.3) / (4.2 - 3.3) * 100.0, 0, 100);
}

void setup() {
  Serial.begin(115200);
  analogReadResolution(12);
  dht.begin();
  if (HAS_DS18B20) skin.begin();
  String name = String("FootGuard-") + SHOE;
  BLEDevice::init(name.c_str());
  BLEDevice::setMTU(247);
  BLEServer *server = BLEDevice::createServer();
  server->setCallbacks(new Callbacks());
  BLEService *svc = server->createService(SERVICE_UUID);
  notifyChar = svc->createCharacteristic(NOTIFY_UUID, BLECharacteristic::PROPERTY_NOTIFY);
  notifyChar->addDescriptor(new BLE2902());
  svc->start();
  BLEAdvertising *adv = BLEDevice::getAdvertising();
  adv->addServiceUUID(SERVICE_UUID);
  adv->start();
  for (int i = 0; i < 6; i++) peak[i] = 0;
  frameStart = millis();
}

void sendOrQueue(const String &json) {
  Serial.println(json);  // the same line also works over USB serial
  if (connected) {
    while (count > 0) {  // flush backlog oldest-first
      int idx = (head - count + BUF_FRAMES) % BUF_FRAMES;
      notifyChar->setValue(backlog[idx].c_str());
      notifyChar->notify();
      count--;
      delay(15);
    }
    notifyChar->setValue(json.c_str());
    notifyChar->notify();
  } else {
    backlog[head] = json;
    head = (head + 1) % BUF_FRAMES;
    if (count < BUF_FRAMES) count++;
  }
}

void loop() {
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
  String json = String("{\"shoe\":\"") + SHOE + "\",\"p\":[";
  for (int i = 0; i < 6; i++) json += num(peak[i], 1) + (i < 5 ? "," : "");
  json += "],\"t\":[";
  for (int i = 0; i < 3; i++) json += num(t[i], 2) + (i < 2 ? "," : "");
  json += "],\"rh\":" + num(dht.readHumidity(), 1) + ",\"steps\":" + String(steps) +
          ",\"battery\":" + num(batteryPct(), 0) + ",\"interval_s\":" + String(FRAME_MS / 1000) + ",\"uptime_ms\":" + String(millis()) + "}";
  sendOrQueue(json);

  for (int i = 0; i < 6; i++) peak[i] = 0;
  steps = 0;
  frameStart = millis();
}
