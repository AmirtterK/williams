#pragma once
// ============================================================================
//  oled.h  -  the display itself (SH1106 128x64, I2C)
//  Drawing of the eyes lives in eyes.h
// ============================================================================
#include <SPI.h>
#include <Wire.h>
#include <Adafruit_GFX.h>
#include <Adafruit_SH110X.h>

#define SCREEN_WIDTH 128
#define SCREEN_HEIGHT 64
#define OLED_RESET -1       // -1 = share the Arduino reset pin
#define SCREEN_ADDRESS 0x3C // 0x3C for most modules, 0x3D for some

// The library talks I2C at 400 kHz while sending a frame (about 23 ms/frame).
Adafruit_SH1106G display = Adafruit_SH1106G(SCREEN_WIDTH, SCREEN_HEIGHT, &Wire, OLED_RESET);

bool oled_begin()
{
    bool ok = display.begin(SCREEN_ADDRESS, true);
    display.clearDisplay();
    display.setTextSize(1);
    display.setTextColor(SH110X_WHITE);
    display.setCursor(0, 0);
    display.display();
    return ok;
}
