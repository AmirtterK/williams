#pragma once
// ============================================================================
//  state.h  -  shared robot state (who drives, last command, link health)
// ============================================================================
#include <Arduino.h>

enum RobotMode : uint8_t
{
    MODE_MANUAL = 0, // phone drives (tilt / buttons / joystick)
    MODE_AUTO = 1,   // the tank drives itself (see autonomy.h)
    MODE_RL = 2      // an external policy drives through the same M,l,r command
};

// Bit flags reported in telemetry
#define FLAG_LIMITING 1   // obstacle ahead is reducing the forward speed
#define FLAG_NOECHO 2     // sensor got no echo (open space or a soft obstacle)
#define FLAG_SCANNING 4   // auto mode is rotating to look for a way out
#define FLAG_GOV_OFF 8    // obstacle protection switched off from the app

struct RobotState
{
    RobotMode mode = MODE_MANUAL;
    int8_t cmdL = 0;            // last commanded left  speed, -100..100 %
    int8_t cmdR = 0;            // last commanded right speed, -100..100 %
    unsigned long lastCmdMs = 0; // last M,l,r packet
    unsigned long lastRxMs = 0;  // last byte-line of any kind from the phone
};

RobotState robot;
