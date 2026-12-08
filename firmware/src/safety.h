#pragma once
// ============================================================================
//  safety.h  -  the governor that sits between ANY driver and the motors
//
//  Whoever drives (phone tilt, buttons, joystick, auto mode, an RL policy)
//  asks for left/right speeds. safety_apply() can only make them safer:
//    * forward speed is capped by the distance to the nearest obstacle ahead
//    * reversing is capped (the sensor looks forward only)
//    * turning in place is never blocked, so the tank can always steer away
//  It can be switched off from the app (e.g. to test with a broken sensor).
// ============================================================================
#include "config.h"
#include "state.h"
#include "ultrasonic.h"

static bool safety_on = true;
static bool safety_latched = false; // true after a stop, until the way is clear again

struct SafetyOut
{
    int left;
    int right;
    uint8_t limitPct; // current forward speed cap, 0..100
    uint8_t flags;    // FLAG_* bits
};

void safety_set_enabled(bool on)
{
    safety_on = on;
    safety_latched = false;
}
bool safety_enabled() { return safety_on; }

SafetyOut safety_apply(int left, int right)
{
    SafetyOut out;
    out.flags = 0;
    out.limitPct = 100;

    // split into "forward" and "turn" so we can limit one without the other
    int fwd = (left + right) / 2;
    int turn = (left - right) / 2;

    uint16_t d = us_cm();
    bool noecho = (d == NOECHO);
    if (noecho)
        out.flags |= FLAG_NOECHO;

    if (!safety_on)
    {
        out.flags |= FLAG_GOV_OFF;
        out.left = constrain(left, -100, 100);
        out.right = constrain(right, -100, 100);
        return out;
    }

    int limit = 100;
    if (noecho)
    {
        limit = NOECHO_CAP_PCT;
        safety_latched = false;
    }
    else
    {
        if (d <= STOP_CM)
            safety_latched = true;
        else if (d >= STOP_CM + RESUME_MARGIN_CM)
            safety_latched = false;

        if (safety_latched)
            limit = 0;
        else if (d < SLOW_CM)
            limit = map(d, STOP_CM, SLOW_CM, 0, 100);
    }
    if (us_age_ms() > SENSOR_STALE_MS)
        limit = 0; // sensor loop stalled -> do not drive blind

    limit = constrain(limit, 0, 100);
    out.limitPct = (uint8_t)limit;
    if (limit < 100 && !noecho)
        out.flags |= FLAG_LIMITING;

    if (fwd > limit)
        fwd = limit;
    if (fwd < -REVERSE_MAX_PCT)
        fwd = -REVERSE_MAX_PCT;

    out.left = constrain(fwd + turn, -100, 100);
    out.right = constrain(fwd - turn, -100, 100);
    return out;
}
