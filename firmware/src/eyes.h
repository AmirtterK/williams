#pragma once
// ============================================================================
//  eyes.h  -  the OLED eyes: player, idle behaviour and the zzz sleep
//
//  All 33 emotes live in emotes.h; shared drawing code is in eyes_core.h.
//
//  Nothing here blocks. eyes_tick() draws at most ONE frame per call, so the
//  obstacle sensor, the motor failsafe and Bluetooth keep running while the
//  eyes animate.
//
//  Idle behaviour
//    * random blink every few seconds
//    * after EYE_SLEEP_AFTER_MS (10 s) without activity the eyes droop and a
//      "z Z Z" floats up, repeating until something wakes the tank
//    * activity = a drive command, an emote, a mode change, the horn, or the
//      tank driving itself in auto mode (see eyes_activity / eyes_touch)
// ============================================================================
#include "config.h"
#include "oled.h"
#include "eyes_core.h"
#include "emotes.h"

// -------------------------------------------------------------- the player
static uint8_t eyes_cur = EMOTE_CENTER;
static bool eyes_running = false;
static uint8_t eyes_queue[6];
static uint8_t eyes_qlen = 0;
static uint8_t eyes_qpos = 0;
static bool eyes_asleep_flag = false;
static unsigned long eyes_last_activity = 0;
static unsigned long eyes_next_idle_blink = 0;

// Draw one frame of the running emote. Returns true when it is finished.
static bool eyes_frame()
{
    uint8_t s = eyes_step++;
    switch (eyes_cur)
    {
    case EMOTE_WAKEUP:      return em_wakeup(s);
    case EMOTE_CENTER:      return em_center(s);
    case EMOTE_LOOK_RIGHT:  return em_look_right(s);
    case EMOTE_LOOK_LEFT:   return em_look_left(s);
    case EMOTE_BLINK:       return em_blink(s);
    case EMOTE_BLINK_FAST:  return em_blink_fast(s);
    case EMOTE_HAPPY:       return em_happy(s);
    case EMOTE_SLEEP:       return em_sleep(s);
    case EMOTE_LOOK_AROUND: return em_look_around(s);

    case EMOTE_ANGRY:       return em_angry(s);
    case EMOTE_SAD:         return em_sad(s);
    case EMOTE_LOVE:        return em_love(s);
    case EMOTE_SURPRISED:   return em_surprised(s);
    case EMOTE_WINK:        return em_wink(s);
    case EMOTE_SLEEPY:      return em_sleepy(s);
    case EMOTE_DIZZY:       return em_dizzy(s);
    case EMOTE_GLIDE:       return em_glide(s);
    case EMOTE_BOUNCE:      return em_bounce(s);
    case EMOTE_STARS:       return em_stars(s);
    case EMOTE_SUSPICIOUS:  return em_suspicious(s);
    case EMOTE_KNOCKED_OUT: return em_knocked_out(s);

    case EMOTE_GLITCH:      return em_glitch(s);
    case EMOTE_SHY:         return em_shy(s);
    case EMOTE_CRYING:      return em_crying(s);
    case EMOTE_COOL:        return em_cool(s);
    case EMOTE_SCANNER:     return em_scanner(s);
    case EMOTE_HEARTBEAT:   return em_heartbeat(s);
    case EMOTE_LAUGH:       return em_laugh(s);
    case EMOTE_EYE_ROLL:    return em_eye_roll(s);
    case EMOTE_DERP:        return em_derp(s);
    case EMOTE_THINKING:    return em_thinking(s);
    case EMOTE_KISSES:      return em_kisses(s);
    case EMOTE_EXCITED:     return em_excited(s);
    }
    return true;
}

static void eyes_start(uint8_t e)
{
    if (e >= EMOTE_COUNT)
        e = EMOTE_LOOK_AROUND; // old behaviour: an unknown index plays the saccades
    if (eyes_inverted)         // an interrupted glitch must not leave the screen inverted
    {
        display.invertDisplay(false);
        eyes_inverted = false;
    }
    eyes_cur = e;
    eyes_step = 0;
    eyes_running = true;
    eyes_next_ms = 0;
    eyes_sleep_loop = false;
    eyes_asleep_flag = (e == EMOTE_SLEEP);
    display.clearDisplay();
    reset_eye_geometry();
}

