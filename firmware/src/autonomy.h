#pragma once
// ============================================================================
//  autonomy.h  -  "auto" mode: wander without hitting anything
//
//  The sensor is fixed to the hull and there is no gyro, so the tank looks
//  around by spinning once (scan.h) and then drives the most open way:
//
//      DRIVE -> (obstacle <= TURN_TRIGGER_CM) -> BRAKE -> SCAN (360 degrees)
//        ^                                                      |
//        |                      best direction is open enough?  |
//        +-- TURN to face it <-- yes                            |
//                               no -> STUCK (sleep, retry later)
//
//  auto_update() only says what it wants; the scan / turn wheel speeds come
//  from scan.h, and everything still passes through safety_apply().
// ============================================================================
#include "config.h"
#include "state.h"
#include "ultrasonic.h"
#include "scan.h"
#include "eyes.h"
#include "buzzer.h"

enum AutoState : uint8_t
{
    AUTO_OFF,
    AUTO_DRIVE,
    AUTO_BRAKE,
    AUTO_SCAN, // waiting for the 360-degree scan to finish
    AUTO_TURN, // waiting for the turn toward the best direction
    AUTO_STUCK
};

static AutoState auto_state = AUTO_OFF;
static unsigned long auto_t0 = 0; // when the current state began

static void auto_enter(AutoState s)
{
    auto_state = s;
    auto_t0 = millis();
}

void auto_start() { auto_enter(AUTO_DRIVE); }

void auto_stop()
{
    auto_state = AUTO_OFF;
    scan_cancel();
}

bool auto_active() { return auto_state != AUTO_OFF; }
bool auto_stuck() { return auto_state == AUTO_STUCK; }

// Writes the wanted left/right speed (percent) while DRIVING. During a scan or
// turn it writes 0 and main.cpp takes the speeds from scan_update().
void auto_update(int &left, int &right)
{
    unsigned long now = millis();
    uint16_t d = us_cm();
    left = 0;
    right = 0;

    switch (auto_state)
    {
    case AUTO_OFF:
        break;

    case AUTO_DRIVE:
        if (d != NOECHO && d <= TURN_TRIGGER_CM)
        {
            auto_enter(AUTO_BRAKE);
            break;
        }
        left = AUTO_SPEED_PCT;
        right = AUTO_SPEED_PCT;
        break;

    case AUTO_BRAKE:
        if (now - auto_t0 >= BRAKE_MS)
        {
            eyes_play(EMOTE_SCANNER);
            scan_start();
            auto_enter(AUTO_SCAN);
        }
        break;

    case AUTO_SCAN:
        if (!scan_active()) // the 360-degree scan is complete
        {
            uint8_t best = scan_best_index();
            if (scan_cm_at(best) < SCAN_MIN_BEST_CM)
            {
                buzzer_beep(3);
                eyes_sleep_now(); // boxed in: droop + zzz until the retry
                auto_enter(AUTO_STUCK);
            }
            else
            {
                eyes_play(EMOTE_HAPPY);
                scan_turn(scan_shortest_turn(best * SCAN_STEP_DEG));
                auto_enter(AUTO_TURN);
            }
        }
        break;

    case AUTO_TURN:
        if (!scan_active())
            auto_enter(AUTO_DRIVE);
        break;

    case AUTO_STUCK:
        if (now - auto_t0 >= STUCK_RETRY_MS)
        {
            eyes_play(EMOTE_WAKEUP);
            scan_start();
            auto_enter(AUTO_SCAN);
        }
        break;
    }
}
