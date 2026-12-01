#include "esp32-hal-gpio.h"
#include <Arduino.h>
#include <button.h>


static Button defaultButton;
const unsigned long DEBOUNCE_TIME = 50;

void buttonInit(Button &button, int pin){
  button.pin = pin;

  pinMode(pin, INPUT_PULLUP);

  button.lastReading = digitalRead(pin);
  button.stableState = button.lastReading;
  button.lastChangeTime = millis();
}

bool buttonWasPressed(Button &button) {
  const int reading = digitalRead(button.pin);
  const unsigned long now = millis();
  bool pressed = false;
  if (reading != button.lastReading) {
    button.lastChangeTime = now;
  }
  if (now - button.lastChangeTime >= DEBOUNCE_TIME && reading != button.stableState) {
    button.stableState = reading;
    // Em INPUT_PULLUP, LOW indica botão pressionado.
    pressed = (reading == LOW);
  }
  button.lastReading = reading;

  return pressed;
}


void buttonInit(int pin){
  buttonInit(defaultButton, pin);
}


bool buttonWasPressed(){
 return buttonWasPressed(defaultButton);
}
