#pragma once
// ============================================================================
//  emotes.h  -  ALL 33 emotes in one file
//
//   classic   0 WAKEUP  1 CENTER  2 LOOK_RIGHT  3 LOOK_LEFT  4 BLINK  5 BLINK_FAST
//             6 HAPPY   7 SLEEP   8 LOOK_AROUND
//   moods     9 ANGRY  10 SAD  11 LOVE  12 SURPRISED  13 WINK  14 SLEEPY (zzz)
//            15 DIZZY  16 GLIDE  17 BOUNCE  18 STARS  19 SUSPICIOUS  20 KNOCKED_OUT
//   fun      21 GLITCH  22 SHY  23 CRYING  24 COOL  25 SCANNER  26 HEARTBEAT
//            27 LAUGH   28 EYE_ROLL  29 DERP  30 THINKING  31 KISSES  32 EXCITED
//
//  An emote is a function  bool em_xxx(uint8_t step)  that draws ONE frame and
//  returns true when it is finished. eyes.h (the player) calls it once per
//  loop() pass, so no emote ever blocks the tank.
//  Pattern: draw a frame, call eyes_hold(ms) for the pause before the next
//  one. To hold the last picture, put the hold on the last drawn frame and let
//  the next frame just return true.
//
//  To add an emote: write em_yours() here, add EMOTE_YOURS to the enum in
//  eyes_core.h (and raise EMOTE_COUNT), add one case in eyes_frame() in eyes.h.
// ============================================================================
#include "eyes_core.h"
// ============================================================================
//  emotes_classic.h  -  emotes 0..8 (the original nine, same look as before)
//
//    0 WAKEUP        eyes open from a slit
//    1 CENTER        neutral eyes
//    2 LOOK_RIGHT    big eye glances right, holds 1 s, comes back
//    3 LOOK_LEFT     big eye glances left,  holds 1 s, comes back
//    4 BLINK         slow blink
//    5 BLINK_FAST    fast, deep blink
//    6 HAPPY         lower lids rise ("^ ^"), holds 1 s
//    7 SLEEP         closed slit
//    8 LOOK_AROUND   20 quick random saccades
//
//  Based on the Intellar "oled_eye_display" animations.
//  Every function draws ONE frame for step s and returns true on the last one.
// ============================================================================

// 0: eyes open from a slit
static bool em_wakeup(uint8_t s)
{
    if (s == 0)
    {
        left_eye_height = 2;
        right_eye_height = 2;
        draw_eyes(true);
        return false;
    }
    int h = (s - 1) * 2;
    left_eye_height = h;
    right_eye_height = h;
    draw_eyes(true);
    return h >= ref_eye_height;
}

// 1: neutral eyes
static bool em_center(uint8_t)
{
    center_eyes(true);
    return true;
}

// 4 / 5: blink(speed) - draw, shrink 3x, grow 3x
static bool blink_frame(int speed, uint8_t s)
{
    if (s == 0)
    {
        draw_eyes(true);
        return false;
    }
    if (s <= 3)
    {
        left_eye_height -= speed;
        right_eye_height -= speed;
    }
    else
    {
        left_eye_height += speed;
        right_eye_height += speed;
    }
    draw_eyes(true);
    return s >= 6;
}
static bool em_blink(uint8_t s) { return blink_frame(10, s); }
static bool em_blink_fast(uint8_t s) { return blink_frame(20, s); }

// 2 / 3: move_big_eye(direction)  (+1 right, -1 left)
static bool big_eye_frame(int dir, uint8_t s)
{
    const int move = 2;
    const int over = 1;
    const int blinkAmp = 5;

    if (s < 6) // glance out: 3 frames shrinking, 3 frames growing
    {
        int dh = (s < 3) ? -blinkAmp : blinkAmp;
        left_eye_x += move * dir;
        right_eye_x += move * dir;
        left_eye_height += dh;
        right_eye_height += dh;
        if (dir > 0)
        {
            right_eye_height += over;
            right_eye_width += over;
        }
        else
        {
            left_eye_height += over;
            left_eye_width += over;
        }
        draw_eyes(true);
        if (s == 5)
            eyes_hold(1000); // hold the glance for 1 s
        return false;
    }
    if (s < 12) // glance back
    {
        int dh = (s < 9) ? -blinkAmp : blinkAmp;
        left_eye_x -= move * dir;
        right_eye_x -= move * dir;
        left_eye_height += dh;
        right_eye_height += dh;
        if (dir > 0)
        {
            right_eye_height -= over;
            right_eye_width -= over;
        }
        else
        {
            left_eye_height -= over;
            left_eye_width -= over;
        }
        draw_eyes(true);
        return false;
    }
    center_eyes(true);
    return true;
}
static bool em_look_right(uint8_t s) { return big_eye_frame(1, s); }
static bool em_look_left(uint8_t s) { return big_eye_frame(-1, s); }

