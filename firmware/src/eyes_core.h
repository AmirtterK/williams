#pragma once
// ============================================================================
//  eyes_core.h  -  everything the emotes share
//
//    * the Emote list (0..32)
//    * eye geometry + drawing (draw_eyes, center_eyes, eyes_at)
//    * small drawing helpers (lids, hearts, stars, spiral, ...)
//    * the pacing helper eyes_hold() and the player state the emotes may touch
//
//  An emote is a function  bool em_xxx(uint8_t step)  that draws ONE frame and
//  returns true when it is finished. The player (eyes.h) calls it once per
//  loop() pass, so nothing here ever blocks.
// ============================================================================
#include "config.h"
#include "oled.h"
#include "mathlite.h"

#define WHITE_ SH110X_WHITE
#define BLACK_ SH110X_BLACK

enum Emote : uint8_t
{
    // classic (the original 9)
    EMOTE_WAKEUP = 0,
    EMOTE_CENTER = 1,
    EMOTE_LOOK_RIGHT = 2,
    EMOTE_LOOK_LEFT = 3,
    EMOTE_BLINK = 4,
    EMOTE_BLINK_FAST = 5,
    EMOTE_HAPPY = 6,
    EMOTE_SLEEP = 7,
    EMOTE_LOOK_AROUND = 8,
    // moods
    EMOTE_ANGRY = 9,
    EMOTE_SAD = 10,
    EMOTE_LOVE = 11,
    EMOTE_SURPRISED = 12,
    EMOTE_WINK = 13,
    EMOTE_SLEEPY = 14, // droops, then floating "z Z Z"
    EMOTE_DIZZY = 15,
    EMOTE_GLIDE = 16, // smooth look left / right / up / down
    EMOTE_BOUNCE = 17,
    EMOTE_STARS = 18,
    EMOTE_SUSPICIOUS = 19,
    EMOTE_KNOCKED_OUT = 20,
    // fun
    EMOTE_GLITCH = 21,
    EMOTE_SHY = 22,
    EMOTE_CRYING = 23,
    EMOTE_COOL = 24,
    EMOTE_SCANNER = 25,
    EMOTE_HEARTBEAT = 26,
    EMOTE_LAUGH = 27,
    EMOTE_EYE_ROLL = 28,
    EMOTE_DERP = 29,
    EMOTE_THINKING = 30,
    EMOTE_KISSES = 31,
    EMOTE_EXCITED = 32,
    EMOTE_COUNT = 33
};

// ------------------------------------------------------------- eye geometry
static const int ref_eye_height = 40;
static const int ref_eye_width = 40;
static const int ref_space_between_eye = 10;
static const int ref_corner_radius = 10;

static int left_eye_height = ref_eye_height;
static int left_eye_width = ref_eye_width;
static int left_eye_x = 32;
static int left_eye_y = 32;
static int right_eye_x = 32 + ref_eye_width + ref_space_between_eye;
static int right_eye_y = 32;
static int right_eye_height = ref_eye_height;
static int right_eye_width = ref_eye_width;

// centres of the two eyes when looking straight ahead
static const int EYE_Y = SCREEN_HEIGHT / 2;
static const int EYE_LX = SCREEN_WIDTH / 2 - ref_eye_width / 2 - ref_space_between_eye / 2;
static const int EYE_RX = SCREEN_WIDTH / 2 + ref_eye_width / 2 + ref_space_between_eye / 2;

// ------------------------------------------------------------ player state
// (the player itself lives in eyes.h; emotes only need these three)
static unsigned long eyes_next_ms = 0; // earliest time the next frame may be drawn
static uint8_t eyes_step = 0;          // frame counter of the running emote
static bool eyes_sleep_loop = false;   // true while the idle "zzz" sleep repeats
static bool eyes_inverted = false;     // glitch flash is on

// Wait this long before the next frame (call it after drawing a frame).
static void eyes_hold(unsigned long ms) { eyes_next_ms = millis() + ms; }

static void show() { display.display(); }

// Eyes are drawn from their centre. A height <= 0 means "closed" (draw nothing).
static void draw_eyes(bool update = true)
{
    display.clearDisplay();
    int x = left_eye_x - left_eye_width / 2;
    int y = left_eye_y - left_eye_height / 2;
    if (left_eye_height > 0)
        display.fillRoundRect(x, y, left_eye_width, left_eye_height, ref_corner_radius, WHITE_);
    x = right_eye_x - right_eye_width / 2;
    y = right_eye_y - right_eye_height / 2;
    if (right_eye_height > 0)
        display.fillRoundRect(x, y, right_eye_width, right_eye_height, ref_corner_radius, WHITE_);
    if (update)
        display.display();
}

