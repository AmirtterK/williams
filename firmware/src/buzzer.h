#pragma once
// ============================================================================
//  buzzer.h  -  horn (hold button in the app) and non-blocking beep patterns
//  Written for an ACTIVE buzzer (it beeps by itself when powered).
//
//  B,<0..5> from the app plays one of the patterns below (stored in flash).
//  A pattern is a list of ON, OFF, ON, OFF ... times in units of 10 ms and
//  ends with 0. Add your own by copying one line and adding it to BZ_PATTERNS.
// ============================================================================
#include <avr/pgmspace.h>
#include "config.h"

static const uint8_t BZ_SHORT[] PROGMEM = {12, 0};
static const uint8_t BZ_DOUBLE[] PROGMEM = {12, 10, 12, 0};                 // "found me"
static const uint8_t BZ_TRIPLE[] PROGMEM = {12, 10, 12, 10, 12, 0};
static const uint8_t BZ_LONG[] PROGMEM = {80, 0};
static const uint8_t BZ_ALARM[] PROGMEM = {8, 6, 8, 6, 8, 6, 8, 6, 8, 6, 8, 6, 8, 0};
static const uint8_t BZ_SOS[] PROGMEM = {6, 6, 6, 6, 6, 18, 20, 6, 20, 6, 20, 18, 6, 6, 6, 6, 6, 0};

#define BUZZER_PATTERN_COUNT 6
static const uint8_t *const BZ_PATTERNS[BUZZER_PATTERN_COUNT] PROGMEM = {
    BZ_SHORT, BZ_DOUBLE, BZ_TRIPLE, BZ_LONG, BZ_ALARM, BZ_SOS};

static bool buzzer_horn_on = false;
static uint8_t buzzer_beeps_left = 0; // beeps still to play
static bool buzzer_beep_high = false;
static unsigned long buzzer_next_ms = 0;

static const uint8_t *bz_pat = nullptr; // pattern being played (flash address)
static uint8_t bz_idx = 0;
static unsigned long bz_until = 0;

void buzzer_begin()
{
    pinMode(PIN_BUZZER, OUTPUT);
    digitalWrite(PIN_BUZZER, LOW);
}

void buzzer_horn(bool on) { buzzer_horn_on = on; }

// n short beeps, played in the background
void buzzer_beep(uint8_t n)
{
    buzzer_beeps_left = n;
    buzzer_beep_high = false;
    buzzer_next_ms = 0;
}

// play pattern id (0..BUZZER_PATTERN_COUNT-1); a new one replaces a running one
void buzzer_pattern(uint8_t id)
{
    if (id >= BUZZER_PATTERN_COUNT)
        return;
    bz_pat = (const uint8_t *)pgm_read_word(&BZ_PATTERNS[id]);
    bz_idx = 0;
    bz_until = millis() + (unsigned long)pgm_read_byte(bz_pat) * 10UL;
}

static bool bz_pattern_on()
{
    if (!bz_pat)
        return false;
    unsigned long now = millis();
    if ((long)(now - bz_until) >= 0)
    {
        bz_idx++;
        uint8_t d = pgm_read_byte(bz_pat + bz_idx);
        if (d == 0)
        {
            bz_pat = nullptr;
            return false;
        }
        bz_until = now + (unsigned long)d * 10UL;
    }
    return (bz_idx % 2) == 0; // even steps are ON
}

void buzzer_tick()
{
    unsigned long now = millis();
    if (buzzer_beeps_left > 0 && now >= buzzer_next_ms)
    {
        buzzer_beep_high = !buzzer_beep_high;
        buzzer_next_ms = now + 120; // 120 ms on, 120 ms off
        if (!buzzer_beep_high)
            buzzer_beeps_left--;
    }
    bool pat = bz_pattern_on();
    digitalWrite(PIN_BUZZER, (buzzer_horn_on || buzzer_beep_high || pat) ? HIGH : LOW);
}
