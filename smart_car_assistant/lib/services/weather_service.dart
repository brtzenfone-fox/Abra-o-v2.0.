import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class WeatherData {
  final String cityName;
  final double temperature;
  final String description;
  final int humidity;
  final double windSpeed;
  final String iconCode;

  WeatherData({
    required this.cityName,
    required this.temperature,
    required this.description,
    required this.humidity,
    required this.windSpeed,
    required this.iconCode,
  });

  factory WeatherData.mock() {
    return WeatherData(
      cityName: 'São Paulo (Simulado)',
      temperature: 22.5,
      description: 'céu limpo e ensolarado',
      humidity: 68,
      windSpeed: 3.6,
      iconCode: '01d',
    );
  }
}

class WeatherService {
  final String _apiKey = dotenv.env['WEATHER_API_KEY'] ?? '';

  Future<WeatherData> obterClima(double lat, double lon) async {
    // Falls back to gorgeous mock data if API key is unconfigured
    if (_apiKey.isEmpty || _apiKey == 'SUA_CHAVE_DA_OPENWEATHER') {
      return WeatherData.mock();
    }

    try {
      final url = 'https://api.openweathermap.org/data/2.5/weather?lat=$lat&lon=$lon&appid=$_apiKey&units=metric&lang=pt_br';
      final response = await http.get(Uri.parse(url));
      
      if (response.statusCode == 200) {
        final dados = jsonDecode(response.body);
        return WeatherData(
          cityName: dados['name'] ?? 'Local Desconhecido',
          temperature: (dados['main']['temp'] as num).toDouble(),
          description: dados['weather'][0]['description'] ?? '',
          humidity: dados['main']['humidity'] ?? 0,
          windSpeed: (dados['wind']['speed'] as num).toDouble(),
          iconCode: dados['weather'][0]['icon'] ?? '01d',
        );
      }
      return WeatherData.mock();
    } catch (e) {
      return WeatherData.mock();
    }
  }
}