// 6: happy_eye - black triangles slide up over the lower half of each eye
static int happy_offset = 0;
static bool em_happy(uint8_t s)
{
    if (s == 0)
    {
        center_eyes(false);
        happy_offset = ref_eye_height / 2;
        return false;
    }
    if (s <= 10)
    {
        display.fillTriangle(left_eye_x - left_eye_width / 2 - 1, left_eye_y + happy_offset,
                             left_eye_x + left_eye_width / 2 + 1, left_eye_y + 5 + happy_offset,
                             left_eye_x - left_eye_width / 2 - 1, left_eye_y + left_eye_height + happy_offset,
                             BLACK_);
        display.fillTriangle(right_eye_x + right_eye_width / 2 + 1, right_eye_y + happy_offset,
                             right_eye_x - left_eye_width / 2 - 1, right_eye_y + 5 + happy_offset,
                             right_eye_x + right_eye_width / 2 + 1, right_eye_y + right_eye_height + happy_offset,
                             BLACK_);
        happy_offset -= 2;
        show();
        if (s == 10)
            eyes_hold(1000); // hold the smile for 1 s
        return false;
    }
    return true;
}

// 7: closed slit
static bool em_sleep(uint8_t)
{
    left_eye_height = 2;
    right_eye_height = 2;
    draw_eyes(true);
    return true;
}

// 8: 20 x (saccade, then the opposite saccade). Each saccade is 2 frames.
static int8_t sac_dx = 0;
static int8_t sac_dy = 0;
static bool em_look_around(uint8_t s)
{
    const int ampX = 8;
    const int ampY = 6;
    const int blinkAmp = 8;

    if (s == 0)
    {
        center_eyes(true);
        return false;
    }
    uint8_t idx = s - 1;
    uint8_t iter = idx / 4;
    uint8_t phase = idx % 4;
    if (iter >= 20)
        return true;
    if (phase == 0)
    {
        sac_dx = random(-1, 2);
        sac_dy = random(-1, 2);
    }
    int dx = (phase < 2) ? sac_dx : -sac_dx;
    int dy = (phase < 2) ? sac_dy : -sac_dy;

    left_eye_x += ampX * dx;
    right_eye_x += ampX * dx;
    left_eye_y += ampY * dy;
    right_eye_y += ampY * dy;
    int dh = (phase % 2 == 0) ? -blinkAmp : blinkAmp;
    left_eye_height += dh;
    right_eye_height += dh;
    draw_eyes(true);
    return false;
}

// ============================================================================
//  emotes_mood.h  -  emotes 9..20
//
//    9 ANGRY   10 SAD   11 LOVE   12 SURPRISED   13 WINK   14 SLEEPY (zzz)
//   15 DIZZY   16 GLIDE   17 BOUNCE   18 STARS   19 SUSPICIOUS   20 KNOCKED_OUT
//
//  Pattern used everywhere: draw one frame, call eyes_hold(ms) for the pause
//  before the next one. To "hold" the last picture, put the hold on the last
//  drawn frame and let the next frame just return true.
// ============================================================================

// 9: brows come down, then the eyes shake
static bool em_angry(uint8_t s)
{
    if (s < 7)
    {
        eyes_at(0, 0);
        lids(0, 0, s * 3, true);
        show();
        eyes_hold(30);
        return false;
    }
    if (s < 17)
    {
        int dx = (s % 2) ? 2 : -2;
        eyes_at(dx, 0);
        lids(dx, 0, 18, true);
        show();
        eyes_hold(s == 16 ? 300 : 35);
        return false;
    }
    return true;
}

// 10: droopy brows and a falling tear
static bool em_sad(uint8_t s)
{
    if (s < 5)
    {
        eyes_at(0, 0);
        lids(0, 0, s * 4, false);
        show();
        eyes_hold(40);
        return false;
    }
    if (s < 15)
    {
        eyes_at(0, 0);
        lids(0, 0, 16, false);
        display.fillCircle(EYE_LX - 10, 54 + (s - 5), 2, WHITE_);
        show();
        eyes_hold(s == 14 ? 500 : 60);
        return false;
    }
    return true;
}

