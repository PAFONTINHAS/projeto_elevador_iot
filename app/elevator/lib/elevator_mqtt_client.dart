import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

class ElevatorMqttClient {
  // Mesmas configurações de conexão segura (TLS/SSL 8883) do LedMqttClient.kt
  static const String _brokerHost = 'e40e0ea0.ala.us-east-1.emqxsl.com';
  static const int _brokerPort = 8883;
  static const String _mqttUser = 'tads';
  static const String _mqttPassword = "tads";

  // Tópicos MQTT do elevador
  static const String _commandTopic = 'elevador/comando';
  static const String _stateTopic = 'elevador/estado';
  static const String _responseTopic = 'elevador/resposta';
  static const MqttQos _qos = MqttQos.atMostOnce; // QOS = 0

  MqttServerClient? _client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _subscription;

  bool get isConnected =>
      _client?.connectionStatus?.state == MqttConnectionState.connected;

  Future<void> connect({
    required void Function() onConnected,
    required void Function(
      int andarAtual,
      String estado,
      String direcao,
      int? destino,
    )
    onElevatorState,
    required void Function(String status, String mensagem) onCommandResponse,
    required void Function() onDisconnected,
  }) async {
    await disconnect();

    final clientId =
        'flutter_elevador_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}';

    final client = MqttServerClient.withPort(
      _brokerHost,
      clientId,
      _brokerPort,
    );
    client.logging(on: false);
    client.secure = true;
    client.securityContext = SecurityContext.defaultContext;
    client.keepAlivePeriod = 20;
    client.connectTimeoutPeriod = 10000; // 10 segundos (igual ao Kotlin)
    client.autoReconnect = false; // Evita reenvio implícito de comandos antigos

    client.onDisconnected = onDisconnected;

    final connMessage = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .authenticateAs(_mqttUser, _mqttPassword)
        .startClean(); // Sessão limpa: não recupera comandos antigos

    client.connectionMessage = connMessage;
    _client = client;

    try {
      await client.connect();

      if (!isConnected) {
        onDisconnected();
        return;
      }

      client.subscribe(_stateTopic, _qos);
      client.subscribe(_responseTopic, _qos);

      _subscription = client.updates?.listen((messages) {
        for (final msg in messages) {
          final pubMsg = msg.payload as MqttPublishMessage;
          final payload = MqttPublishPayload.bytesToStringAsString(
            pubMsg.payload.message,
          );
          _handleMessage(
            msg.topic,
            payload,
            onElevatorState: onElevatorState,
            onCommandResponse: onCommandResponse,
          );
        }
      });

      onConnected();

      // RF10: Consulta o estado atual logo após conectar/reconectar
      await requestState();
    } catch (_) {
      await disconnect();
      rethrow;
    }
  }

  void _handleMessage(
    String topic,
    String payload, {
    required void Function(
      int andarAtual,
      String estado,
      String direcao,
      int? destino,
    )
    onElevatorState,
    required void Function(String status, String mensagem) onCommandResponse,
  }) {
    try {
      final data = jsonDecode(payload);
      if (data is! Map<String, dynamic>) return;

      if (topic == _stateTopic) {
        final andarAtual = (data['andarAtual'] as num?)?.toInt() ?? 1;
        final estado = (data['estado'] ?? 'PARADO').toString().toUpperCase();
        final direcao = (data['direcao'] ?? 'NENHUMA').toString().toUpperCase();
        final destino = (data['destino'] as num?)?.toInt();

        onElevatorState(andarAtual, estado, direcao, destino);
      } else if (topic == _responseTopic) {
        final status = (data['status'] ?? 'INFO').toString().toUpperCase();
        final mensagem = (data['mensagem'] ?? '').toString();

        onCommandResponse(status, mensagem);
      }
    } catch (_) {
      // Ignora mensagens fora do formato JSON esperado
    }
  }

  /// RF02: Envia chamada para o andar 1 ou 2 (retain = false, igual ao setLed)
  Future<void> callFloor(int floor) async {
    if (!isConnected || _client == null) {
      throw Exception('Cliente MQTT desconectado');
    }

    final payload = jsonEncode({'acao': 'chamar', 'andar': floor});

    _publish(_commandTopic, payload);
  }

  /// RF10: Solicita ao ESP32 o estado atual sem enviar chamada de movimento
  Future<void> requestState() async {
    if (!isConnected || _client == null) return;

    final payload = jsonEncode({'acao': 'consultar'});
    _publish(_commandTopic, payload);
  }

  void _publish(String topic, String payload) {
    final builder = MqttClientPayloadBuilder();
    builder.addUTF8String(payload);
    // retain: false (igual ao client.publish(..., QOS, false) no Kotlin)
    _client?.publishMessage(topic, _qos, builder.payload!, retain: false);
  }

  Future<void> disconnect() async {
    await _subscription?.cancel();
    _subscription = null;
    if (_client != null) {
      try {
        _client!.disconnect();
      } catch (_) {}
      _client = null;
    }
  }
}
