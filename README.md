# Williams

A Bluetooth-controlled tank robot: Arduino Nano firmware plus a Flutter phone app, in one repo.

| Folder | What it is |
|---|---|
| [`app/`](app) | Flutter Android controller: drive screen (tilt, buttons, joystick), gyro HUD, emotes, radar scan view, settings |
| [`firmware/`](firmware) | PlatformIO firmware for the Arduino Nano: motors, HC-SR04 safety governor, auto mode and scan, OLED eyes, buzzer, HC-05 link |

## Install the app
Download `Williams.apk` from the [latest release](https://github.com/AmirtterK/williams/releases/latest) and install it on an Android phone.

## Hardware
HC-05 on D0/D1, HC-SR04 on D2/D7, L293D on D3/D5/D6/D11, active buzzer on D8, SSD1306 OLED on A4/A5.
The wiring diagram is in [`firmware/circuit/`](firmware/circuit): `williams-circuit.ckt` (Cirkit Designer project) plus PNG exports in plain, landscape and square layouts, each in light, dark and (plain only) transparent versions.

## Build
- App: `cd app && flutter build apk --release`
- Firmware: `cd firmware && pio run`