// 11: pulsing heart eyes (4 heartbeats)
static bool em_love(uint8_t s)
{
    if (s >= 40)
        return true;
    uint8_t i = s % 10;
    int r = (i < 5) ? 8 + i : 12 - (i - 5);
    display.clearDisplay();
    draw_heart(EYE_LX, 26, r);
    draw_heart(EYE_RX, 26, r);
    show();
    eyes_hold(i == 9 ? 80 : 15);
    return false;
}

// 12: round wide eyes with darting pupils
static bool em_surprised(uint8_t s)
{
    static const int8_t look[5] PROGMEM = {-6, 6, -6, 6, 0};
    if (s < 8)
    {
        int r = 6 + s * 2;
        display.clearDisplay();
        display.fillCircle(EYE_LX, EYE_Y, r, WHITE_);
        display.fillCircle(EYE_RX, EYE_Y, r, WHITE_);
        if (r > 10)
        {
            display.fillCircle(EYE_LX, EYE_Y, r / 3, BLACK_);
            display.fillCircle(EYE_RX, EYE_Y, r / 3, BLACK_);
        }
        show();
        eyes_hold(15);
        return false;
    }
    if (s < 13)
    {
        int l = (int8_t)pgm_read_byte(&look[s - 8]);
        display.clearDisplay();
        display.fillCircle(EYE_LX, EYE_Y, 20, WHITE_);
        display.fillCircle(EYE_RX, EYE_Y, 20, WHITE_);
        display.fillCircle(EYE_LX + l, EYE_Y, 6, BLACK_);
        display.fillCircle(EYE_RX + l, EYE_Y, 6, BLACK_);
        show();
        eyes_hold(250);
        return false;
    }
    return true;
}

// 13: the right eye closes and opens
static bool em_wink(uint8_t s)
{
    if (s < 7)
    {
        eyes_at(0, 0, 40, 40 - s * 6);
        show();
        eyes_hold(s == 6 ? 450 : 15);
        return false;
    }
    if (s < 14)
    {
        eyes_at(0, 0, 40, 4 + (s - 7) * 6);
        show();
        eyes_hold(15);
        return false;
    }
    return true;
}

// 14: eyes droop, "z Z Z" float up, then wake up.
// When eyes_sleep_loop is set (idle sleep) the zzz repeats until something wakes the tank.
static bool em_sleepy(uint8_t s)
{
    const uint8_t DROOP = 9;
    const uint8_t ZFR = 24;
    if (s < DROOP)
    {
        int h = 40 - s * 4;
        eyes_at(0, (40 - h) / 4, h, h);
        show();
        eyes_hold(35);
        return false;
    }
    if (s < DROOP + ZFR)
    {
        uint8_t f = s - DROOP;
        eyes_at(0, 8, 6, 6);
        display.setTextColor(WHITE_);
        for (int i = 0; i < 3; i++)
        {
            int zy = 30 - i * 9 - f / 2;
            if (zy >= 0)
            {
                display.setTextSize(i + 1);
                display.setCursor(94 + i * 8, zy);
                display.print(i == 0 ? "z" : "Z");
            }
        }
        display.setTextSize(1);
        show();
        eyes_hold(80);
        if (eyes_sleep_loop && s == DROOP + ZFR - 1)
            eyes_step = DROOP; // start the zzz again
        return false;
    }
    uint8_t w = s - (DROOP + ZFR); // wake up: eyes open again
    if (w < 6)
    {
        int h = 6 + w * 6;
        eyes_at(0, 0, h, h);
        show();
        eyes_hold(20);
        return false;
    }
    return true;
}

// 15: spinning spiral eyes
static bool em_dizzy(uint8_t s)
{
    if (s >= 28)
        return true;
    display.clearDisplay();
    spiral(EYE_LX, EYE_Y, s * 29);
    spiral(EYE_RX, EYE_Y, -(int)s * 29);
    show();
    eyes_hold(25);
    return false;
}

// 16: smooth glide left, right, up, down
static bool em_glide(uint8_t s)
{
    static const int8_t tx[6] PROGMEM = {-14, 14, 0, 0, -10, 0};
    static const int8_t ty[6] PROGMEM = {0, 0, -8, 8, 4, 0};
    static int cx, cy;
    static uint8_t ti;
    if (s == 0)
    {
        cx = 0;
        cy = 0;
        ti = 0;
    }
    if (ti >= 6)
        return true;
    step_toward(cx, (int8_t)pgm_read_byte(&tx[ti]), 2);
    step_toward(cy, (int8_t)pgm_read_byte(&ty[ti]), 2);
    eyes_at(cx, cy);
    show();
    if (cx == (int8_t)pgm_read_byte(&tx[ti]) && cy == (int8_t)pgm_read_byte(&ty[ti]))
    {
        eyes_hold(250);
        ti++;
    }
    else
        eyes_hold(8);
    return false;
}

