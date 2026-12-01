import 'package:material_ui/material_ui.dart';
import 'elevator_mqtt_client.dart';

void main() {
  runApp(const ElevatorApp());
}

class ElevatorApp extends StatelessWidget {
  const ElevatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Controle do Elevador',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF12151A),
        colorSchemeSeed: const Color(0xFF38BDF8),
        useMaterial3: true,
      ),
      home: const ElevatorScreen(),
    );
  }
}

class ElevatorScreen extends StatefulWidget {
  const ElevatorScreen({super.key});

  @override
  State<ElevatorScreen> createState() => _ElevatorScreenState();
}

class _ElevatorScreenState extends State<ElevatorScreen> {
  final ElevatorMqttClient _mqtt = ElevatorMqttClient();

  String _connectionStatus = 'Conectando ao EMQX…';
  bool _isConnected = false;
  bool _isSending = false;
  bool _hasReceivedState = false;

  int _andarAtual = 1;
  String _estado = 'PARADO';
  String _direcao = 'NENHUMA';
  int? _destino;

  String _feedbackMessage = '';
  String _feedbackStatus = 'INFO';

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    _mqtt.disconnect();
    super.dispose();
  }

  Future<void> _connect() async {
    setState(() {
      _connectionStatus = 'Conectando ao EMQX…';
      _isConnected = false;
      _hasReceivedState = false;
      _feedbackMessage = '';
    });

    try {
      await _mqtt.connect(
        onConnected: () {
          if (!mounted) return;
          setState(() {
            _isConnected = true;
            _connectionStatus = 'Conectado ao EMQX';
          });
        },
        onElevatorState: (andarAtual, estado, direcao, destino) {
          if (!mounted || !_mqtt.isConnected) return;
          setState(() {
            _hasReceivedState = true;
            _andarAtual = andarAtual;
            _estado = estado;
            _direcao = direcao;
            _destino = destino;
          });
        },
        onCommandResponse: (status, mensagem) {
          if (!mounted || !_mqtt.isConnected) return;
          setState(() {
            _feedbackStatus = status;
            _feedbackMessage = mensagem;
          });
        },
        onDisconnected: () {
          if (!mounted) return;
          _showDisconnected('Conexão perdida com o servidor');
        },
      );
    } catch (_) {
      if (!mounted) return;
      _showDisconnected('Não foi possível conectar ao EMQX');
    }
  }

  Future<void> _sendCall(int floor) async {
    setState(() => _isSending = true);

    try {
      await _mqtt.callFloor(floor);
      if (!mounted) return;
      if (_mqtt.isConnected) {
        setState(() => _connectionStatus = 'Conectado ao EMQX');
      }
    } catch (_) {
      if (!mounted) return;
      if (_mqtt.isConnected) {
        setState(() {
          _feedbackStatus = 'RECUSADA';
          _feedbackMessage = 'Falha ao enviar chamada.';
        });
      } else {
        _showDisconnected('Conexão perdida com o servidor');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
          _isConnected = _mqtt.isConnected;
        });
      }
    }
  }

  void _showDisconnected(String message) {
    setState(() {
      _isConnected = false;
      _isSending = false;
      _hasReceivedState = false;
      _connectionStatus = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool buttonsEnabled = _isConnected && !_isSending;
    final bool isMoving = _estado == 'MOVENDO';

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              // Barra discreta de status da conexão MQTT (RF01, RF09, RF10)
              _ConnectionPill(
                isConnected: _isConnected,
                statusText: _connectionStatus,
                onReconnect: _connect,
              ),

              const SizedBox(height: 20),

              // View superior com o número do andar e a seta de direção (RF03, RF04)
              _ElevatorTopDisplay(
                isConnected: _isConnected,
                hasReceivedState: _hasReceivedState,
                andarAtual: _andarAtual,
                isMoving: isMoving,
                direcao: _direcao,
                destino: _destino,
              ),

              const SizedBox(height: 16),

              // Retorno de validação do ESP32 (RF06)
              SizedBox(
                height: 44,
                child: _feedbackMessage.isNotEmpty
                    ? _FeedbackBanner(
                        status: _feedbackStatus,
                        message: _feedbackMessage,
                      )
                    : const SizedBox.shrink(),
              ),

              const Spacer(),

              // Botoeira metálica vertical com os dois botões circulares (RF02)
              _ElevatorButtonPlate(
                enabled: buttonsEnabled,
                currentFloor: _hasReceivedState ? _andarAtual : null,
                targetFloor: isMoving ? _destino : null,
                isMoving: isMoving,
                onCallFloor: _sendCall,
              ),

              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pílula superior de status da conexão com o broker EMQX
class _ConnectionPill extends StatelessWidget {
  final bool isConnected;
  final String statusText;
  final VoidCallback onReconnect;

  const _ConnectionPill({
    required this.isConnected,
    required this.statusText,
    required this.onReconnect,
  });

  @override
  Widget build(BuildContext context) {
    final Color statusColor =
        isConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1B2028),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: statusColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: statusColor.withValues(alpha: 0.6),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              statusText,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.white70,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (!isConnected)
            GestureDetector(
              onTap: onReconnect,
              child: const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Text(
                  'Reconectar',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF38BDF8),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Visor digital superior do elevador com andar e setas de direção
class _ElevatorTopDisplay extends StatelessWidget {
  final bool isConnected;
  final bool hasReceivedState;
  final int andarAtual;
  final bool isMoving;
  final String direcao;
  final int? destino;

  const _ElevatorTopDisplay({
    required this.isConnected,
    required this.hasReceivedState,
    required this.andarAtual,
    required this.isMoving,
    required this.direcao,
    required this.destino,
  });

  @override
  Widget build(BuildContext context) {
    final bool goingUp = isMoving && direcao == 'SUBINDO';
    final bool goingDown = isMoving && direcao == 'DESCENDO';

    final Color activeArrowColor = const Color(0xFFF59E0B);
    final Color inactiveArrowColor = Colors.white12;

    String subtitle;
    Color subtitleColor;

    if (!isConnected) {
      subtitle = 'PAINEL OFFLINE';
      subtitleColor = const Color(0xFFEF4444);
    } else if (!hasReceivedState) {
      subtitle = 'SINCRONIZANDO ANDAR...';
      subtitleColor = Colors.white54;
    } else if (goingUp) {
      subtitle = 'SUBINDO PARA O ANDAR ${destino ?? '?'}';
      subtitleColor = activeArrowColor;
    } else if (goingDown) {
      subtitle = 'DESCENDO PARA O ANDAR ${destino ?? '?'}';
      subtitleColor = activeArrowColor;
    } else {
      subtitle = 'PARADO NO ANDAR $andarAtual';
      subtitleColor = const Color(0xFF38BDF8);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1E242D),
            Color(0xFF13171D),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFF333C4A),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            'ANDAR',
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 2.5,
              fontWeight: FontWeight.w700,
              color: Colors.white38,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Número grande do andar
              Text(
                hasReceivedState ? '$andarAtual' : '-',
                style: TextStyle(
                  fontSize: 80,
                  height: 1.0,
                  fontWeight: FontWeight.w800,
                  color: hasReceivedState
                      ? const Color(0xFFF8FAFC)
                      : Colors.white24,
                  shadows: hasReceivedState
                      ? [
                          Shadow(
                            color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
                            blurRadius: 20,
                          ),
                        ]
                      : null,
                ),
              ),
              const SizedBox(width: 24),
              // Coluna com as setas de direção (Subindo / Descendo)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.arrow_upward_rounded,
                    size: 42,
                    color: goingUp ? activeArrowColor : inactiveArrowColor,
                    shadows: goingUp
                        ? [
                            Shadow(
                              color: activeArrowColor.withValues(alpha: 0.8),
                              blurRadius: 16,
                            ),
                          ]
                        : null,
                  ),
                  const SizedBox(height: 4),
                  Icon(
                    Icons.arrow_downward_rounded,
                    size: 42,
                    color: goingDown ? activeArrowColor : inactiveArrowColor,
                    shadows: goingDown
                        ? [
                            Shadow(
                              color: activeArrowColor.withValues(alpha: 0.8),
                              blurRadius: 16,
                            ),
                          ]
                        : null,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: subtitleColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: subtitleColor.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              subtitle,
              style: TextStyle(
                fontSize: 12,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
                color: subtitleColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner de feedback para chamadas aceitas ou recusadas pelo ESP32
class _FeedbackBanner extends StatelessWidget {
  final String status;
  final String message;

  const _FeedbackBanner({
    required this.status,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    Color color;
    IconData icon;

    switch (status) {
      case 'ACEITA':
        color = const Color(0xFF22C55E);
        icon = Icons.check_circle_outline_rounded;
        break;
      case 'RECUSADA':
        color = const Color(0xFFEF4444);
        icon = Icons.block_rounded;
        break;
      default:
        color = const Color(0xFF38BDF8);
        icon = Icons.info_outline_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Placa metálica vertical contendo os dois botões circulares do elevador
class _ElevatorButtonPlate extends StatelessWidget {
  final bool enabled;
  final int? currentFloor;
  final int? targetFloor;
  final bool isMoving;
  final void Function(int floor) onCallFloor;

  const _ElevatorButtonPlate({
    required this.enabled,
    required this.currentFloor,
    required this.targetFloor,
    required this.isMoving,
    required this.onCallFloor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 44),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2A313D),
            Color(0xFF1A1F27),
          ],
        ),
        borderRadius: BorderRadius.circular(36),
        border: Border.all(
          color: const Color(0xFF3E4756),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Botão Andar 2 (em cima, como em elevadores reais)
          _CircularElevatorButton(
            floorNumber: 2,
            enabled: enabled,
            isCurrentFloor: !isMoving && currentFloor == 2,
            isTargetFloor: isMoving && targetFloor == 2,
            onTap: () => onCallFloor(2),
          ),
          const SizedBox(height: 28),
          // Botão Andar 1 (embaixo)
          _CircularElevatorButton(
            floorNumber: 1,
            enabled: enabled,
            isCurrentFloor: !isMoving && currentFloor == 1,
            isTargetFloor: isMoving && targetFloor == 1,
            onTap: () => onCallFloor(1),
          ),
        ],
      ),
    );
  }
}

/// Botão circular individual com aro metálico e LED iluminado
class _CircularElevatorButton extends StatelessWidget {
  final int floorNumber;
  final bool enabled;
  final bool isCurrentFloor;
  final bool isTargetFloor;
  final VoidCallback onTap;

  const _CircularElevatorButton({
    required this.floorNumber,
    required this.enabled,
    required this.isCurrentFloor,
    required this.isTargetFloor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Define a cor do LED ao redor do botão conforme o estado
    Color ringColor;
    Color textColor;
    List<BoxShadow> glowShadows = [];

    if (!enabled) {
      ringColor = const Color(0xFF3A414E);
      textColor = Colors.white24;
    } else if (isTargetFloor) {
      // Chamado e em deslocamento: brilho âmbar intenso
      ringColor = const Color(0xFFF59E0B);
      textColor = const Color(0xFFFBBF24);
      glowShadows = [
        BoxShadow(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.55),
          blurRadius: 18,
          spreadRadius: 2,
        ),
      ];
    } else if (isCurrentFloor) {
      // Elevador parado neste andar: brilho azul-ciano suave
      ringColor = const Color(0xFF38BDF8);
      textColor = const Color(0xFF7DD3FC);
      glowShadows = [
        BoxShadow(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
          blurRadius: 14,
          spreadRadius: 1,
        ),
      ];
    } else {
      // Disponível para chamada: aro metálico claro
      ringColor = const Color(0xFF94A3B8);
      textColor = const Color(0xFFF1F5F9);
    }

    return Container(
      width: 104,
      height: 104,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: glowShadows,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ringColor,
            ringColor.withValues(alpha: 0.45),
          ],
        ),
      ),
      padding: const EdgeInsets.all(5), // Espessura do aro LED/metálico
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled ? onTap : null,
          splashColor: const Color(0xFFF59E0B).withValues(alpha: 0.3),
          child: Ink(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-0.25, -0.25),
                radius: 0.95,
                colors: enabled
                    ? const [
                        Color(0xFF2E3643),
                        Color(0xFF171B22),
                      ]
                    : const [
                        Color(0xFF1E222A),
                        Color(0xFF14171D),
                      ],
              ),
            ),
            child: Center(
              child: Text(
                '$floorNumber',
                style: TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}