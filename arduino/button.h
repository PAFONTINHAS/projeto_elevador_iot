#ifndef BUTTON_H
#define BUTTON_H

struct Button {
  int pin;
  int lastReading;
  int stableState;
  unsigned long lastChangeTime;
};


void buttonInit(int pin);
bool buttonWasPressed();

void buttonInit(Button &button, int pin);
bool buttonWasPressed(Button &button);


#endif