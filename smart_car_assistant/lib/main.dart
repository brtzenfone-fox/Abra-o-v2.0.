import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:audio_service/audio_service.dart';
import 'services/car_audio_handler.dart';
import 'screens/dashboard_screen.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // 1. Loads API Keys safely via dotenv
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint("Aviso: Arquivo .env nao localizado. Executando em modo de demonstracao.");
  }
  
  // 2. Registers application on the vehicle media systems (Android Auto / Bluetooth)
  try {
    await AudioService.init(
      builder: () => MyAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.seuapp.abraao.channel.audio',
        androidNotificationChannelName: 'Abraão IA',
        androidNotificationOngoing: true,
      ),
    );
  } catch (e) {
    debugPrint("Aviso: AudioService nao pode ser iniciado localmente: $e");
  }
  
  runApp(const AssistenteCarroApp());
}

class AssistenteCarroApp extends StatelessWidget {
  const AssistenteCarroApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Abraão IA',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const DashboardScreen(),
    );
  }
}