// ------------------------------------------------------------------ public API

// Play an emote right now (drops whatever was playing or queued).
void eyes_play(uint8_t e)
{
    eyes_qlen = 0;
    eyes_qpos = 0;
    eyes_start(e);
}

// Play an emote after the current one (and anything already queued) finishes.
void eyes_queue_emote(uint8_t e)
{
    if (!eyes_running && eyes_qpos >= eyes_qlen)
    {
        eyes_start(e);
        return;
    }
    if (eyes_qlen < sizeof(eyes_queue))
        eyes_queue[eyes_qlen++] = e;
}

void eyes_play_sequence(const uint8_t *seq, uint8_t n)
{
    if (n == 0)
        return;
    eyes_play(seq[0]);
    for (uint8_t i = 1; i < n; i++)
        eyes_queue_emote(seq[i]);
}

bool eyes_busy() { return eyes_running || eyes_qpos < eyes_qlen; }
bool eyes_asleep() { return eyes_asleep_flag; }

// Fall asleep right now: droop, then "z Z Z" repeating until eyes_activity().
void eyes_sleep_now()
{
    eyes_play(EMOTE_SLEEPY);
    eyes_sleep_loop = true;
    eyes_asleep_flag = true;
}

// Remember that something happened (keeps the eyes from falling asleep).
void eyes_touch() { eyes_last_activity = millis(); }

// Something happened that deserves an awake tank: wake up if sleeping.
void eyes_activity()
{
    eyes_last_activity = millis();
    if (eyes_asleep_flag)
    {
        static const uint8_t wake[2] = {EMOTE_WAKEUP, EMOTE_CENTER};
        eyes_play_sequence(wake, 2);
    }
}

void eyes_begin()
{
    randomSeed(analogRead(A0)); // A0 is not wired, so it is a decent noise source
    reset_eye_geometry();
    eyes_last_activity = millis();
    eyes_next_idle_blink = millis() + random(EYE_BLINK_MIN_MS, EYE_BLINK_MAX_MS);
    static const uint8_t boot[2] = {EMOTE_WAKEUP, EMOTE_CENTER};
    eyes_play_sequence(boot, 2);
}

// Call from loop() as often as possible. Draws at most one frame (~23 ms).
void eyes_tick()
{
    unsigned long now = millis();

    if (eyes_running)
    {
        if (now < eyes_next_ms)
            return;
        eyes_next_ms = now;
        if (eyes_frame())
        {
            eyes_running = false;
            // back to neutral eyes, unless something is queued or the emote
            // already ended on neutral eyes / a closed slit
            bool keeps = (eyes_cur == EMOTE_CENTER || eyes_cur == EMOTE_LOOK_RIGHT ||
                          eyes_cur == EMOTE_LOOK_LEFT || eyes_cur == EMOTE_SLEEP);
            if (!keeps && eyes_qpos >= eyes_qlen)
                center_eyes(true);
        }
        return;
    }

    if (eyes_qpos < eyes_qlen)
    {
        uint8_t e = eyes_queue[eyes_qpos++];
        if (eyes_qpos >= eyes_qlen)
        {
            eyes_qlen = 0;
            eyes_qpos = 0;
        }
        eyes_start(e);
        return;
    }

    if (eyes_asleep_flag)
        return;

    if (EYE_SLEEP_AFTER_MS > 0 && now - eyes_last_activity > EYE_SLEEP_AFTER_MS)
    {
        eyes_sleep_now();
        return;
    }

    if (EYES_IDLE_BLINK && now >= eyes_next_idle_blink)
    {
        eyes_play(EMOTE_BLINK);
        eyes_next_idle_blink = now + random(EYE_BLINK_MIN_MS, EYE_BLINK_MAX_MS);
    }
}
