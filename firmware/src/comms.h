#pragma once
// ============================================================================
//  comms.h  -  the Bluetooth (HC-05) protocol
//
//  Phone -> tank: one ASCII line per command, ending in '\n'
//    M,<left>,<right>   drive, each -100..100 (%)   (send ~20x per second)
//    P                  stop everything, back to manual mode
//    O,<0|1|2>          mode: 0 manual, 1 auto, 2 RL / external policy
//    H,<1|0>            horn on / off. HOLD sound: the phone repeats H,1 ~5x/s while the
//                       button is held; the horn also stops by itself 0.5 s after the last one
//    B,<0..5>           HOLD sound: buzzer pattern (0 beep, 1 double, 2 triple, 3 long, 4 alarm,
//                       5 SOS). Loops while the phone keeps repeating it, silent 0.5 s after the last
//    X                  silence the buzzer right now

//    E,<0..32>          play an emote (0..8 classic, 9..20 moods, 21..32 fun; see eyes_core.h)
//    W                  spin 360 degrees and report what is around (not in auto mode)
//    R,<deg>            rotate by this many degrees, + = left, - = right (not in auto mode)
//    C,<n>              set the turn calibration, n = 0.1 ms per degree (80 = 8.0 ms), saved
//    ?                  ask for the current calibration
//    G,<1|0>            obstacle protection on / off
//    K                  keep-alive (sent twice a second)
//
//  Tank -> phone:
//    T,<cm | 999 = no echo>,<mode>,<speed limit %>,<flags>      10x per second
//    SCAN,<step>,c0,c1,...    after every full scan (also the ones auto mode makes).
//                             c0 = straight ahead, then every <step> degrees to the LEFT,
//                             cm per direction (200 = clear / no echo)
//    BEST,<angle>,<cm>        most open direction, degrees to the left of the start heading
//    CFG,<n>                  current turn calibration (0.1 ms per degree)
//
//  No sscanf / snprintf on purpose: they cost ~2.5 KB of flash on the Nano.
// ============================================================================
#include "config.h"
#include "state.h"
#include "settings.h"
#include "eyes.h"
#include "motors.h"
#include "buzzer.h"
#include "ultrasonic.h"
#include "safety.h"
#include "scan.h"
#include "autonomy.h"

static char rx_buf[16]; // longest command is "M,-100,-100" (11 chars)
static uint8_t rx_len = 0;
static unsigned long tm_next_ms = 0;
static bool out_scan = false; // result lines waiting for room in the TX buffer
static bool out_best = false;
static bool out_cfg = false;

void robot_set_mode(RobotMode m)
{
    motors_stop();
    robot.cmdL = 0;
    robot.cmdR = 0;
    robot.mode = m;
    scan_cancel();
    if (m == MODE_AUTO)
        auto_start();
    else
        auto_stop();
}

// Reads up to n comma-separated signed integers after the command letter:
// "M,-40,55" -> {-40, 55}. Returns how many it found.
static uint8_t parse_ints(const char *s, int *out, uint8_t n)
{
    uint8_t cnt = 0;
    while (*s && *s != ',')
        s++; // skip the command letter
    while (*s == ',' && cnt < n)
    {
        s++;
        bool neg = false;
        if (*s == '-')
        {
            neg = true;
            s++;
        }
        if (*s < '0' || *s > '9')
            break;
        int v = 0;
        while (*s >= '0' && *s <= '9')
        {
            if (v < 3000)
                v = v * 10 + (*s - '0');
            s++;
        }
        out[cnt++] = neg ? -v : v;
    }
    return cnt;
}

