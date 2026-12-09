#pragma once
// ============================================================================
//  mathlite.h  -  integer sine / cosine (no floating point = smaller flash)
//  Degrees in, -100..100 out.
// ============================================================================
#include <Arduino.h>

static int isin(int deg)
{
    static const int8_t T[19] PROGMEM = {0, 9, 17, 26, 34, 42, 50, 57, 64, 71, 77, 82, 87, 91, 94, 97, 98, 100, 100};
    int d = deg % 360;
    if (d < 0)
        d += 360;
    int sign = 1;
    if (d >= 180)
    {
        d -= 180;
        sign = -1;
    }
    if (d > 90)
        d = 180 - d;
    return sign * (int8_t)pgm_read_byte(&T[d / 5]);
}

static int icos(int deg) { return isin(deg + 90); }
