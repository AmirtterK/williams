// ============================================================================
//  Williams firmware
//
//  Hardware : Arduino Nano, HC-05, L293D + 2 tracks, HC-SR04 (fixed, front),
//             SH1106 OLED eyes, active buzzer
//  Files    : config.h     pins + every tuning number
//             state.h      modes + shared robot state
//             oled.h       the display
//             eyes.h       eyes player, idle blink, 10 s zzz sleep (non-blocking)
//             eyes_core.h  shared eye drawing + the Emote list
//             emotes.h     all 33 emotes
//             mathlite.h   integer sin/cos for the emotes
//             motors.h     L293D tracks
//             buzzer.h     horn + beeps
//             ultrasonic.h HC-SR04 with median filter
//             safety.h     obstacle governor, applied to EVERY mode
//             autonomy.h   auto mode (drive, stop, spin-scan 360, drive the most open way)
//             scan.h       non-blocking 360-degree scan + timed rotations
//             settings.h   EEPROM (turn calibration)
//             comms.h      HC-05 protocol + telemetry
//
//  Nothing in loop() ever blocks for long, so the failsafes keep working
//  even while the eyes are animating.
// ============================================================================
#include <Arduino.h>

#include "config.h"
#include "state.h"
#include "oled.h"
#include "eyes.h"
#include "motors.h"
#include "buzzer.h"
#include "ultrasonic.h"
#include "safety.h"
#include "settings.h"
#include "scan.h"
#include "autonomy.h"
#include "comms.h"

void setup()
{
    // This Nano starts at ~1/4 speed (about 4 MHz). The old firmware raised it with the
    // clock prescaler, which is what made it fast and made Serial 9600 a real 9600 baud.
    // Do it first, before anything that depends on timing (Serial, I2C, millis).
    cli();
    CLKPR = 0x80;
    CLKPR = 0x01;
    sei();

    comms_begin();
    motors_begin();
    buzzer_begin();
    us_begin();
    settings_begin();

    oled_begin();
    eyes_begin();

    robot.lastRxMs = millis();
}

void loop()
{
    unsigned long now = millis();

    comms_poll();
    us_update();

    // 1) what does the current driver want?
    int wantL = 0;
    int wantR = 0;
    switch (robot.mode)
    {
    case MODE_MANUAL:
    case MODE_RL:
        if (now - robot.lastCmdMs <= LINK_TIMEOUT_MS)
        {
            wantL = robot.cmdL;
            wantR = robot.cmdR;
        }
        break;
    case MODE_AUTO:
        auto_update(wantL, wantR);
        break;
    }

    // an active scan / rotation takes the wheels (auto mode starts them itself)
    if (scan_active())
        scan_update(wantL, wantR);

    // 2) phone gone while the tank drives itself -> stop and fall back to manual
    if (robot.mode != MODE_MANUAL && now - robot.lastRxMs > AUTO_LINK_TIMEOUT_MS)
    {
        robot_set_mode(MODE_MANUAL);
        buzzer_beep(2);
        wantL = 0;
        wantR = 0;
    }

    // 3) the tank counts as "awake" while it scans or drives itself (stuck = let it sleep)
    if (scan_active() || (robot.mode == MODE_AUTO && !auto_stuck()))
        eyes_touch();

    // 4) the safety governor has the last word
    SafetyOut safe = safety_apply(wantL, wantR);
    motors_set(safe.left, safe.right, !scan_active()); // timed turns are not ramped (calibration)

    // 5) housekeeping
    comms_telemetry(safe);
    buzzer_tick();
    eyes_tick();
}