// happy "^ ^" eyes (used by BOUNCE and KISSES). Does not clear or show.
static void happy_eyes_draw(int dy)
{
    const int cxs[2] = {EYE_LX, EYE_RX};
    for (int e = 0; e < 2; e++)
        for (int t = -2; t <= 2; t++)
        {
            display.drawLine(cxs[e] - 14, EYE_Y + 8 + dy + t, cxs[e], EYE_Y - 8 + dy + t, WHITE_);
            display.drawLine(cxs[e], EYE_Y - 8 + dy + t, cxs[e] + 14, EYE_Y + 8 + dy + t, WHITE_);
        }
}

// 17: happy ^ ^ eyes with a little cat mouth, bouncing
static bool em_bounce(uint8_t s)
{
    static const int8_t b[7] PROGMEM = {0, -3, -6, -3, 0, 2, 0};
    if (s >= 21)
        return true;
    int dy = (int8_t)pgm_read_byte(&b[s % 7]);
    display.clearDisplay();
    happy_eyes_draw(dy);
    int my = 48 + dy;
    display.drawLine(56, my, 60, my + 4, WHITE_);
    display.drawLine(60, my + 4, 64, my, WHITE_);
    display.drawLine(64, my, 68, my + 4, WHITE_);
    display.drawLine(68, my + 4, 72, my, WHITE_);
    show();
    eyes_hold(s == 20 ? 300 : 40);
    return false;
}

// 18: twinkling star eyes
static bool em_stars(uint8_t s)
{
    if (s >= 42)
        return true;
    uint8_t i = s % 14;
    int r = (i < 7) ? 6 + i * 2 : 18 - (i - 7) * 2;
    display.clearDisplay();
    draw_star(EYE_LX, EYE_Y, r);
    draw_star(EYE_RX, EYE_Y, r);
    draw_star(8, 8, r / 3);
    draw_star(120, 56, r / 3);
    show();
    eyes_hold(18);
    return false;
}

// 19: flat half-lids and side glances
static bool em_suspicious(uint8_t s)
{
    static const int8_t look[6] PROGMEM = {0, -10, -10, 10, 10, 0};
    if (s < 5)
    {
        eyes_at(0, 0);
        display.fillRect(EYE_LX - 21, EYE_Y - 21, 42, s * 4, BLACK_);
        display.fillRect(EYE_RX - 21, EYE_Y - 21, 42, s * 4, BLACK_);
        show();
        eyes_hold(30);
        return false;
    }
    if (s < 11)
    {
        int l = (int8_t)pgm_read_byte(&look[s - 5]);
        eyes_at(l, 0);
        display.fillRect(EYE_LX + l - 21, EYE_Y - 21, 42, 16, BLACK_);
        display.fillRect(EYE_RX + l - 21, EYE_Y - 21, 42, 16, BLACK_);
        show();
        eyes_hold(350);
        return false;
    }
    return true;
}

// 20: X X eyes
static bool em_knocked_out(uint8_t s)
{
    if (s >= 6)
        return true;
    int k = 4 + s * 2;
    const int cxs[2] = {EYE_LX, EYE_RX};
    display.clearDisplay();
    for (int e = 0; e < 2; e++)
        for (int t = -1; t <= 1; t++)
        {
            display.drawLine(cxs[e] - k + t, EYE_Y - k, cxs[e] + k + t, EYE_Y + k, WHITE_);
            display.drawLine(cxs[e] + k + t, EYE_Y - k, cxs[e] - k + t, EYE_Y + k, WHITE_);
        }
    show();
    eyes_hold(s == 5 ? 700 : 25);
    return false;
}

// ============================================================================
//  emotes_fun.h  -  emotes 21..32
//
//   21 GLITCH   22 SHY   23 CRYING   24 COOL   25 SCANNER   26 HEARTBEAT
//   27 LAUGH    28 EYE_ROLL   29 DERP   30 THINKING   31 KISSES   32 EXCITED
// ============================================================================

