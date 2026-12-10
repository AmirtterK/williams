#pragma once
// ============================================================================
//  config.h  -  every pin and tuning number of the tank lives here.
//  Pin map matches the Cirkit Designer schematic in firmware/circuit (Arduino Nano).
// ============================================================================
#include <Arduino.h>

// ---------------------------------------------------------------- Bluetooth
// HC-05 data baud rate. Factory default is 9600.
// main.cpp raises the Nano's clock prescaler first thing in setup(), so this is a real 9600.
// If the app connects but the tank does not react, your HC-05 may be set to another
// data baud (e.g. 38400) -> change this to match.
#define BT_BAUD 9600UL

// ---------------------------------------------------------------------- Pins
// L293D motor driver. Both enable pins (EN1,2 / EN3,4) are wired to 5 V, so
// speed and direction come from PWM on the four input pins only.
// NOTE: the tracks are wired crosswise: the L293D channel the schematic calls 'left'
// (D10/D11) drives the physical RIGHT track and vice versa. Forward/reverse were fine,
// but steering was mirrored, so the logical left/right are swapped here.
#define PIN_L_IN1 9  // L293D 3A  (PWM)  physical LEFT track  forward
#define PIN_L_IN2 6  // L293D 4A  (PWM)  physical LEFT track  backward
#define PIN_R_IN1 10 // L293D 1A  (PWM)  physical RIGHT track forward
#define PIN_R_IN2 11 // L293D 2A  (PWM)  physical RIGHT track backward

// HC-SR04 plugs straight into the breadboard columns of D2..D5 (no wires):
// D2 and D5 are driven as its power pins, the sensor draws only ~15 mA.
// Facing the front, left to right the sensor pins are VCC, TRIG, ECHO, GND.
#define PIN_US_VCC 2  // HC-SR04 VCC  (driven HIGH)
#define PIN_TRIG 3    // HC-SR04 trigger
#define PIN_ECHO 4    // HC-SR04 echo
#define PIN_US_GND 5  // HC-SR04 GND  (driven LOW)
#define PIN_BUZZER 8 // active buzzer (+ to D8, - to GND)
// OLED (SH1106, I2C 0x3C): SDA = A4, SCL = A5   (fixed by the hardware)
// HC-05: TXD -> D0 (RX), RXD -> D1 (TX)  (unplug while uploading code!)

// -------------------------------------------------------------------- Motors
#define MIN_PWM 90          // lowest PWM that still moves the tank (raise if it hums/stalls)
#define INVERT_LEFT false   // set true if the left track runs the wrong way
#define INVERT_RIGHT false  // set true if the right track runs the wrong way

// ------------------------------------------------------------------ Failsafe
#define LINK_TIMEOUT_MS 400       // manual: no drive packet for this long -> stop
#define AUTO_LINK_TIMEOUT_MS 2000 // auto / RL: phone silent for this long -> stop + manual

// ---------------------------------------------------------- Ultrasonic sensor
#define PING_INTERVAL_MS 60   // time between two pings (HC-SR04 needs >= 50 ms)
#define ECHO_TIMEOUT_US 12000UL // ~2 m. Longer = more blocking time per ping
#define MAX_CM 200            // anything farther counts as "clear"
#define NOECHO 0xFFFF         // distance value meaning "no echo received"

// --------------------------------------------------------------- Safety layer
// Forward speed limit by distance ahead (applies to EVERY mode):
//   d >= SLOW_CM  : no limit
//   STOP_CM..SLOW : limit ramps down linearly
//   d <= STOP_CM  : forward blocked (turning in place and reversing still work)
// Measure your real stopping distance at full speed and set STOP_CM above it.
#define STOP_CM 25
#define SLOW_CM 80
#define RESUME_MARGIN_CM 5    // after a stop, distance must exceed STOP_CM + this
#define NOECHO_CAP_PCT 60     // no echo can also mean a soft/angled obstacle -> cap speed
#define REVERSE_MAX_PCT 50    // nothing looks backwards, so reverse is slow
#define SENSOR_STALE_MS 600   // sensor loop stalled -> forward blocked

// ----------------------------------------------------------------- Auto mode
#define AUTO_SPEED_PCT 55
#define TURN_TRIGGER_CM 35    // obstacle this close -> stop, scan 360 degrees, drive the most open way
#define BRAKE_MS 250
#define STUCK_RETRY_MS 5000   // boxed in on every side: sleep, wait, then try again

// ------------------------------------------------------------------ 360 scan
// The sensor is fixed, so the whole tank spins in small steps and measures after
// each one. There is no gyro, so turns are TIMED. Calibrate TURN_TENTHS_DEFAULT:
// send  R,360  and watch. Less than a full circle -> raise it, more -> lower it.
// C,<n> from the app saves the number in EEPROM and overrides this default.
#define SCAN_STEP_DEG 30       // must divide 360 evenly (30 -> 12 readings)
#define SCAN_N (360 / SCAN_STEP_DEG)
#define SCAN_SPEED_PCT 55      // in-place rotation speed (lower = slower, more accurate)
#define SCAN_SETTLE_MS 150     // minimum pause after a turn (3 fresh pings are also required)
#define SCAN_MIN_BEST_CM 40    // auto: even the best direction is closer than this -> boxed in
#define TURN_TENTHS_DEFAULT 80 // 0.1 ms of rotation time per degree (80 = 8.0 ms per degree)

// ------------------------------------------------------------------ Telemetry
#define TELEMETRY_MS 100

// -------------------------------------------------------------------- Buzzer
// The horn and the beep patterns are "hold" sounds: the phone repeats H,1 / B,n
// about 5x per second while the button is held. If nothing refreshes them for
// this long, the tank goes quiet by itself (lost release, link drop, app crash).
#define BUZZER_HOLD_MS 500
#define BUZZER_LOOP_GAP_MS 250 // silence between two repeats of a held pattern

// ------------------------------------------------------------- Motor ramping
// Speeding up is limited to this many percent per second (0 -> 100 % in ~0.12 s)
// so the supply does not sag and the Nano does not brown out. Slowing down,
// stopping and the safety governor are always instant. 0 = no ramp.
#define RAMP_PCT_PER_S 800

// ---------------------------------------------------------------------- Eyes
#define EYES_IDLE_BLINK true
#define EYE_BLINK_MIN_MS 3000
#define EYE_BLINK_MAX_MS 7000
#define EYE_SLEEP_AFTER_MS 10000UL // eyes fall asleep (droop + floating zzz) after this much inactivity (0 = never)
                                   // activity = a drive command, an emote, a mode change, the horn, or auto mode driving
