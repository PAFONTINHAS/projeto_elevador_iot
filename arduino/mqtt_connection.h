#ifndef MQTT_CONNECTION_H
#define MQTT_CONNECTION_H
#include "Arduino.h"

typedef void (*OnFloorRequestCallback)(int targetFloor);

void publishState();
void awaitCommand();
void startConnection();
bool checkMqttConnection();
void updateCurrentFloor(int elevatorFloor);
void setOnFloorRequestCallback(OnFloorRequestCallback callback);
void receiveCommand(char *, byte *payload, unsigned int length);
#endif