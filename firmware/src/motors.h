#pragma once
// ============================================================================
//  motors.h  -  the two tracks, driven through the L293D
//
//  Each track uses two PWM inputs:  IN1 PWM = forward,  IN2 PWM = backward.
//  Both inputs LOW = the L293D shorts the motor terminals = active brake.
// ============================================================================
#include "config.h"

static int8_t motor_out_left = 0;  // what is really being output, -100..100
static int8_t motor_out_right = 0;

static void drive_motor(uint8_t inFwd, uint8_t inBack, int percent, bool invert)
{
    if (invert)
        percent = -percent;
    percent = constrain(percent, -100, 100);

    if (percent == 0)
    {
        analogWrite(inFwd, 0);
        analogWrite(inBack, 0);
        return;
    }
    // 1..100 % -> MIN_PWM..255 so even a gentle tilt really moves the tank
    int pwm = map(abs(percent), 1, 100, MIN_PWM, 255);
    if (percent > 0)
    {
        analogWrite(inBack, 0); // never both high
        analogWrite(inFwd, pwm);
    }
    else
    {
        analogWrite(inFwd, 0);
        analogWrite(inBack, pwm);
    }
}

void motors_begin()
{
    pinMode(PIN_L_IN1, OUTPUT);
    pinMode(PIN_L_IN2, OUTPUT);
    pinMode(PIN_R_IN1, OUTPUT);
    pinMode(PIN_R_IN2, OUTPUT);
    digitalWrite(PIN_L_IN1, LOW);
    digitalWrite(PIN_L_IN2, LOW);
    digitalWrite(PIN_R_IN1, LOW);
    digitalWrite(PIN_R_IN2, LOW);
}

// left / right in percent, -100 (full reverse) .. +100 (full forward)
//
// ramp = true : speeding up is limited to RAMP_PCT_PER_S, and a direction
//               change goes through a full stop first (no current spikes).
//               Slowing down and stopping are always instant.
// ramp = false: the target is applied as is (timed turns of scan.h need that,
//               their calibration assumes full speed from the first millisecond).
static int ramp_l = 0;
static int ramp_r = 0;
static unsigned long ramp_ms = 0;

static int ramp_toward(int cur, int target, int step)
{
    if (target == 0)
        return 0;
    if ((cur > 0 && target < 0) || (cur < 0 && target > 0))
        return 0; // brake first, then climb the other way on the next pass
    if (abs(target) <= abs(cur))
        return target; // slowing down: immediately
    int n = min(abs(cur) + step, abs(target));
    return (target > 0) ? n : -n;
}

void motors_set(int left, int right, bool ramp = true)
{
    left = constrain(left, -100, 100);
    right = constrain(right, -100, 100);

    unsigned long now = millis();
    unsigned long dt = now - ramp_ms;
    int step = 0; // loop() runs much faster than 10 ms: only climb every 10 ms
    if (dt >= 10)
    {
        if (dt > 100)
            dt = 100;
        step = (int)((unsigned long)RAMP_PCT_PER_S * dt / 1000UL);
        if (step < 1)
            step = 1;
        ramp_ms = now;
    }

    if (ramp && RAMP_PCT_PER_S > 0)
    {
        left = ramp_toward(ramp_l, left, step);
        right = ramp_toward(ramp_r, right, step);
    }
    ramp_l = left;
    ramp_r = right;

    drive_motor(PIN_L_IN1, PIN_L_IN2, left, INVERT_LEFT);
    drive_motor(PIN_R_IN1, PIN_R_IN2, right, INVERT_RIGHT);
    motor_out_left = left;
    motor_out_right = right;
}

void motors_stop() { motors_set(0, 0, false); }