static void comms_handle_line(char *s)
{
    robot.lastRxMs = millis();
    int v[2];

    switch (s[0])
    {
    case 'M':
        if (parse_ints(s, v, 2) == 2)
        {
            robot.cmdL = (int8_t)constrain(v[0], -100, 100);
            robot.cmdR = (int8_t)constrain(v[1], -100, 100);
            robot.lastCmdMs = millis();
            if (v[0] != 0 || v[1] != 0)
            {
                if (robot.mode != MODE_AUTO)
                    scan_cancel(); // your hand on the controls beats a running scan
                eyes_activity();
            }
        }
        break;
    case 'P':
        robot_set_mode(MODE_MANUAL);
        buzzer_silence(); // Stop also shuts up a horn / pattern that is somehow still on
        break;
    case 'X':
        buzzer_silence();
        break;
    case 'O':
        if (parse_ints(s, v, 1) == 1 && v[0] >= 0 && v[0] <= 2)
        {
            robot_set_mode((RobotMode)v[0]);
            eyes_activity();
        }
        break;
    case 'H':
        eyes_touch();
        buzzer_horn(s[1] == ',' && s[2] == '1');
        break;
    case 'B':
        if (parse_ints(s, v, 1) == 1 && v[0] >= 0 && v[0] < BUZZER_PATTERN_COUNT)
        {
            eyes_touch();
            buzzer_hold_pattern((uint8_t)v[0]);
        }
        break;
    case 'E':
        if (parse_ints(s, v, 1) == 1 && v[0] >= 0 && v[0] < EMOTE_COUNT)
        {
            eyes_touch();
            eyes_play((uint8_t)v[0]);
        }
        break;
    case 'W':
        if (robot.mode != MODE_AUTO && !scan_active())
        {
            eyes_touch();
            eyes_play(EMOTE_SCANNER);
            scan_start();
        }
        break;
    case 'R':
        if (parse_ints(s, v, 1) == 1 && robot.mode != MODE_AUTO && !scan_active())
        {
            eyes_activity();
            scan_turn(constrain(v[0], -360, 360));
        }
        break;
    case 'C':
        if (parse_ints(s, v, 1) == 1)
        {
            settings_set_turn(v[0]);
            out_cfg = true;
        }
        break;
    case '?':
        out_cfg = true;
        break;
    case 'G':
        safety_set_enabled(s[1] == ',' && s[2] == '1');
        break;
    case 'K':
    default:
        break;
    }
}

void comms_begin() { Serial.begin(BT_BAUD); }

// Call every loop: reads whatever arrived and runs complete lines.
void comms_poll()
{
    while (Serial.available())
    {
        char c = Serial.read();
        if (c == '\n')
        {
            rx_buf[rx_len] = 0;
            if (rx_len > 0)
                comms_handle_line(rx_buf);
            rx_len = 0;
        }
        else if (c != '\r')
        {
            if (rx_len < sizeof(rx_buf) - 1)
                rx_buf[rx_len++] = c;
            else
                rx_len = 0; // overlong garbage: wait for the next line
        }
    }
}

// Call every loop: telemetry every TELEMETRY_MS, plus any waiting result lines.
// Nothing here ever waits for the serial port: a line is only sent when the
// whole line fits in the TX buffer.
void comms_telemetry(const SafetyOut &s)
{
    unsigned long now = millis();

    if (scan_take_result())
    {
        out_scan = true;
        out_best = true;
    }

    int room = Serial.availableForWrite();

    // result lines first (rare, and the phone is waiting for them)
    if (out_scan && room >= 60)
    {
        Serial.print(F("SCAN,"));
        Serial.print(SCAN_STEP_DEG);
        for (uint8_t i = 0; i < SCAN_N; i++)
        {
            Serial.print(',');
            Serial.print(scan_cm_at(i));
        }
        Serial.print('\n');
        out_scan = false;
        return;
    }
    if (out_best && room >= 16)
    {
        uint8_t b = scan_best_index();
        Serial.print(F("BEST,"));
        Serial.print(b * SCAN_STEP_DEG);
        Serial.print(',');
        Serial.print(scan_cm_at(b));
        Serial.print('\n');
        out_best = false;
        return;
    }
    if (out_cfg && room >= 12)
    {
        Serial.print(F("CFG,"));
        Serial.print(settings_turn_tenths());
        Serial.print('\n');
        out_cfg = false;
        return;
    }

    if (now < tm_next_ms || room < 20)
        return;
    tm_next_ms = now + TELEMETRY_MS;

    uint8_t flags = s.flags;
    if (scan_active())
        flags |= FLAG_SCANNING;

    uint16_t d = us_cm();
    Serial.print(F("T,"));
    Serial.print((d == NOECHO) ? 999U : (unsigned)d);
    Serial.print(',');
    Serial.print((unsigned)robot.mode);
    Serial.print(',');
    Serial.print((unsigned)s.limitPct);
    Serial.print(',');
    Serial.print((unsigned)flags);
    Serial.print('\n');
}
