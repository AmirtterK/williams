# Williams

A Bluetooth-controlled tank robot: Arduino Nano firmware plus a Flutter phone app, in one repo.

| Folder | What it is |
|---|---|
| [`app/`](app) | Flutter Android controller: drive screen (tilt, buttons, joystick), gyro HUD, emotes, radar scan view, settings |
| [`firmware/`](firmware) | PlatformIO firmware for the Arduino Nano: motors, HC-SR04 safety governor, auto mode and scan, OLED eyes, buzzer, HC-05 link |

## Install the app
Download `Williams.apk` from the [latest release](https://github.com/AmirtterK/williams/releases/latest) and install it on an Android phone.

## Hardware
HC-05 on D0/D1, HC-SR04 plugged straight into the D2-D5 columns (D2 = VCC, D3 = TRIG, D4 = ECHO, D5 = GND), L293D on D6/D9/D10/D11, active buzzer on D8, SH1106 OLED on A4/A5.
The wiring diagram is in [`firmware/circuit/`](firmware/circuit): `williams-circuit.ckt` (Cirkit Designer project) plus PNG exports in plain, landscape and square layouts, each in light, dark and (plain only) transparent versions.

## Build
- App: `cd app && flutter build apk --release`
- Firmware: `cd firmware && pio run`

## Notes (v2.1.0)
- **The app and the firmware go together.** The horn and the beep patterns are now *hold* sounds: the app repeats `H,1` / `B,n` about 5 times a second while the button is held, and the tank goes quiet by itself 0.5 s after the last one (so a lost release can never leave it buzzing). `X` silences the buzzer right away; `P` (Stop) does too. Old firmware ignores `X`, so flash the new one.
- Motor power ramps up gradually (stop and brake stay instant), and the OLED I2C bus has a timeout so a noisy wire can't freeze the main loop.
- **Hardware checks:** connect the motor battery with a shared ground to the Nano, add 10k pull-down resistors on D6, D9, D10 and D11 (so the L293D inputs never float while the Nano boots), and reseat the L293D input jumpers.
