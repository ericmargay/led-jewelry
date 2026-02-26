# ✨ LED Jewelry — BLE Controller

An iOS app + ESP32 firmware to control addressable LEDs embedded in jewelry via Bluetooth Low Energy. Built with **SwiftUI** on iOS and **Arduino IDE** on the ESP32-C6.

> 🚧 This is the MVP version. An enhanced App Store release is planned.

---

## Demo

| Scan Screen | Device Picker | Control Panel |
|:-----------:|:-------------:|:-------------:|
| Auto-scans on launch | Shows all nearby devices with signal strength | Color, brightness, and effect modes |

---

## Features

- 🔵 **Auto BLE scan** on app launch — no button needed
- 📡 **Multi-device support** — pick which piece of jewelry to control
- 🎨 **Full color picker** with live preview
- 💡 **4 LED effects** — Solid, Pulse, Rainbow, Sparkle
- 🔆 **Brightness control**
- ⚡ **Quick presets** — Purple, Rose, Cyan, White, Red, Gold
- 🔒 **Keep-alive ping** every 20s — prevents BLE timeout during idle
- 🔄 **Auto-reconnect** — rescans automatically after disconnect
- 📶 **Signal strength indicator** per device (Strong / Medium / Weak)

---

## Hardware

| Component | Details |
|---|---|
| Microcontroller | ESP32-C6 (any ESP32 variant works with minor changes) |
| LED type | WS2812B addressable LEDs |
| Data pin | GPIO 5 (configurable) |
| Power | 5V USB or external supply |
| Resistor | 330Ω on the data line |
| Capacitor | 100–470µF across power rails |

### Wiring

```
ESP32-C6 GPIO5 ──┤330Ω├── WS2812B DIN
ESP32-C6 GND   ──────────── WS2812B GND
5V supply      ──────────── WS2812B VCC
                    ┤100µF├ across VCC and GND (close to LEDs)
```

---

## Project Structure

```
led-jewelry/
├── firmware/
│   └── led_jewelry.ino        # ESP32 Arduino sketch
└── iOS/
    └── LedJewelry/
        ├── LedJewelry.xcodeproj
        └── LedJewelry/
            ├── LedJewelryApp.swift
            ├── ContentView.swift      # UI — scan, picker, control panel
            └── BLEManager.swift       # CoreBluetooth logic
```

---

## Getting Started

### 1. Firmware (ESP32)

