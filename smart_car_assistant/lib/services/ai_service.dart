import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'weather_service.dart';
import 'car_telemetry_service.dart';

class AIService {
  final String _apiKey = dotenv.env['OPENAI_API_KEY'] ?? '';
  final String _baseUrl = dotenv.env['OPENAI_BASE_URL'] ?? 'https://api.openai.com/v1';
  final String _model = dotenv.env['AI_MODEL'] ?? 'gpt-4o-mini';
  
  final WeatherService _weatherService = WeatherService();
  final CarTelemetryService _telemetryService = CarTelemetryService();

  Future<String> enviarMensagem(String comandoUsuario, Position? posicao, String ultimasMensagens) async {
    // 1. Fetches real-time localized weather via GPS
    String infoClima = "Sem dados de clima no momento.";
    String cidade = "sua localização";
    
    if (posicao != null) {
      final weather = await _weatherService.obterClima(posicao.latitude, posicao.longitude);
      infoClima = "Clima atual em ${weather.cityName}: ${weather.temperature}°C, ${weather.description}, Umidade ${weather.humidity}%, Vento ${weather.windSpeed}m/s.";
      cidade = weather.cityName;
    } else {
      // Fallback to mock weather data so AI is always aware and conversational
      final weather = WeatherData.mock();
      infoClima = "Clima atual em ${weather.cityName}: ${weather.temperature}°C, ${weather.description}, Umidade ${weather.humidity}%, Vento ${weather.windSpeed}m/s.";
      cidade = weather.cityName;
    }

    // 2. Query vehicle telemetries (CAN Bus)
    String infoCarro = _telemetryService.obterDescricaoParaIA();

    // 3. Builds detailed context for Abraão IA
    String dadosContexto = "O usuário está dirigindo um carro. Localização atual: $cidade.";
    dadosContexto += " $infoClima";
    dadosContexto += " | INFO DO CARRO EM TEMPO REAL: $infoCarro";
    
    if (posicao != null) {
      dadosContexto += " Coordenadas GPS: Lat ${posicao.latitude}, Lon ${posicao.longitude}.";
    }
    
    if (ultimasMensagens.isNotEmpty) {
      dadosContexto += " Mensagens de texto recebidas no celular do usuário: [$ultimasMensagens].";
    }

    String respostaFinal = "";

    // 4. Check if in Demo Mode (API Key not set)
    if (_apiKey.isEmpty || _apiKey == 'SUA_CHAVE_DE_API_DA_IA') {
      respostaFinal = _obterRespostaMock(comandoUsuario, cidade, infoClima, ultimasMensagens);
    } else {
      try {
        final String url = _baseUrl.endsWith('/chat/completions') ? _baseUrl : '$_baseUrl/chat/completions';
        
        final response = await http.post(
          Uri.parse(url),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $_apiKey',
          },
          body: jsonEncode({
            'model': _model, 
            'messages': [
              {
                'role': 'system',
                'content': 'Você é o Abraão, o assistente de bordo inteligente do carro. Você é sábio, acolhedor e focado na segurança do trajeto, conhece a Bíblia profundamente e tem controle virtual direto do carro (Motor, Ar Condicionado, Trancas, Vidros e Faróis). Contexto do carro e ambiente atual: $dadosContexto. '
                           'Você deve responder o motorista com carinho e brevidade (máximo de 50 palavras). '
                           'Se o usuário pedir para ligar/desligar o ar (ou definir temperatura), trancar/destrancar as portas, ligar/desligar o motor, abrir/fechar vidros ou alterar faróis, confirme a ação de forma calorosa, natural e mencione que a ação foi realizada. '
                           'Se o usuário disser "olá Abraão, quais as novidades para hoje?", faça um resumo unificado super rápido com clima da cidade atual, o trânsito geral, mencione as mensagens recentes no celular e finalize com uma brevíssima palavra bíblica de força e fé para o dia.'
              },
              {
                'role': 'user',
                'content': comandoUsuario
              }
            ],
            'temperature': 0.6,
          }),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          respostaFinal = data['choices'][0]['message']['content'].toString().trim();
        } else {
          respostaFinal = 'Erro na central de comando veicular: Código ${response.statusCode}. Executando ação em contingência local.';
          // Fallback to local simulation when API errors out
          respostaFinal = _obterRespostaMock(comandoUsuario, cidade, infoClima, ultimasMensagens);
        }
      } catch (e) {
        respostaFinal = 'Conexão de rede oscilando. Executando ação via processamento nativo local.';
        respostaFinal = _obterRespostaMock(comandoUsuario, cidade, infoClima, ultimasMensagens);
      }
    }