// 21: the picture tears sideways and flashes
static bool em_glitch(uint8_t s)
{
    if (eyes_inverted)
    {
        display.invertDisplay(false);
        eyes_inverted = false;
    }
    if (s >= 18)
        return true;
    eyes_at(0, 0);
    if (s % 3 != 2)
        for (int j = 0; j < 3; j++)
            shift_page(random(0, 8), random(-14, 15));
    if (s == 6 || s == 12)
    {
        display.invertDisplay(true);
        eyes_inverted = true;
    }
    show();
    eyes_hold(45);
    return false;
}

// 22: squished eyes looking away, blush marks, a little heart floats up
static bool em_shy(uint8_t s)
{
    if (s >= 20)
        return true;
    int h = 40 - min((int)s, 12);
    eyes_at(-6, 2, h, h);
    for (int i = 0; i < 3; i++)
    {
        display.drawLine(EYE_LX - 20 + i * 6, 58, EYE_LX - 16 + i * 6, 53, WHITE_);
        display.drawLine(EYE_RX - 4 + i * 6, 58, EYE_RX + i * 6, 53, WHITE_);
    }
    int hy = 40 - s * 2;
    if (s > 8 && hy > 4)
        draw_heart(114, hy, 3);
    show();
    eyes_hold(60);
    return false;
}

// 23: droopy brows and streams of tears
static bool em_crying(uint8_t s)
{
    if (s >= 36)
        return true;
    int dy = (s % 6 < 3) ? 0 : 1;
    eyes_at(0, dy);
    lids(0, dy, 14, false);
    for (int i = 0; i < 3; i++)
    {
        int ty = 54 + ((s * 2 + i * 4) % 10);
        display.fillCircle(EYE_LX - 12 + i * 8, ty, 2, WHITE_);
        ty = 54 + ((s * 2 + i * 4 + 3) % 10);
        display.fillCircle(EYE_RX - 12 + i * 8, ty, 2, WHITE_);
    }
    show();
    eyes_hold(50);
    return false;
}

// 24: sunglasses drop in, a glint sweeps across, smirk
static void shades(int y, int glint)
{
    display.clearDisplay();
    display.fillRoundRect(EYE_LX - 22, y, 44, 26, 8, WHITE_);
    display.fillRoundRect(EYE_RX - 22, y, 44, 26, 8, WHITE_);
    display.fillRect(EYE_LX + 22, y + 6, EYE_RX - EYE_LX - 44, 4, WHITE_);
    display.drawLine(EYE_LX - 22, y + 6, 0, y + 3, WHITE_);
    display.drawLine(EYE_RX + 22, y + 6, 127, y + 3, WHITE_);
    if (glint >= 0)
    {
        display.drawLine(EYE_LX - 18 + glint, y + 4, EYE_LX - 24 + glint, y + 20, BLACK_);
        display.drawLine(EYE_LX - 17 + glint, y + 4, EYE_LX - 23 + glint, y + 20, BLACK_);
        display.drawLine(EYE_RX - 18 + glint, y + 4, EYE_RX - 24 + glint, y + 20, BLACK_);
        display.drawLine(EYE_RX - 17 + glint, y + 4, EYE_RX - 23 + glint, y + 20, BLACK_);
    }
    if (y >= 20)
    {
        display.drawLine(56, 57, 70, 57, WHITE_);
        display.drawLine(70, 57, 74, 54, WHITE_);
    }
}
static bool em_cool(uint8_t s)
{
    if (s < 13)
    {
        shades(-28 + s * 4, -1);
        show();
        eyes_hold(20);
        return false;
    }
    if (s < 24)
    {
        shades(20, 4 + (s - 13) * 3);
        show();
        eyes_hold(25);
        return false;
    }
    if (s == 24)
    {
        shades(20, -1);
        show();
        eyes_hold(600);
        return false;
    }
    return true;
}

// 25: slit "robot" eyes follow a sweeping bar
static bool em_scanner(uint8_t s)
{
    if (s >= 84)
        return true;
    uint8_t i = s % 42;
    int x = (i < 21) ? i * 6 : 124 - (i - 21) * 6;
    eyes_at((x - 64) / 6, 0, 10, 10);
    display.fillRect(x, 6, 3, 52, WHITE_);
    show();
    eyes_hold(10);
    return false;
}

