#include <NimBLEDevice.h>
#include <FastLED.h>

// ─── LED CONFIG ────────────────────────────────────────────
#define LED_PIN     8
#define NUM_LEDS    16

CRGB leds[NUM_LEDS];

// ─── BLE CONFIG ────────────────────────────────────────────
#define SERVICE_UUID        "4fafc201-1fb5-459e-8fcc-c5c9c331914b"
#define CHARACTERISTIC_UUID "beb5483e-36e1-4688-b7f5-ea07361b26a8"

NimBLEServer*         pServer         = nullptr;
NimBLECharacteristic* pCharacteristic = nullptr;
bool deviceConnected = false;

// ─── CURRENT STATE ─────────────────────────────────────────
uint8_t currentR          = 255;
uint8_t currentG          = 0;
uint8_t currentB          = 128;
uint8_t currentBrightness = 128;
uint8_t currentMode       = 0;  // 0=solid 1=pulse 2=rainbow 3=sparkle

// ─── BLE SERVER CALLBACKS ──────────────────────────────────
class ServerCallbacks : public NimBLEServerCallbacks {
  void onConnect(NimBLEServer* pServer, NimBLEConnInfo& connInfo) override {
    deviceConnected = true;
    Serial.println("✅ Device connected");
  }
  void onDisconnect(NimBLEServer* pServer, NimBLEConnInfo& connInfo, int reason) override {
    deviceConnected = false;
    Serial.println("❌ Disconnected — restarting advertising");
    NimBLEDevice::getAdvertising()->start();
  }
};

// ─── CHARACTERISTIC CALLBACKS ──────────────────────────────
class CharacteristicCallbacks : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* pCharacteristic, NimBLEConnInfo& connInfo) override {
    std::string value = pCharacteristic->getValue();
    if (value.empty()) return;

    Serial.print("📩 Received: ");
    Serial.println(value.c_str());

    String cmd = String(value.c_str());

    int modeVal   = extractInt(cmd, "mode");
    int rVal      = extractInt(cmd, "r");
    int gVal      = extractInt(cmd, "g");
    int bVal      = extractInt(cmd, "b");
    int brightVal = extractInt(cmd, "brightness");

    if (modeVal >= 0)   currentMode       = (uint8_t)modeVal;
    if (rVal >= 0)      currentR          = (uint8_t)rVal;
    if (gVal >= 0)      currentG          = (uint8_t)gVal;
    if (bVal >= 0)      currentB          = (uint8_t)bVal;
    if (brightVal >= 0) currentBrightness = (uint8_t)brightVal;

    FastLED.setBrightness(currentBrightness);
  }

  int extractInt(String json, String key) {
    String search = "\"" + key + "\":";
    int idx = json.indexOf(search);
    if (idx == -1) return -1;
    int start = idx + search.length();
    int end = start;
    while (end < (int)json.length() && (isDigit(json[end]) || json[end] == '-')) end++;
    return json.substring(start, end).toInt();
  }
};

// ─── EFFECT FUNCTIONS ──────────────────────────────────────
void effectSolid() {
  fill_solid(leds, NUM_LEDS, CRGB(currentR, currentG, currentB));
  FastLED.show();
}

void effectPulse() {
  static uint8_t pulseVal  = 0;
  static int8_t  direction = 1;
  pulseVal += direction * 3;
  if (pulseVal >= 250 || pulseVal <= 5) direction *= -1;
  CRGB c = CRGB(currentR, currentG, currentB);
  c.nscale8(pulseVal);
  fill_solid(leds, NUM_LEDS, c);
  FastLED.show();
  delay(10);
}

void effectRainbow() {
  static uint8_t hue = 0;
  for (int i = 0; i < NUM_LEDS; i++) {
    leds[i] = CHSV(hue + (i * 256 / NUM_LEDS), 255, 255);
  }
  hue++;
  FastLED.show();
  delay(20);
}

void effectSparkle() {
  for (int i = 0; i < NUM_LEDS; i++) {
    leds[i].nscale8(180);
  }
  int pixel = random(NUM_LEDS);
  leds[pixel] = CRGB(currentR, currentG, currentB);
  FastLED.show();
  delay(30);
}

// ─── SETUP ─────────────────────────────────────────────────
void setup() {
  Serial.begin(115200);
  delay(1000);

  // LED init
  FastLED.addLeds<NEOPIXEL, LED_PIN>(leds, NUM_LEDS);
  FastLED.setBrightness(currentBrightness);
  fill_solid(leds, NUM_LEDS, CRGB::Black);
  FastLED.show();
  Serial.println("💡 LEDs initialized");

  // BLE init
  NimBLEDevice::init("LedJewelry");
  NimBLEDevice::setPower(ESP_PWR_LVL_P9);

  pServer = NimBLEDevice::createServer();
  pServer->setCallbacks(new ServerCallbacks());

  NimBLEService* pService = pServer->createService(SERVICE_UUID);
  pCharacteristic = pService->createCharacteristic(
    CHARACTERISTIC_UUID,
    NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::WRITE | NIMBLE_PROPERTY::WRITE_NR
  );
  pCharacteristic->setCallbacks(new CharacteristicCallbacks());
  pService->start();

  NimBLEAdvertising* pAdvertising = NimBLEDevice::getAdvertising();
  pAdvertising->setName("LedJewelry");
  pAdvertising->addServiceUUID(SERVICE_UUID);
  pAdvertising->start();

  Serial.println("🔵 BLE advertising as 'LedJewelry'");
}

// ─── LOOP ──────────────────────────────────────────────────
void loop() {
  switch (currentMode) {
    case 0: effectSolid();   break;
    case 1: effectPulse();   break;
    case 2: effectRainbow(); break;
    case 3: effectSparkle(); break;
  }
}