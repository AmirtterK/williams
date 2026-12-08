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
void motors_set(int left, int right)
{
    left = constrain(left, -100, 100);
    right = constrain(right, -100, 100);
    drive_motor(PIN_L_IN1, PIN_L_IN2, left, INVERT_LEFT);
    drive_motor(PIN_R_IN1, PIN_R_IN2, right, INVERT_RIGHT);
    motor_out_left = left;
    motor_out_right = right;
}

void motors_stop() { motors_set(0, 0); }
