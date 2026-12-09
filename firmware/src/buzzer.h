#pragma once
// ============================================================================
//  buzzer.h  -  horn, held beep patterns and short background beeps
//  Written for an ACTIVE buzzer (it beeps by itself when powered).
//
//  HOLD LOGIC (this is what stops a buzzer from ever getting stuck on):
//    H,1   horn on     - the phone repeats it ~5x/s while the button is held
//    B,<n> pattern n   - repeats too; the pattern LOOPS while it keeps arriving
//    H,0 / X / P       - silence right away
//  If the refreshes stop for BUZZER_HOLD_MS (finger lifted but the release was
//  lost, Bluetooth dropped, app closed) the tank goes quiet on its own.
//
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

// horn (hold)
static bool horn_active = false;
static unsigned long horn_until = 0;

// background beeps (link lost, boxed in)
static uint8_t buzzer_beeps_left = 0; // beeps still to play
static bool buzzer_beep_high = false;
static unsigned long buzzer_next_ms = 0;

// pattern player
static const uint8_t *bz_pat = nullptr; // pattern being played (flash address)
static uint8_t bz_idx = 0;
static unsigned long bz_until = 0;

// held pattern (loops while refreshed)
static bool loop_active = false;
static uint8_t loop_id = 0;
static unsigned long loop_until = 0;
static bool gap_active = false;
static unsigned long gap_until = 0;

void buzzer_begin()
{
    pinMode(PIN_BUZZER, OUTPUT);
    digitalWrite(PIN_BUZZER, LOW);
}

// Horn: on = (re)arm the dead-man timer, off = silent now.
void buzzer_horn(bool on)
{
    if (on)
    {
        horn_active = true;
        horn_until = millis() + BUZZER_HOLD_MS;
    }
    else
    {
        horn_active = false;
    }
}

// n short beeps, played in the background
void buzzer_beep(uint8_t n)
{
    buzzer_beeps_left = n;
    buzzer_beep_high = false;
    buzzer_next_ms = 0;
}

static void bz_start(uint8_t id)
{
    bz_pat = (const uint8_t *)pgm_read_word(&BZ_PATTERNS[id]);
    bz_idx = 0;
    bz_until = millis() + (unsigned long)pgm_read_byte(bz_pat) * 10UL;
}

// Held pattern: call on every B,<id> line. Starts it, keeps it looping, and
// re-arms the dead-man timer. A different id switches to the new pattern.
void buzzer_hold_pattern(uint8_t id)
{
    if (id >= BUZZER_PATTERN_COUNT)
        return;
    if (!loop_active || loop_id != id)
    {
        loop_active = true;
        loop_id = id;
        gap_active = false;
        bz_start(id);
    }
    loop_until = millis() + BUZZER_HOLD_MS;
}

// Everything quiet, right now (X command, P stop, release).
void buzzer_silence()
{
    horn_active = false;
    loop_active = false;
    gap_active = false;
    bz_pat = nullptr;
    buzzer_beeps_left = 0;
    buzzer_beep_high = false;
    digitalWrite(PIN_BUZZER, LOW);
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

    // dead-man timers: no refresh from the phone -> quiet
    if (horn_active && (long)(now - horn_until) >= 0)
        horn_active = false;
    if (loop_active && (long)(now - loop_until) >= 0)
    {
        loop_active = false;
        gap_active = false;
        bz_pat = nullptr;
    }

    if (buzzer_beeps_left > 0 && now >= buzzer_next_ms)
    {
        buzzer_beep_high = !buzzer_beep_high;
        buzzer_next_ms = now + 120; // 120 ms on, 120 ms off
        if (!buzzer_beep_high)
            buzzer_beeps_left--;
    }

    bool pat = bz_pattern_on();

    // a held pattern that finished: short gap, then play it again
    if (loop_active && !bz_pat)
    {
        if (!gap_active)
        {
            gap_active = true;
            gap_until = now + BUZZER_LOOP_GAP_MS;
        }
        else if ((long)(now - gap_until) >= 0)
        {
            gap_active = false;
            bz_start(loop_id);
        }
    }

    digitalWrite(PIN_BUZZER, (horn_active || buzzer_beep_high || pat) ? HIGH : LOW);
}
