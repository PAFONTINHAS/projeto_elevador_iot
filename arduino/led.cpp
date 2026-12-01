#include "esp32-hal-gpio.h"
#include <Arduino.h>
#include "led.h"

static int ledPin;

void ledInit(int pin){

  ledPin = pin;
  pinMode(ledPin, OUTPUT);
  ledOff();
}


void ledOn(){
  digitalWrite(ledPin,  HIGH);
}

void ledOff(){
  digitalWrite(ledPin, LOW);
}

void ledSet(bool state){

  if(state){
    ledOn();
  } else{
    ledOff();
  }

}