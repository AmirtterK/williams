#pragma once
// ============================================================================
//  ultrasonic.h  -  HC-SR04 distance sensor, fixed at the front of the tank
//
//  us_update() pings every PING_INTERVAL_MS. A ping blocks for at most
//  ECHO_TIMEOUT_US (12 ms), which is fine: the eyes draw one frame per loop
//  and the serial buffer holds 64 bytes (~65 ms at 9600 baud).
//  A median of the last 3 pings removes single bad readings.
// ============================================================================
#include "config.h"

static uint16_t us_raw[3] = {NOECHO, NOECHO, NOECHO};
static uint8_t us_idx = 0;
static uint16_t us_filtered = NOECHO;
static unsigned long us_last_ping_ms = 0;
static uint16_t us_ping_count = 0; // increments on every new reading (for auto mode)

void us_begin()
{
    // the sensor is powered from two pins: ground first, then supply
    pinMode(PIN_US_GND, OUTPUT);
    digitalWrite(PIN_US_GND, LOW);
    pinMode(PIN_US_VCC, OUTPUT);
    digitalWrite(PIN_US_VCC, HIGH);
    pinMode(PIN_TRIG, OUTPUT);
    pinMode(PIN_ECHO, INPUT);
    digitalWrite(PIN_TRIG, LOW);
    us_last_ping_ms = millis();
}

// One measurement in cm, or NOECHO. The HC-SR04 reads 2 cm .. 4 m; we cap at MAX_CM.
static uint16_t us_ping_once()
{
    digitalWrite(PIN_TRIG, LOW);
    delayMicroseconds(3);
    digitalWrite(PIN_TRIG, HIGH);
    delayMicroseconds(10);
    digitalWrite(PIN_TRIG, LOW);

    unsigned long us = pulseIn(PIN_ECHO, HIGH, ECHO_TIMEOUT_US);
    if (us == 0)
        return NOECHO;
    unsigned long cm = us / 58UL; // sound: 58 us per cm for the round trip
    if (cm < 2)
        return NOECHO; // inside the dead zone, reading is meaningless
    if (cm >= MAX_CM)
        return NOECHO; // too far to matter
    return (uint16_t)cm;
}

static uint16_t median3(uint16_t a, uint16_t b, uint16_t c)
{
    if (a > b)
    {
        uint16_t t = a;
        a = b;
        b = t;
    }
    if (b > c)
    {
        uint16_t t = b;
        b = c;
        c = t;
    }
    if (a > b)
    {
        uint16_t t = a;
        a = b;
        b = t;
    }
    return b; // NOECHO (0xFFFF) sorts last, so two no-echos in a row win
}

void us_update()
{
    unsigned long now = millis();
    if (now - us_last_ping_ms < PING_INTERVAL_MS)
        return;
    us_last_ping_ms = now;

    us_raw[us_idx] = us_ping_once();
    us_idx = (us_idx + 1) % 3;
    us_filtered = median3(us_raw[0], us_raw[1], us_raw[2]);
    us_ping_count++;
}

// Filtered distance in cm, or NOECHO
uint16_t us_cm() { return us_filtered; }
bool us_noecho() { return us_filtered == NOECHO; }
// Changes every time a new reading is available
uint16_t us_reading_id() { return us_ping_count; }
unsigned long us_age_ms() { return millis() - us_last_ping_ms; }