static void reset_eye_geometry()
{
    left_eye_height = ref_eye_height;
    left_eye_width = ref_eye_width;
    right_eye_height = ref_eye_height;
    right_eye_width = ref_eye_width;
    left_eye_x = EYE_LX;
    left_eye_y = EYE_Y;
    right_eye_x = EYE_RX;
    right_eye_y = EYE_Y;
}

static void center_eyes(bool update = true)
{
    reset_eye_geometry();
    draw_eyes(update);
}

// Both eyes moved by (dx, dy) with chosen heights. Draws into the buffer only.
static void eyes_at(int dx, int dy, int lh = ref_eye_height, int rh = ref_eye_height)
{
    left_eye_x = EYE_LX + dx;
    right_eye_x = EYE_RX + dx;
    left_eye_y = EYE_Y + dy;
    right_eye_y = EYE_Y + dy;
    left_eye_width = ref_eye_width;
    right_eye_width = ref_eye_width;
    left_eye_height = lh;
    right_eye_height = rh;
    draw_eyes(false);
}

// ---------------------------------------------------------- drawing helpers
// black triangles over the top corners: angry (inner corners low) or sad (outer low)
static void lids(int dx, int dy, int k, bool angry)
{
    int lx = EYE_LX + dx, rx = EYE_RX + dx, ty = EYE_Y + dy - 21;
    if (angry)
    {
        display.fillTriangle(lx - 21, ty, lx + 21, ty, lx + 21, ty + k, BLACK_);
        display.fillTriangle(rx - 21, ty, rx + 21, ty, rx - 21, ty + k, BLACK_);
    }
    else
    {
        display.fillTriangle(lx - 21, ty, lx + 21, ty, lx - 21, ty + k, BLACK_);
        display.fillTriangle(rx - 21, ty, rx + 21, ty, rx + 21, ty + k, BLACK_);
    }
}

static void draw_heart(int cx, int cy, int r)
{
    display.fillCircle(cx - r, cy - r / 2, r, WHITE_);
    display.fillCircle(cx + r, cy - r / 2, r, WHITE_);
    display.fillTriangle(cx - 2 * r + 1, cy, cx + 2 * r - 1, cy, cx, cy + 2 * r, WHITE_);
}

static void draw_star(int cx, int cy, int r)
{
    int w = r / 3 + 1;
    display.fillTriangle(cx, cy - r, cx + w, cy, cx - w, cy, WHITE_);
    display.fillTriangle(cx, cy + r, cx + w, cy, cx - w, cy, WHITE_);
    display.fillTriangle(cx - r, cy, cx, cy + w, cx, cy - w, WHITE_);
    display.fillTriangle(cx + r, cy, cx, cy + w, cx, cy - w, WHITE_);
}

static void thick_line(int x0, int y0, int x1, int y1)
{
    for (int t = -1; t <= 1; t++)
        display.drawLine(x0, y0 + t, x1, y1 + t, WHITE_);
}

static void spiral(int cx, int cy, int phase)
{
    int px = cx, py = cy;
    for (int i = 1; i <= 40; i++)
    {
        int a = i * 14 + phase;
        int x = cx + (i * icos(a)) / 200;
        int y = cy + (i * isin(a)) / 200;
        display.drawLine(px, py, x, y, WHITE_);
        display.drawLine(px + 1, py, x + 1, y, WHITE_);
        px = x;
        py = y;
    }
}

// shift one 8-pixel-high page of the screen buffer sideways (glitch effect)
static void shift_page(int p, int s)
{
    uint8_t *b = display.getBuffer() + p * SCREEN_WIDTH;
    int n = abs(s);
    if (n == 0 || n >= SCREEN_WIDTH)
        return;
    if (s > 0)
    {
        memmove(b + n, b, SCREEN_WIDTH - n);
        memset(b, 0, n);
    }
    else
    {
        memmove(b, b + n, SCREEN_WIDTH - n);
        memset(b + SCREEN_WIDTH - n, 0, n);
    }
}

static void step_toward(int &v, int target, int s)
{
    if (v < target)
        v = min(v + s, target);
    else if (v > target)
        v = max(v - s, target);
}