    // 5. Intercept and execute physical CAN Bus actions based on text semantical analysis
    _processarComandoVeiculo(comandoUsuario, respostaFinal);

    return respostaFinal;
  }

  // Double semantic processor (both user input and AI output) to guarantee state changes
  void _processarComandoVeiculo(String userCmd, String aiResponse) {
    final text = "${userCmd.toLowerCase()} | ${aiResponse.toLowerCase()}";

    // A. Engine Controls
    if (text.contains('ligar motor') || text.contains('liga o motor') || text.contains('liga o carro') || text.contains('ligar o carro') || text.contains('partida no motor') || text.contains('dar partida')) {
      _telemetryService.setEngine(true);
    } else if (text.contains('desligar motor') || text.contains('desliga o motor') || text.contains('desliga o carro') || text.contains('desligar o carro') || text.contains('parar o motor') || text.contains('desligue o motor')) {
      _telemetryService.setEngine(false);
    }

    // B. Doors / Locks Controls
    if (text.contains('destrancar') || text.contains('destranca o carro') || text.contains('abrir as portas') || text.contains('destranque o carro') || text.contains('abrir o carro') || text.contains('destranque as portas')) {
      _telemetryService.setLocked(false);
    } else if (text.contains('trancar') || text.contains('tranca o carro') || text.contains('fechar as portas') || text.contains('tranque o carro') || text.contains('fechar o carro') || text.contains('tranque as portas')) {
      _telemetryService.setLocked(true);
    }

    // C. Climate / AC Controls
    if (text.contains('desligar ar') || text.contains('desliga o ar') || text.contains('desligar ar condicionado') || text.contains('desligue o ar')) {
      _telemetryService.setAC(false);
    } else if (text.contains('ligar ar') || text.contains('liga o ar') || text.contains('ligar ar condicionado') || text.contains('ligue o ar')) {
      _telemetryService.setAC(true);
    }

    // Capture explicit temp adjustments (e.g. ar em 21 graus, ar condicionado para 23, temp 20)
    final RegExp tempRegex = RegExp(r'(?:ar em|ar para|temperatura para|ar condicionado em|ar condicionado para|graus|ajustar ar para|coloque em)\s*(\d{2})');
    final match = tempRegex.firstMatch(text);
    if (match != null) {
      final double? parsedTemp = double.tryParse(match.group(1) ?? '');
      if (parsedTemp != null) {
        _telemetryService.setAC(true, temp: parsedTemp);
      }
    }

    // D. Windows / Glass Controls
    if (text.contains('abrir vidros') || text.contains('abra os vidros') || text.contains('abrir as janelas') || text.contains('abra as janelas') || text.contains('abrir janela')) {
      _telemetryService.setWindows(false);
    } else if (text.contains('fechar vidros') || text.contains('fecha os vidros') || text.contains('fechar as janelas') || text.contains('feche as janelas') || text.contains('fechar janela') || text.contains('feche os vidros')) {
      _telemetryService.setWindows(true);
    }

    // E. Headlights Controls
    if (text.contains('apagar faro') || text.contains('desligar faro') || text.contains('apague os faro') || text.contains('desligar as luzes')) {
      _telemetryService.setHeadlights('off');
    } else if (text.contains('ligar faro') || text.contains('acender faro') || text.contains('ligar as luzes') || text.contains('acenda os faro')) {
      _telemetryService.setHeadlights('on');
    } else if (text.contains('farol no automa') || text.contains('farol em automa') || text.contains('luzes no automa')) {
      _telemetryService.setHeadlights('auto');
    }
  }

  // Generates intelligent, responsive mock replies when unkeyed (Bible, Weather, Notifications, Car)
  String _obterRespostaMock(String comando, String cidade, String clima, String mensagens) {
    final cmd = comando.toLowerCase();
    
    // Command combinations
    if (cmd.contains('ligar motor') || cmd.contains('liga o motor') || cmd.contains('liga o carro') || cmd.contains('dar partida')) {
      return 'Abraão: Motor ligado com sucesso. Todos os sistemas auxiliares estão ativos. Acelere com segurança sob a benção de Deus!';
    }
    if (cmd.contains('desligar motor') || cmd.contains('desliga o motor') || cmd.contains('desliga o carro') || cmd.contains('desligue o motor')) {
      return 'Abraão: Motor desligado e freio de estacionamento acionado. Tenha um excelente descanso!';
    }
    if (cmd.contains('destrancar') || cmd.contains('destranca') || cmd.contains('abrir o carro')) {
      return 'Abraão: Portas destrancadas e luzes de cortesia acesas. Seja bem-vindo de volta!';
    }
    if (cmd.contains('trancar') || cmd.contains('tranca') || cmd.contains('tranque')) {
      return 'Abraão: Carro trancado com segurança. Todos os vidros subiram e os alarmes estão operantes.';
    }
    if (cmd.contains('abrir vidros') || cmd.contains('abra os vidros') || cmd.contains('abrir as janelas')) {
      return 'Abraão: Vidros abertos para ventilação da cabine.';
    }
    if (cmd.contains('fechar vidros') || cmd.contains('feche os vidros') || cmd.contains('fechar as janelas')) {
      return 'Abraão: Vidros totalmente fechados. O isolamento acústico está ativo.';
    }
    if (cmd.contains('ar condicionado') || cmd.contains('ar em') || cmd.contains('temperatura') || cmd.contains('ligue o ar') || cmd.contains('liga o ar')) {
      final RegExp tempRegex = RegExp(r'(\d{2})');
      final match = tempRegex.firstMatch(cmd);
      final tempStr = match != null ? "${match.group(1)}°C" : "22°C";
      return 'Abraão: Climatizador digital ativo. Ar-condicionado ajustado para $tempStr para o seu conforto.';
    }
    if (cmd.contains('farol') || cmd.contains('faróis') || cmd.contains('luzes')) {
      if (cmd.contains('desligar') || cmd.contains('apagar')) {
        return 'Abraão: Faróis desligados. Lembre-se de ligá-los em túneis ou se anoitecer!';
      }
      if (cmd.contains('automático') || cmd.contains('auto')) {
        return 'Abraão: Sistema de iluminação ajustado para Automático. Ativaremos os faróis se o sensor detectar pouca luz.';
      }
      return 'Abraão: Faróis principais acesos em modo contínuo. Pista iluminada!';
    }

    if (cmd.contains('novidade') || cmd.contains('novidades') || (cmd.contains('olá') && cmd.contains('abraão'))) {
      String msgStatus = mensagens.isEmpty 
          ? "sem mensagens novas no celular."
          : "você tem mensagens pendentes no painel.";
      return 'Olá! Sou o Abraão. Novidades: clima em $cidade com $clima. Pistas locais fluindo bem e você está $msgStatus Para hoje, guarde Josué 1:9: "Não se apavore, pois o Senhor estará com você por onde andar". Vá com fé!';
    }

    if (cmd.contains('bíblia') || cmd.contains('palavra') || cmd.contains('versículo') || cmd.contains('deus') || cmd.contains('fe') || cmd.contains('fé')) {
      return 'Olá! Sou o Abraão. No trânsito da vida, lembre-se de Salmos 121:8: "O Senhor guardará a tua saída e a tua entrada, desde agora e para sempre". Sua viagem está sob proteção!';
    }
    
    if (cmd.contains('clima') || cmd.contains('tempo') || cmd.contains('chover') || cmd.contains('temperatura')) {
      return 'Abraão informa: Sensor de clima ativo! Em $cidade, o clima está com $clima. Excelente trajeto para dirigir!';
    }
    
    if (cmd.contains('mensagem') || cmd.contains('whatsapp') || cmd.contains('celular') || cmd.contains('notificação')) {
      if (mensagens.isEmpty) {
        return 'Abraão informa: Nenhuma notificação de texto recente no celular. Mantenha o foco na pista!';
      }
      final lista = mensagens.split(' | ');
      final primeira = lista.first;
      return 'Abraão informa: Você tem ${lista.length} mensagens. A mais recente é: "$primeira". Se for ler ou responder, pare o veículo por segurança!';
    }

    if (cmd.contains('trânsito') || cmd.contains('tráfego') || cmd.contains('congestionamento')) {
      return 'Abraão informa: Central de Tráfego ativa. Vias em $cidade fluindo normalmente nesta faixa. Reduza em caso de chuva!';
    }

    return 'Olá! Sou o Abraão. Monitorando seu trajeto em $cidade. Diga comandos como "ligar motor", "trancar portas", "ligar ar em 20 graus" ou peça uma palavra da Bíblia!';
  }
}
