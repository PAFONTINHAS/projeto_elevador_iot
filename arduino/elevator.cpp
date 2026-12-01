#include <HCSR04.h>
#include <Arduino.h>
#include "elevator.h"
#include "esp32-hal-gpio.h"

const int MOTOR_INPUT_1_PIN = 25;
const int MOTOR_INPUT_2_PIN = 26;

const int FIRST_FLOOR_DIRECTION = 1;
const int SECOND_FLOOR_DIRECTION = 2;

const unsigned long DIRECTION_TIME = 3000;
const unsigned long REVERSAL_PAUSE = 1000;
const unsigned long STOP_TIME = 2000;

const byte TRIGGER_PIN = 18;
const byte ECHO_PIN = 23;

const float FIRST_FLOOR_DISTANCE_CM = 2.0f;
const float SECOND_FLOOR_DISTANCE_CM = 20.0f;

UltraSonicDistanceSensor sensor(TRIGGER_PIN, ECHO_PIN);

int currentFloor = 1;

void startElevator(){  
  pinMode(MOTOR_INPUT_1_PIN, OUTPUT);
  pinMode(MOTOR_INPUT_2_PIN, OUTPUT);
}

int getCurrentFloor(){
  return currentFloor;
}

void stopMotor(){
  digitalWrite(MOTOR_INPUT_1_PIN, LOW);
  digitalWrite(MOTOR_INPUT_2_PIN, LOW);
}

void rotateMotor(int direction){

  if(direction == 1){
    digitalWrite(MOTOR_INPUT_1_PIN, LOW);
    digitalWrite(MOTOR_INPUT_2_PIN, HIGH);
  } else{
    digitalWrite(MOTOR_INPUT_1_PIN, HIGH);
    digitalWrite(MOTOR_INPUT_2_PIN, LOW);
  }
}

void changeFloor(int value){

  float distanceCm = sensor.measureDistanceCm();

  bool arrivedOnFirstFloor = value == 1 && distanceCm > 0.0f && distanceCm < 2.0f ;
  bool arrivedOnSecondFloor = value == 2 && distanceCm >= SECOND_FLOOR_DISTANCE_CM;

  auto hasArrived = [](int floor, float dist){
    if(dist <= 0) return false;

    if(floor == 1){
      return dist <= FIRST_FLOOR_DISTANCE_CM;
    } else{
      return dist >= SECOND_FLOOR_DISTANCE_CM;
    }
  };

  while (!hasArrived(value, distanceCm)){
    rotateMotor(value);

    delay(50);

    distanceCm = sensor.measureDistanceCm();

    if (distanceCm > 0) {
      Serial.print("Distancia Atual: ");
      Serial.print(distanceCm);
      Serial.println("cm");
    }
  }

  stopMotor();

  currentFloor = value;
}