import 'package:flutter/foundation.dart';

class CarTelemetryService extends ChangeNotifier {
  // Singleton pattern
  static final CarTelemetryService _instance = CarTelemetryService._internal();
  factory CarTelemetryService() => _instance;
  CarTelemetryService._internal();

  // Core telemetry states
  bool _engineOn = false;
  bool _locked = true;
  bool _acOn = false;
  double _acTemperature = 22.0;
  double _batteryLevel = 82.0;
  double _rangeKm = 380.0;
  Map<String, double> _tirePressures = {
    'FL': 32.0, // Front Left
    'FR': 32.0, // Front Right
    'RL': 31.0, // Rear Left
    'RR': 28.5, // Rear Right (Simulated slightly low for realistic warnings!)
  };
  String _headlights = 'auto'; // 'off', 'auto', 'on'
  bool _windowsClosed = true;

  // Getters
  bool get engineOn => _engineOn;
  bool get locked => _locked;
  bool get acOn => _acOn;
  double get acTemperature => _acTemperature;
  double get batteryLevel => _batteryLevel;
  double get rangeKm => _rangeKm;
  Map<String, double> get tirePressures => _tirePressures;
  String get headlights => _headlights;
  bool get windowsClosed => _windowsClosed;

  // Setters & Actions
  void setEngine(bool val) {
    if (_engineOn != val) {
      _engineOn = val;
      // Battery drains slightly faster or slower based on engine state in simulation
      if (_engineOn) {
        _batteryLevel = (_batteryLevel - 0.5).clamp(0.0, 100.0);
        _rangeKm = (_batteryLevel * 4.63);
      }
      notifyListeners();
    }
  }

  void toggleEngine() {
    setEngine(!_engineOn);
  }

  void setLocked(bool val) {
    if (_locked != val) {
      _locked = val;
      notifyListeners();
    }
  }

  void toggleLocks() {
    setLocked(!_locked);
  }

  void setAC(bool active, {double? temp}) {
    bool changed = false;
    if (_acOn != active) {
      _acOn = active;
      changed = true;
    }
    if (temp != null && _acTemperature != temp) {
      _acTemperature = temp.clamp(16.0, 28.0);
      changed = true;
    }
    if (changed) {
      notifyListeners();
    }
  }

  void incrementTemperature() {
    _acTemperature = (_acTemperature + 1.0).clamp(16.0, 28.0);
    notifyListeners();
  }

  void decrementTemperature() {
    _acTemperature = (_acTemperature - 1.0).clamp(16.0, 28.0);
    notifyListeners();
  }

  void setWindows(bool closed) {
    if (_windowsClosed != closed) {
      _windowsClosed = closed;
      notifyListeners();
    }
  }

  void toggleWindows() {
    setWindows(!_windowsClosed);
  }

  void setHeadlights(String mode) {
    if (['off', 'auto', 'on'].contains(mode)) {
      _headlights = mode;
      notifyListeners();
    }
  }

  void cycleHeadlights() {
    if (_headlights == 'off') {
      setHeadlights('auto');
    } else if (_headlights == 'auto') {
      setHeadlights('on');
    } else {
      setHeadlights('off');
    }
  }

  // Simulates minor fluctuations (cruising discharges battery, tires warm up!)
  void simularFlutuacaoTelemetria(double currentSpeed) {
    if (currentSpeed > 0) {
      // Cruise battery usage
      _batteryLevel = (_batteryLevel - 0.05).clamp(10.0, 100.0);
      _rangeKm = (_batteryLevel * 4.63);
      
      // Tires warm up slightly when driving
      _tirePressures.forEach((key, value) {
        if (value < 36.0) {
          _tirePressures[key] = double.parse((value + 0.02).toStringAsFixed(2));
        }
      });
    } else {
      // Rest tires stabilize
      _tirePressures.forEach((key, value) {
        if (key == 'RL' && value > 31.0) _tirePressures[key] = value - 0.01;
        if (key == 'RR' && value > 28.5) _tirePressures[key] = value - 0.01;
        if (key != 'RL' && key != 'RR' && value > 32.0) _tirePressures[key] = value - 0.01;
      });
    }
    notifyListeners();
  }

  // Returns a readable string of the car status for AI injection
  String obterDescricaoParaIA() {
    return "Status do Veículo: "
        "Motor: ${_engineOn ? 'LIGADO' : 'DESLIGADO'}. "
        "Portas: ${_locked ? 'TRANCADAS' : 'DESTRANCADAS'}. "
        "Ar Condicionado: ${_acOn ? 'LIGADO em ${_acTemperature.toStringAsFixed(0)}°C' : 'DESLIGADO'}. "
        "Vidros: ${_windowsClosed ? 'FECHADOS' : 'ABERTOS'}. "
        "Faróis: ${_headlights.toUpperCase()}. "
        "Bateria: ${_batteryLevel.toStringAsFixed(0)}% (${_rangeKm.toStringAsFixed(0)} km de autonomia). "
        "Pressão dos Pneus: Diant. Esq: ${_tirePressures['FL']} PSI, Diant. Dir: ${_tirePressures['FR']} PSI, Tras. Esq: ${_tirePressures['RL']} PSI, Tras. Dir: ${_tirePressures['RR']} PSI.";
  }
}
