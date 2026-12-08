#pragma once
// ============================================================================
//  scan.h  -  look around by turning the whole tank (the sensor is fixed)
//
//  A full scan, all non-blocking:
//
//      measure -> turn SCAN_STEP_DEG left -> measure -> turn ... (12 times)
//
//  Direction i is  i * SCAN_STEP_DEG  degrees to the LEFT of the starting
//  heading, so after 12 steps the tank has made one full circle and faces
//  where it started. Turns are timed, not measured (no gyro), so the angles
//  are approximate - calibrate with R,360 / C,<n>.
//
//  scan_update() only produces wheel speeds; main.cpp passes them through the
//  safety governor like every other driver. Turning in place is never blocked.
//
//  Also does single rotations (scan_turn) for  R,<deg>  and for auto mode.
// ============================================================================
#include "config.h"
#include "state.h"
#include "ultrasonic.h"
#include "settings.h"

enum ScanState : uint8_t
{
    SC_IDLE,
    SC_SETTLE, // standing still, waiting for fresh readings
    SC_TURN    // rotating
};

static ScanState sc_state = SC_IDLE;
static bool sc_full = false;        // true: full 360 scan, false: a single rotation
static uint8_t sc_i = 0;            // number of directions measured so far
static int8_t sc_dir = 1;           // +1 = turn left (counter-clockwise), -1 = turn right
static unsigned long sc_t0 = 0;     // when the current step began
static unsigned long sc_turn_ms = 0;
static uint16_t sc_id0 = 0;         // sensor reading id when we stopped
static uint16_t sc_cm[SCAN_N];      // distance per direction (MAX_CM when there was no echo)
static bool sc_result_ready = false;

static unsigned long sc_ms_for(int deg)
{
    return (unsigned long)abs(deg) * settings_turn_tenths() / 10UL;
}

// Rotate by deg degrees: positive = left, negative = right.
void scan_turn(int deg)
{
    if (deg == 0)
        return;
    sc_full = false;
    sc_dir = (deg > 0) ? 1 : -1;
    sc_turn_ms = sc_ms_for(deg);
    sc_t0 = millis();
    sc_state = SC_TURN;
}

// Start a full 360-degree scan.
void scan_start()
{
    sc_full = true;
    sc_i = 0;
    sc_state = SC_SETTLE;
    sc_t0 = millis();
    sc_id0 = us_reading_id();
}

void scan_cancel() { sc_state = SC_IDLE; }
bool scan_active() { return sc_state != SC_IDLE; }

// True once after a full scan finished (comms uses it to send the result).
bool scan_take_result()
{
    bool r = sc_result_ready;
    sc_result_ready = false;
    return r;
}

// Wheel speeds (percent) wanted by the scan. Call every loop while scan_active().
void scan_update(int &left, int &right)
{
    unsigned long now = millis();
    left = 0;
    right = 0;

    switch (sc_state)
    {
    case SC_IDLE:
        break;

    case SC_SETTLE:
        // wait until the tank is still AND the sensor's median filter holds 3 fresh pings
        if (now - sc_t0 >= SCAN_SETTLE_MS && (uint16_t)(us_reading_id() - sc_id0) >= 3)
        {
            uint16_t d = us_cm();
            sc_cm[sc_i] = (d == NOECHO) ? MAX_CM : d;
            sc_i++;
            sc_dir = 1;
            sc_turn_ms = sc_ms_for(SCAN_STEP_DEG);
            sc_t0 = now;
            sc_state = SC_TURN; // after the last reading this completes the circle
        }
        break;

    case SC_TURN:
        if (now - sc_t0 >= sc_turn_ms)
        {
            if (sc_full && sc_i < SCAN_N)
            {
                sc_state = SC_SETTLE;
                sc_t0 = now;
                sc_id0 = us_reading_id();
            }
            else
            {
                if (sc_full)
                    sc_result_ready = true;
                sc_state = SC_IDLE;
            }
            break;
        }
        // left turn: left track backward, right track forward
        left = -sc_dir * SCAN_SPEED_PCT;
        right = sc_dir * SCAN_SPEED_PCT;
        break;
    }
}

// ----------------------------------------------------------- reading results
uint16_t scan_cm_at(uint8_t i) { return sc_cm[i]; }

// Index of the most open direction: widest opening (smoothed with both
// neighbours, wrapping round), with a small bias toward turning less.
uint8_t scan_best_index()
{
    uint8_t best = 0;
    int bestScore = -10000;
    for (uint8_t i = 0; i < SCAN_N; i++)
    {
        int l = sc_cm[(i + SCAN_N - 1) % SCAN_N];
        int r = sc_cm[(i + 1) % SCAN_N];
        int away = (i < SCAN_N - i) ? i : SCAN_N - i; // steps away from straight ahead
        int score = (int)sc_cm[i] * 2 + l + r - away * 6;
        if (score > bestScore)
        {
            bestScore = score;
            best = i;
        }
    }
    return best;
}

// Shortest way to face "angleLeft" degrees to the left: -179..180 (negative = turn right)
int scan_shortest_turn(int angleLeft)
{
    return (angleLeft > 180) ? angleLeft - 360 : angleLeft;
}