// 26: scrolling ECG line and a pulsing heart
static bool em_heartbeat(uint8_t s)
{
    static const int8_t w[32] PROGMEM = {0, 0, 0, 0, 0, 0, -2, -3, -2, 0, 0, 0, 0, 0, 2, -22,
                                 20, 0, 0, 0, 0, 0, -3, -5, -6, -5, -3, 0, 0, 0, 0, 0};
    if (s >= 40)
        return true;
    int f = s * 2;
    display.clearDisplay();
    int px = 0, py = 32 + (int8_t)pgm_read_byte(&w[f % 32]);
    for (int x = 1; x < SCREEN_WIDTH; x++)
    {
        int y = 32 + (int8_t)pgm_read_byte(&w[(x + f) % 32]);
        display.drawLine(px, py, x, y, WHITE_);
        px = x;
        py = y;
    }
    draw_heart(112, 8, (f % 32 > 12 && f % 32 < 24) ? 4 : 3);
    show();
    eyes_hold(20);
    return false;
}

// 27:  > <  eyes and an open mouth, shaking
static bool em_laugh(uint8_t s)
{
    if (s >= 24)
        return true;
    int dy = (s % 2) ? 2 : -2;
    display.clearDisplay();
    thick_line(EYE_LX - 12, EYE_Y - 12 + dy, EYE_LX + 8, EYE_Y + dy);
    thick_line(EYE_LX + 8, EYE_Y + dy, EYE_LX - 12, EYE_Y + 12 + dy);
    thick_line(EYE_RX + 12, EYE_Y - 12 + dy, EYE_RX - 8, EYE_Y + dy);
    thick_line(EYE_RX - 8, EYE_Y + dy, EYE_RX + 12, EYE_Y + 12 + dy);
    display.fillCircle(EYE_LX - 16, EYE_Y + 18 + dy, 2, WHITE_);
    display.fillCircle(EYE_RX + 16, EYE_Y + 18 + dy, 2, WHITE_);
    display.fillRoundRect(52, 50 + dy, 24, 10, 4, WHITE_);
    show();
    eyes_hold(60);
    return false;
}

// 28: eyes circle around twice
static bool em_eye_roll(uint8_t s)
{
    if (s >= 36)
        return true;
    int a = s * 20;
    long amp = min(100L, (long)a * 100 / 120); // ease in
    eyes_at((int)(12L * amp * isin(a) / 10000), (int)(-9L * amp * icos(a) / 10000));
    show();
    eyes_hold(6);
    return false;
}

// 29: cross-eyed with the tongue out
static bool em_derp(uint8_t s)
{
    if (s >= 24)
        return true;
    int off = (s % 4 < 2) ? 6 : 9;
    eyes_at(0, -4, 36, 36);
    left_eye_x = EYE_LX + off;
    right_eye_x = EYE_RX - off;
    draw_eyes(false);
    display.fillRoundRect(58, 50, 12, 10, 4, WHITE_);
    display.drawLine(64, 50, 64, 56, BLACK_);
    show();
    eyes_hold(70);
    return false;
}

// 30: one eye raised, "..." dots appear
static bool em_thinking(uint8_t s)
{
    if (s >= 12)
        return true;
    uint8_t d = s % 4;
    eyes_at(8, -6, 40, 30);
    for (uint8_t i = 0; i < d; i++)
        display.fillCircle(92 + i * 10, 58, 2, WHITE_);
    show();
    eyes_hold(250);
    return false;
}

// 31: happy eyes with floating hearts
static bool em_kisses(uint8_t s)
{
    if (s >= 30)
        return true;
    display.clearDisplay();
    happy_eyes_draw(-6);
    display.drawLine(56, 50, 60, 54, WHITE_);
    display.drawLine(60, 54, 64, 50, WHITE_);
    display.drawLine(64, 50, 68, 54, WHITE_);
    display.drawLine(68, 54, 72, 50, WHITE_);
    for (int i = 0; i < 3; i++)
    {
        int t = (s * 2 + i * 20) % 60;
        int y = 62 - t;
        int x = 64 + (i - 1) * 16 + (((t / 6) % 2) ? 2 : -2);
        if (y > 0)
            draw_heart(x, y, 3 + (i % 2));
    }
    show();
    eyes_hold(50);
    return false;
}

// 32: big eyes jumping with stars in the corners
static bool em_excited(uint8_t s)
{
    static const int8_t jump[10] PROGMEM = {0, -6, -12, -6, 0, 0, -8, -14, -8, 0};
    if (s >= 20)
        return true;
    eyes_at(0, (int8_t)pgm_read_byte(&jump[s % 10]), 46, 46);
    draw_star(8, 10, 4);
    draw_star(120, 10, 4);
    draw_star(10, 54, 3);
    draw_star(118, 54, 3);
    show();
    eyes_hold(45);
    return false;
}
