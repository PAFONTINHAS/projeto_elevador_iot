#include "esp32-hal.h"
#include "mqtt_connection.h"
#include <time.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <PubSubClient.h>  //INSTALAR BIBLIOTECA
#include <ArduinoJson.h>

const char WIFI_SSID[] = "OXI!";
const char WIFI_PASSWORD[] = "41F52B63fmf";
const char BROKER_HOST[] = "e40e0ea0.ala.us-east-1.emqxsl.com";
const int BROKER_PORT = 8883;
const char MQTT_USER[] = "tads";
const char MQTT_PASSWORD[] = "tads";


const char BROKER_CA[] = R"PEM(
-----BEGIN CERTIFICATE-----
MIIDjjCCAnagAwIBAgIQAzrx5qcRqaC7KGSxHQn65TANBgkqhkiG9w0BAQsFADBh
MQswCQYDVQQGEwJVUzEVMBMGA1UEChMMRGlnaUNlcnQgSW5jMRkwFwYDVQQLExB3
d3cuZGlnaWNlcnQuY29tMSAwHgYDVQQDExdEaWdpQ2VydCBHbG9iYWwgUm9vdCBH
MjAeFw0xMzA4MDExMjAwMDBaFw0zODAxMTUxMjAwMDBaMGExCzAJBgNVBAYTAlVT
MRUwEwYDVQQKEwxEaWdpQ2VydCBJbmMxGTAXBgNVBAsTEHd3dy5kaWdpY2VydC5j
b20xIDAeBgNVBAMTF0RpZ2lDZXJ0IEdsb2JhbCBSb290IEcyMIIBIjANBgkqhkiG
9w0BAQEFAAOCAQ8AMIIBCgKCAQEAuzfNNNx7a8myaJCtSnX/RrohCgiN9RlUyfuI
2/Ou8jqJkTx65qsGGmvPrC3oXgkkRLpimn7Wo6h+4FR1IAWsULecYxpsMNzaHxmx
1x7e/dfgy5SDN67sH0NO3Xss0r0upS/kqbitOtSZpLYl6ZtrAGCSYP9PIUkY92eQ
q2EGnI/yuum06ZIya7XzV+hdG82MHauVBJVJ8zUtluNJbd134/tJS7SsVQepj5Wz
tCO7TG1F8PapspUwtP1MVYwnSlcUfIKdzXOS0xZKBgyMUNGPHgm+F6HmIcr9g+UQ
vIOlCsRnKPZzFBQ9RnbDhxSJITRNrw9FDKZJobq7nMWxM4MphQIDAQABo0IwQDAP
BgNVHRMBAf8EBTADAQH/MA4GA1UdDwEB/wQEAwIBhjAdBgNVHQ4EFgQUTiJUIBiV
5uNu5g/6+rkS7QYXjzkwDQYJKoZIhvcNAQELBQADggEBAGBnKJRvDkhj6zHd6mcY
1Yl9PMWLSn/pvtsrF9+wX3N3KjITOYFnQoQj8kVnNeyIv/iPsGEMNKSuIEyExtv4
NeF22d+mQrvHRAiGfzZ0JFrabA0UWTW98kndth/Jsw1HKj2ZL7tcu7XUIOGZX1NG
Fdtom/DzMNU+MeKNhJ7jitralj41E6Vf8PlwUHBHQRFXGU7Aj64GxJUTFy8bJZ91
8rGOmaFvE7FBcf6IKshPECBV1/MUReXgRPTqh5Uykw7+U0b6LJ3/iyK5S9kJRaTe
pLiaWN0bfVKfjllDiIGknibVb63dDcY3fe0Dkhvld1927jyNxF1WW6LZZm6zNTfl
MrY=
-----END CERTIFICATE-----
)PEM";

const unsigned long RETRY_INTERVAL = 2000;
const unsigned long REPORT_INTERVAL = 10000;

const char COMMAND_TOPIC[] = "elevador/comando";
const char STATE_TOPIC[] = "elevador/estado";
const char RESPONSE_TOPIC[] = "elevador/resposta";

int currentElevatorFloor = 1;

WiFiClientSecure secureClient;
PubSubClient mqtt(secureClient);
unsigned long lastReport = 0;

static OnFloorRequestCallback onFloorRequest = nullptr;

void setOnFloorRequestCallback(OnFloorRequestCallback callback){
  onFloorRequest = callback;
}

void startConnection() {

  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  while (WiFi.status() != WL_CONNECTED) {
    Serial.println("Waiting for Wi-Fi...");
    delay(RETRY_INTERVAL);
  }
  Serial.println("Wi-Fi connected.");

  configTime(0, 0, "pool.ntp.org");
  Serial.println("Synchronizing clock...");
  struct tm currentTime;

  while (!getLocalTime(&currentTime)) {
    Serial.println("Waiting for network time...");
  }

  Serial.println("Clock synchronized");

  secureClient.setCACert(BROKER_CA);
  mqtt.setServer(BROKER_HOST, BROKER_PORT);
  mqtt.setCallback(receiveCommand);

  Serial.println("Connecting to EMQX");
}

void receiveCommand(char *, byte *payload, unsigned int length) {

  JsonDocument doc;

  DeserializationError error = deserializeJson(doc, payload, length);

  if (error) {
    Serial.print(F("Falha ao ler JSON: "));
    Serial.println(error.f_str());
    return;
  }

  const char *acao = doc["acao"];

  if (acao != nullptr && strcmp(acao, "chamar") == 0) {
    int andar = doc["andar"];

    if(andar == currentElevatorFloor) return;

    Serial.print("Chamando o andar: ");
    Serial.println(andar);

    if(onFloorRequest != nullptr){
      onFloorRequest(andar);
    }
    
    updateCurrentFloor(andar);
  }
}

void updateCurrentFloor(int elevatorFloor){

  currentElevatorFloor = elevatorFloor;

  publishState();
}

void publishState() {
  JsonDocument doc;

  // Ajustado para bater certo com o que o Flutter (Dart) espera ler
  doc["andarAtual"] = currentElevatorFloor;
  doc["estado"] = "PARADO";
  doc["direcao"] = "NENHUMA";
  doc["destino"] = nullptr;

  String output;  // Sem o 'const'
  serializeJson(doc, output);

  // Usa .c_str() para converter a String em const char*
  mqtt.publish(STATE_TOPIC, output.c_str());

  lastReport = millis();
}

bool checkMqttConnection() {
  if (!mqtt.connected()) {
    if (!mqtt.connect("esp32-elevator", MQTT_USER, MQTT_PASSWORD)) {
      Serial.printf("MQTT connection failed: %d\n", mqtt.state());
      delay(RETRY_INTERVAL);
      return false;
    }

    if (!mqtt.subscribe(COMMAND_TOPIC)) {
      mqtt.disconnect();
      delay(RETRY_INTERVAL);
      return false;
    }

    Serial.println("Connected to EMQX");
    publishState();
  }
  return true;  // Adicionado retorno bool para evitar warning/erro de compilação
}


void awaitCommand() {
  mqtt.loop();

  if (millis() - lastReport >= REPORT_INTERVAL) {
    publishState();
  }
}