#### Requirements
- [Arduino IDE 2.x](https://www.arduino.cc/en/software)
- esp32 board package by Espressif (v2.0.14+)
- [NimBLE-Arduino](https://github.com/h2zero/NimBLE-Arduino) library (v2.x)
- [FastLED](https://github.com/FastLED/FastLED) library

#### Board package install
1. Open Arduino IDE → **Preferences**
2. Add to "Additional Boards Manager URLs":
   ```
   https://raw.githubusercontent.com/espressif/arduino-esp32/gh-pages/package_esp32_index.json
   ```
3. **Tools → Board → Boards Manager** → search `esp32` → install

#### Library install
**Sketch → Include Library → Manage Libraries** → install:
- `NimBLE-Arduino`
- `FastLED`

#### Board settings (ESP32-C6)
| Setting | Value |
|---|---|
| Board | ESP32C6 Dev Module |
| USB CDC On Boot | **Enabled** |
| CPU Frequency | 160MHz |
| Flash Mode | QIO |
| Partition Scheme | Default 4MB with spiffs |

#### Configuration
Edit these defines at the top of `led_jewelry.ino` to match your setup:

```cpp
#define LED_PIN   5     // GPIO connected to WS2812B data line
#define NUM_LEDS  10    // Number of LEDs in your strip
```

#### Upload
1. Connect ESP32 via USB
2. Select the correct port under **Tools → Port**
3. Click **Upload**
4. Open Serial Monitor at **115200 baud**
5. Press the **RST** button on the board
6. You should see:
```
💡 LEDs initialized
🔵 BLE advertising as 'LedJewelry'
```

---

### 2. iOS App

#### Requirements
- Xcode 15+
- iOS 16+ device (Bluetooth does **not** work on the Simulator)
- Apple Developer account (free tier is fine for personal testing)

#### Setup
1. Open `iOS/LedJewelry/LedJewelry.xcodeproj` in Xcode
2. Select your target device
3. Set your **Team** under **Signing & Capabilities**
4. Verify `Info.plist` has these keys (should already be present):

| Key | Value |
|---|---|
| `NSBluetoothAlwaysUsageDescription` | `This app uses Bluetooth to control your LED jewelry.` |
| `NSBluetoothPeripheralUsageDescription` | `This app uses Bluetooth to control your LED jewelry.` |

5. Hit **Run** (⌘R)

> The app will ask for Bluetooth permission on first launch — tap **Allow**.

---

## BLE Protocol

Communication uses a single BLE characteristic. The iOS app sends JSON strings; the ESP32 parses and applies them immediately.

**Service UUID:** `4fafc201-1fb5-459e-8fcc-c5c9c331914b`  
**Characteristic UUID:** `beb5483e-36e1-4688-b7f5-ea07361b26a8`  
**Properties:** READ | WRITE | WRITE_NO_RESPONSE

### Command format

```json
{"mode": 0, "r": 255, "g": 0, "b": 128, "brightness": 200}
```

| Field | Type | Range | Description |
|---|---|---|---|
| `mode` | int | 0–3 | 0=Solid, 1=Pulse, 2=Rainbow, 3=Sparkle |
| `r` | int | 0–255 | Red channel |
| `g` | int | 0–255 | Green channel |
| `b` | int | 0–255 | Blue channel |
| `brightness` | int | 0–255 | Global brightness |

All fields are optional — only the ones present will be updated.

---

## LED Effects

| Mode | ID | Description |
|---|---|---|
| Solid | 0 | Static color fill |
| Pulse | 1 | Breathes the selected color in and out |
| Rainbow | 2 | Continuous hue rotation across all LEDs |
| Sparkle | 3 | Random pixels flash in the selected color |

---

## App Flow

```
Launch
  └── Bluetooth ready?
        ├── No  → Show "Bluetooth unavailable"
        └── Yes → Auto-scan (8 seconds)
                    ├── 0 devices → "No devices found" + Scan Again button
                    ├── 1 device  → Wait 3s, then auto-connect
                    └── 2+ devices → Show picker list with signal strength
                                          └── User taps device → Connect
                                                                    └── Control Panel
```

---

## Troubleshooting

**Serial Monitor shows nothing after upload**
- Set baud rate to `115200`
- For ESP32-C6: enable **USB CDC On Boot** in Tools
- Close Serial Monitor, press RST, reopen immediately

**Device not appearing in scan**
- Confirm Serial Monitor shows `🔵 BLE advertising as 'LedJewelry'`
- Test with [nRF Connect](https://www.nordicsemi.com/Products/Development-tools/nRF-Connect-for-mobile) (free) — if visible there, it's an app filter issue
- Make sure Bluetooth permission was granted to the app

**LEDs not lighting up**
- Check `LED_PIN` matches your actual wiring
- Verify 5V power supply is sufficient (each WS2812B LED draws up to 60mA at full white)
- Add a 330Ω resistor on the data line if not already present

**Connection drops after ~1 minute**
- The keep-alive timer in `BLEManager.swift` sends a read every 20s — make sure it's running
- Check ESP32 Serial Monitor for disconnect messages

---

## Roadmap

- [ ] Save and name custom presets
- [ ] Scheduled animation sequences (timers)
- [ ] Multi-device simultaneous control
- [ ] Background BLE reconnect
- [ ] Onboarding / tutorial screen
- [ ] Haptic feedback on controls
- [ ] App Store submission

---

## Built With

- [SwiftUI](https://developer.apple.com/xcode/swiftui/) — iOS UI framework
- [CoreBluetooth](https://developer.apple.com/documentation/corebluetooth) — BLE on iOS
- [NimBLE-Arduino](https://github.com/h2zero/NimBLE-Arduino) — lightweight BLE stack for ESP32
- [FastLED](https://fastled.io/) — LED animation library

---

## License

MIT License — free to use, modify, and distribute.

---

*Made with 💜 for wearable tech*
