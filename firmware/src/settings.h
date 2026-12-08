#pragma once
// ============================================================================
//  settings.h  -  the few numbers that must survive a power-off (EEPROM)
//
//  Right now that is one number: how long the tank needs to rotate one degree
//  (in 0.1 ms units). The app calibrates it:  R,360  to test,  C,<n>  to save.
// ============================================================================
#include <EEPROM.h>
#include "config.h"

#define SETTINGS_MAGIC 0xA7
#define TURN_TENTHS_MIN 20  // 2.0 ms per degree
#define TURN_TENTHS_MAX 400 // 40.0 ms per degree

struct Settings
{
    uint8_t magic;
    uint16_t turnTenths;
};

static uint16_t turn_tenths = TURN_TENTHS_DEFAULT;

void settings_begin()
{
    Settings s;
    EEPROM.get(0, s);
    if (s.magic == SETTINGS_MAGIC && s.turnTenths >= TURN_TENTHS_MIN && s.turnTenths <= TURN_TENTHS_MAX)
        turn_tenths = s.turnTenths;
}

// 0.1 ms of rotation time per degree
uint16_t settings_turn_tenths() { return turn_tenths; }

void settings_set_turn(int tenths)
{
    turn_tenths = (uint16_t)constrain(tenths, TURN_TENTHS_MIN, TURN_TENTHS_MAX);
    Settings s;
    s.magic = SETTINGS_MAGIC;
    s.turnTenths = turn_tenths;
    EEPROM.put(0, s); // put() only writes bytes that changed, so repeated saves do not wear it
}
