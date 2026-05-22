import 'dart:async';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_notification_listener/flutter_notification_listener.dart';
import '../services/ai_service.dart';
import '../services/weather_service.dart';
import '../services/car_audio_handler.dart';
import '../services/car_telemetry_service.dart';
import '../theme/app_theme.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with TickerProviderStateMixin {
  final AIService _aiService = AIService();
  final WeatherService _weatherService = WeatherService();
  final MyAudioHandler _audioHandler = MyAudioHandler();
  final CarTelemetryService _telemetryService = CarTelemetryService();
  
  late stt.SpeechToText _speech;
  late FlutterTts _tts;
  
  // Animation controllers for glowing effects
  late AnimationController _rippleController;
  late AnimationController _speedController;
  
  bool _estaOuvindo = false;
  bool _carregando = false;
  String _textoOuvido = "Pressione o microfone e fale...";
  String _respostaIA = "Central Multimídia integrada. Abraão pronto para sua viagem.";
  Position? _posicaoAtual;
  WeatherData? _weatherData;
  
  // Simulated speed telemetry
  double _currentSpeed = 0.0;
  Timer? _telemetryTimer;
  
  // Notifications history (WhatsApp, SMS, etc.)
  final List<String> _historicoMensagens = [];

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
    _tts = FlutterTts();
    
    // 1. Listen to Virtual CAN Bus telemetry changes
    _telemetryService.addListener(_onTelemetryChanged);
    
    // 2. Wave ripple animation when microphone is active
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    
    // 3. Speedometer cruise animation controller
    _speedController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..addListener(() {
        setState(() {
          // If the engine is ON, we cruise. If OFF, speed drops to 0.
          if (_telemetryService.engineOn) {
            _currentSpeed = _speedController.value * 72.0; // Cruise speed
          } else {
            _currentSpeed = 0.0;
          }
        });
      });

    _configurarTTS();
    _atualizarLocalizacaoGPS();
    _iniciarEscutaNotificacoes();
    
    // 4. Start periodic simulated telemetry fluctuations (discharging battery, updating tire temp)
    _telemetryTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (_telemetryService.engineOn) {
        _telemetryService.simularFlutuacaoTelemetria(_currentSpeed);
      }
    });

    // Start cruising if engine is active initially (for fallback safety)
    if (_telemetryService.engineOn) {
      _speedController.forward();
    }
  }

  @override
  void dispose() {
    _telemetryTimer?.cancel();
    _telemetryService.removeListener(_onTelemetryChanged);
    _rippleController.dispose();
    _speedController.dispose();
    _tts.stop();
    super.dispose();
  }

  void _onTelemetryChanged() {
    setState(() {
      // Re-trigger speed controller when engine changes state
      if (_telemetryService.engineOn && !_speedController.isAnimating && _currentSpeed == 0) {
        _speedController.forward(from: 0.0);
      } else if (!_telemetryService.engineOn) {
        _speedController.stop();
        _currentSpeed = 0.0;
      }
    });
  }

  void _configurarTTS() async {
    await _tts.setLanguage("pt-BR");
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
  }

  // Real-time System Notification monitoring stream
  void _iniciarEscutaNotificacoes() async {
    try {
      bool? hasPermission = await FlutterNotificationListener.hasPermission();
      if (hasPermission == false) {
        await FlutterNotificationListener.openPermissionSettings();
      }

      FlutterNotificationListener.startListener();
      FlutterNotificationListener.toStream().listen((notification) {
        if (notification.text != null && notification.title != null) {
          setState(() {
            String novaMensagem = "${notification.title}: ${notification.text}";
            _historicoMensagens.add(novaMensagem);
            
            // Keeps last 5 notifications to prevent memory swelling
            if (_historicoMensagens.length > 5) {
              _historicoMensagens.removeAt(0);
            }
          });
          
          // Auto-announce incoming message aloud safely
          _tts.speak("Nova mensagem de ${notification.title}");
        }
      });
    } catch (e) {
      debugPrint("Erro ao escutar notificações: $e");
    }
  }

  // Updates current GPS location and fetches real weather
  Future<void> _atualizarLocalizacaoGPS() async {
    try {
      bool servicoAtivo = await Geolocator.isLocationServiceEnabled();
      if (!servicoAtivo) return;

      LocationPermission permissao = await Geolocator.checkPermission();
      if (permissao == LocationPermission.denied) {
        permissao = await Geolocator.requestPermission();
        if (permissao == LocationPermission.denied) return;
      }
      
      Position posicao = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high
      );
      
      setState(() {
        _posicaoAtual = posicao;
      });

      // Updates weather data card based on coordinates
      final weather = await _weatherService.obterClima(posicao.latitude, posicao.longitude);
      setState(() {
        _weatherData = weather;
      });
    } catch (e) {
      debugPrint("Erro ao buscar GPS/Clima: $e");
    }
  }

  void _alternarEscuta() async {
    if (!_estaOuvindo) {
      bool disponivel = await _speech.initialize(
        onStatus: (status) {
          if (status == 'notListening') {
            setState(() {
              _estaOuvindo = false;
              _rippleController.stop();
              _audioHandler.setListening(false);
            });
          }
        },
        onError: (erro) {
          setState(() {
            _estaOuvindo = false;
            _rippleController.stop();
            _audioHandler.setListening(false);
          });
        }
      );
      
      if (disponivel) {
        setState(() {
          _estaOuvindo = true;
          _textoOuvido = "Ouvindo cabine...";
        });
        _rippleController.repeat();
        
        // Mirror on car screen
        _audioHandler.setListening(true);

        _speech.listen(
          onResult: (resultado) {
            setState(() {
              _textoOuvido = resultado.recognizedWords;
              if (resultado.finalResult) {
                _enviarParaIA(_textoOuvido);
              }
            });
          },
          localeId: "pt_BR",
        );
      }
    } else {
      setState(() {
        _estaOuvindo = false;
        _rippleController.stop();
      });
      _speech.stop();
      _audioHandler.setListening(false);
    }
  }

  void _enviarParaIA(String comando) async {
    if (comando.isEmpty) return;

    setState(() {
      _carregando = true;
      _respostaIA = "Consultando barramento do veículo e telemetrias...";
    });

    await _tts.stop();
    _audioHandler.setThinking();

    // Trigger speedometer surge when accelerating/communicating
    if (_telemetryService.engineOn) {
      _speedController.forward(from: 0.3);
    }

    // Dynamic unifications (GPS location, local weather, texts block)
    String blocoMensagens = _historicoMensagens.join(" | ");
    String resposta = await _aiService.enviarMensagem(comando, _posicaoAtual, blocoMensagens);

    setState(() {
      _respostaIA = resposta;
      _carregando = false;
    });

    // Speak response out loud and mirror status on Car Screen
    _audioHandler.setSpeaking(true, text: resposta);
    await _tts.speak(resposta);
    _audioHandler.setSpeaking(false);
  }

  // Quick taps shortcut handler
  void _acionarShortcut(String prompt, String label) {
    setState(() {
      _textoOuvido = label;
    });
    _enviarParaIA(prompt);
  }

  @override
  Widget build(BuildContext context) {
    final weather = _weatherData ?? WeatherData.mock();
    final battery = _telemetryService.batteryLevel;
    final range = _telemetryService.rangeKm;
    final tires = _telemetryService.tirePressures;
    
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppTheme.premiumBgGradient,
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: [
                // 1. App Bar with Dynamic Telemetry Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _telemetryService.engineOn ? AppTheme.neonGreen : Colors.white24,
                            boxShadow: [
                              if (_telemetryService.engineOn)
                                const BoxShadow(
                                  color: AppTheme.neonGreen,
                                  blurRadius: 6,
                                  spreadRadius: 1,
                                )
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _telemetryService.engineOn ? 'OBD-II CAN: CONECTADO' : 'OBD-II CAN: STANDBY',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white.withOpacity(_telemetryService.engineOn ? 0.8 : 0.4),
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          'ABRAÃO IA V2.0',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.neonCyan.withOpacity(0.8),
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.refresh, color: AppTheme.neonCyan, size: 20),
                          onPressed: _atualizarLocalizacaoGPS,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // 2. High-End Dashboard Telemetries
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // A. Simulated Glowing Circular Speedometer
                    Expanded(
                      flex: 4,
                      child: GestureDetector(
                        onTap: () {
                          if (_telemetryService.engineOn) {
                            _speedController.forward(from: 0.0);
                          } else {
                            _enviarParaIA("ligar o motor");
                          }
                        },
                        child: AspectRatio(
                          aspectRatio: 1.0,
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppTheme.surface,
                              border: Border.all(
                                color: _telemetryService.engineOn 
                                    ? AppTheme.neonCyan.withOpacity(0.15) 
                                    : Colors.white.withOpacity(0.02)
                              ),
                            ),
                            padding: const EdgeInsets.all(12),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CustomPaint(
                                  size: const Size.fromRadius(80),
                                  painter: SpeedometerPainter(
                                    _currentSpeed,
                                    activeColor: _telemetryService.engineOn ? AppTheme.neonCyan : Colors.white24,
                                  ),
                                ),
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _telemetryService.engineOn ? _currentSpeed.toStringAsFixed(0) : "OFF",
                                      style: TextStyle(
                                        fontSize: _telemetryService.engineOn ? 36 : 24,
                                        fontWeight: FontWeight.w900,
                                        color: _telemetryService.engineOn ? Colors.white : Colors.white38,
                                      ),
                                    ),
                                    Text(
                                      _telemetryService.engineOn ? 'km/h' : 'MOTOR',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: _telemetryService.engineOn ? AppTheme.neonCyan : Colors.white30,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // B. Glassmorphic Live GPS Weather Widget
                    Expanded(
                      flex: 5,
                      child: AspectRatio(
                        aspectRatio: 1.25,
                        child: Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(10.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.location_on, size: 14, color: AppTheme.neonOrange),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        weather.cityName.toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                          color: AppTheme.neonOrange,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '${weather.temperature.toStringAsFixed(1)}°C',
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  weather.description.toLowerCase(),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white.withOpacity(0.7),
                                  ),
                                ),
                                Row(
                                  children: [
                                    Icon(Icons.water_drop, size: 11, color: Colors.blue[300]),
                                    const SizedBox(width: 2),
                                    Text(
                                      '${weather.humidity}%',
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                    const SizedBox(width: 6),
                                    Icon(Icons.air, size: 11, color: Colors.teal[300]),
                                    const SizedBox(width: 2),
                                    Text(
                                      '${weather.windSpeed}m/s',
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // 3. New Feature: High-End Vehicle Status & Tire Pressure Widget
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'TELEMETRIA DE BORDOS & CAN BUS',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.white60,
                                letterSpacing: 1.0,
                              ),
                            ),
                            Text(
                              '${battery.toStringAsFixed(0)}% BATERIA (E-DRIVE)',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.neonGreen,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        // Battery Bar
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: battery / 100.0,
                            backgroundColor: Colors.white12,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              battery > 20.0 ? AppTheme.neonGreen : AppTheme.neonRed,
                            ),
                            minHeight: 6,
                          ),
                        ),
                        const SizedBox(height: 12),
                        
                        // Autonomous and Tires grid
                        Row(
                          children: [
                            // Autonomy indicator
                            Expanded(
                              flex: 4,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Text(
                                    'AUTONOMIA EST.',
                                    style: TextStyle(fontSize: 9, color: Colors.white38),
                                  ),
                                  Text(
                                    '${range.toStringAsFixed(0)} km',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _telemetryService.locked ? 'PORTAS: TRANCADAS' : 'PORTAS: DESTRANCADAS',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: _telemetryService.locked ? Colors.white60 : AppTheme.neonOrange,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(width: 1, height: 50, color: Colors.white10),
                            const SizedBox(width: 12),
                            
                            // Tires diagram
                            Expanded(
                              flex: 5,
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                                    children: [
                                      _buildTireIndicator('D.E', tires['FL']!),
                                      _buildTireIndicator('D.D', tires['FR']!),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                                    children: [
                                      _buildTireIndicator('T.E', tires['RL']!),
                                      _buildTireIndicator('T.D', tires['RR']!),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 4. New Feature: Futuristic Car Glassmorphic Command Center (Tactile actions)
                Card(
                  color: Colors.white.withOpacity(0.02),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withOpacity(0.05)),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 14.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'PAINEL DE COMANDO DO VEÍCULO',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white60,
                            letterSpacing: 1.0,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        
                        Row(
                          children: [
                            // 1. ENGINE TOGGLE BUTTON
                            Expanded(
                              child: _buildGlassButton(
                                icon: Icons.power_settings_new,
                                label: 'PARTIDA',
                                status: _telemetryService.engineOn ? 'ON' : 'OFF',
                                activeColor: AppTheme.neonGreen,
                                isActive: _telemetryService.engineOn,
                                onTap: () => _telemetryService.toggleEngine(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // 2. LOCKS TOGGLE
                            Expanded(
                              child: _buildGlassButton(
                                icon: _telemetryService.locked ? Icons.lock : Icons.lock_open,
                                label: 'PORTAS',
                                status: _telemetryService.locked ? 'TRANCADO' : 'ABERTO',
                                activeColor: AppTheme.neonCyan,
                                isActive: _telemetryService.locked,
                                onTap: () => _telemetryService.toggleLocks(),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        
                        Row(
                          children: [
                            // 3. CLIMATE AC WIDGET (WITH TEMPERATURE ADJUSTMENT)
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppTheme.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: _telemetryService.acOn 
                                        ? AppTheme.neonOrange.withOpacity(0.2) 
                                        : Colors.white.withOpacity(0.04)
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                child: Row(
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.remove, color: Colors.white70, size: 18),
                                      onPressed: _telemetryService.acOn 
                                          ? () => _telemetryService.decrementTemperature() 
                                          : null,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                    ),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => _telemetryService.setAC(!_telemetryService.acOn),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.ac_unit, 
                                              color: _telemetryService.acOn ? AppTheme.neonOrange : Colors.white30,
                                              size: 18,
                                            ),
                                            Text(
                                              _telemetryService.acOn 
                                                  ? '${_telemetryService.acTemperature.toStringAsFixed(0)}°C' 
                                                  : 'AC OFF',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: _telemetryService.acOn ? Colors.white : Colors.white30,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.add, color: Colors.white70, size: 18),
                                      onPressed: _telemetryService.acOn 
                                          ? () => _telemetryService.incrementTemperature() 
                                          : null,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // 4. WINDOWS WIDGET
                            Expanded(
                              child: _buildGlassButton(
                                icon: Icons.unfold_less,
                                label: 'VIDROS',
                                status: _telemetryService.windowsClosed ? 'FECHADOS' : 'ABERTOS',
                                activeColor: AppTheme.neonCyan,
                                isActive: _telemetryService.windowsClosed,
                                onTap: () => _telemetryService.toggleWindows(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // 5. LIGHTS WIDGET
                            Expanded(
                              child: _buildGlassButton(
                                icon: Icons.highlight,
                                label: 'FARÓIS',
                                status: _telemetryService.headlights.toUpperCase(),
                                activeColor: AppTheme.neonGreen,
                                isActive: _telemetryService.headlights != 'off',
                                onTap: () => _telemetryService.cycleHeadlights(),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 5. Driver Assistant Panel - Response Box
                Card(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.surfaceBorder.withOpacity(0.3), width: 1.2),
                    ),
                    padding: const EdgeInsets.all(16.0),
                    height: 140,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.support_agent, 
                              color: _carregando ? AppTheme.neonOrange : AppTheme.neonCyan, 
                              size: 20,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _carregando ? 'PROCESSANDO...' : 'ABRAÃO',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: _carregando ? AppTheme.neonOrange : AppTheme.neonCyan,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 12, color: Colors.white10),
                        Expanded(
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: Text(
                              _respostaIA,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                height: 1.3,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 6. Horizontal Suggestion Short-Taps Cards (Essential for safe driving)
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _buildShortcutCard(
                        "🔥 Abraão, novidades?",
                        "Olá Abraão, quais as novidades para hoje?",
                        "🔥 Novidades do Dia"
                      ),
                      _buildShortcutCard(
                        "⚡ Ligar Motor",
                        "Ligue o motor do carro por favor.",
                        "⚡ Ligar Veículo"
                      ),
                      _buildShortcutCard(
                        "❄️ Ar em 21°C",
                        "Ligue o ar condicionado em vinte e um graus.",
                        "❄️ Clima em 21°C"
                      ),
                      _buildShortcutCard(
                        "🔒 Trancar Carro",
                        "Tranque o carro agora.",
                        "🔒 Trancar Portas"
                      ),
                      _buildShortcutCard(
                        "💡 Palavra de Fé",
                        "Fale uma palavra motivadora baseada na Bíblia.",
                        "💡 Palavra de Fé"
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 7. Active System Notifications Overlay Widget
                if (_historicoMensagens.isNotEmpty)
                  Card(
                    color: Colors.redAccent.withOpacity(0.08),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: AppTheme.neonRed, width: 0.6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                      child: Row(
                        children: [
                          const Icon(Icons.mark_chat_unread, color: AppTheme.neonRed, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Mensagem de: ${_historicoMensagens.last}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white70,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),

                // 8. Interactive Microphone Panel with concentric glowing wave ripples
                Column(
                  children: [
                    Text(
                      _estaOuvindo ? "Ouvindo cabine..." : "Você disse: $_textoOuvido",
                      style: TextStyle(
                        fontSize: 12, 
                        color: Colors.white60, 
                        fontStyle: FontStyle.italic,
                        fontWeight: _estaOuvindo ? FontWeight.bold : FontWeight.normal,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    
                    Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Animated Concentric ripples
                          if (_estaOuvindo)
                            ...List.generate(3, (index) {
                              return AnimatedBuilder(
                                animation: _rippleController,
                                builder: (context, child) {
                                  final double progress = (_rippleController.value + (index / 3.0)) % 1.0;
                                  return Container(
                                    width: 60 + (progress * 60),
                                    height: 60 + (progress * 60),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppTheme.neonRed.withOpacity(1.0 - progress),
                                        width: 1.5,
                                      ),
                                    ),
                                  );
                                },
                              );
                            }),
                          
                          // Circular Microphone Button
                          GestureDetector(
                            onTap: _alternarEscuta,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: _estaOuvindo ? AppTheme.activeMicGradient : AppTheme.idleMicGradient,
                                boxShadow: [
                                  BoxShadow(
                                    color: (_estaOuvindo ? AppTheme.neonRed : AppTheme.neonCyan).withOpacity(0.3),
                                    blurRadius: 10,
                                    spreadRadius: 1,
                                  )
                                ],
                              ),
                              child: Icon(
                                _estaOuvindo ? Icons.mic : Icons.mic_none,
                                size: 32,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _estaOuvindo ? "TOQUE PARA CONCLUIR" : "TOQUE E DICTE SEU COMANDO",
                      style: const TextStyle(
                        fontSize: 9, 
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                        color: Colors.white30,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTireIndicator(String label, double psi) {
    // Low pressure threshold is 30.0 PSI
    final isLow = psi < 30.0;
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5,
              height: 10,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(1.5),
                color: isLow ? AppTheme.neonRed : AppTheme.neonGreen,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '$label: ${psi.toStringAsFixed(1)} PSI',
              style: TextStyle(
                fontSize: 10, 
                fontWeight: FontWeight.bold,
                color: isLow ? AppTheme.neonRed : Colors.white70
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGlassButton({
    required IconData icon,
    required String label,
    required String status,
    required Color activeColor,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isActive ? activeColor.withOpacity(0.2) : Colors.white.withOpacity(0.04)
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon, 
              color: isActive ? activeColor : Colors.white30,
              size: 20,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 8, color: Colors.white38),
            ),
            Text(
              status,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: isActive ? Colors.white : Colors.white24,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShortcutCard(String title, String prompt, String label) {
    return GestureDetector(
      onTap: () => _acionarShortcut(prompt, label),
      child: Container(
        margin: const EdgeInsets.only(right: 8.0),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12.0),
        alignment: Alignment.center,
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

// Speedometer arc painter with customizable active tracks
class SpeedometerPainter extends CustomPainter {
  final double speed;
  final Color activeColor;
  
  SpeedometerPainter(this.speed, {required this.activeColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    
    // Background track
    final bgPaint = Paint()
      ..color = Colors.white.withOpacity(0.03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    canvas.drawCircle(center, radius - 4, bgPaint);

    // Active speed arc
    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
      
    // Max 120 km/h scale
    final double angleFactor = (speed / 120.0).clamp(0.0, 1.0);
    final sweepAngle = angleFactor * 2 * 3.1415926;
    
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 4),
      -3.1415926 / 2,
      sweepAngle,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant SpeedometerPainter oldDelegate) {
    return oldDelegate.speed != speed || oldDelegate.activeColor != activeColor;
  }
}
