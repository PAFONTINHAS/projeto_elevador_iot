#include "led.h"
#include "button.h"
#include "elevator.h"

const int FIRST_FLOOR_LED_PIN = 2;
const int FIRST_FLOOR_BUTTON_PIN = 4;

const int SECOND_FLOOR_LED_PIN = 0;
const int SECOND_FLOOR_BUTTON_PIN = 16;

Button FIRST_FLOOR_BUTTON;
Button SECOND_FLOOR_BUTTON;

const unsigned long SERIAL_BAUD_RATE = 115200;

void setLed(int pin, bool value){

  ledInit(pin);

  ledSet(value);
}

void setLedBasedOnFloor(){

  int currentFloor = getCurrentFloor();

  if(currentFloor == 1){
    setLed(SECOND_FLOOR_LED_PIN, LOW);
    setLed(FIRST_FLOOR_LED_PIN, HIGH);
  }

  else{
    setLed(FIRST_FLOOR_LED_PIN, LOW);
    setLed(SECOND_FLOOR_LED_PIN, HIGH);
  }
}

void setup() {
  // put your setup code here, to run once:
  Serial.begin(SERIAL_BAUD_RATE);

  buttonInit(FIRST_FLOOR_BUTTON, FIRST_FLOOR_BUTTON_PIN);
  buttonInit(SECOND_FLOOR_BUTTON, SECOND_FLOOR_BUTTON_PIN);

  startElevator();

  setLedBasedOnFloor();
}

void loop() {

  int currentFloor = getCurrentFloor();

  if(buttonWasPressed(FIRST_FLOOR_BUTTON) && currentFloor == 2){

    Serial.println("Levando para o primeiro andar");
    changeFloor(1);
    setLedBasedOnFloor();
  }

  if(buttonWasPressed(SECOND_FLOOR_BUTTON) && currentFloor == 1){

    Serial.println("Levando para o segundo andar");

    changeFloor(2);
    setLedBasedOnFloor();
  }
}
