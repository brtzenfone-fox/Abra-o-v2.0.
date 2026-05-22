import os
import requests
import json
import sys
import time
import random

# Force utf-8 stdout encoding for Windows console to support Portuguese and emojis
if sys.platform.startswith('win'):
    import codecs
    sys.stdout = codecs.getwriter('utf-8')(sys.stdout.detach())

def load_env(env_path):
    env_vars = {}
    if os.path.exists(env_path):
        with open(env_path, 'r', encoding='utf-8') as f:
            for line in f:
                line = line.strip()
                if line and not line.startswith('#') and '=' in line:
                    key, val = line.split('=', 1)
                    env_vars[key.strip()] = val.strip()
    return env_vars

# Path to local .env file
ENV_PATH = os.path.join(os.path.dirname(__file__), ".env")
env = load_env(ENV_PATH)

API_KEY = env.get('OPENAI_API_KEY')
BASE_URL = env.get('OPENAI_BASE_URL', 'https://api.openai.com/v1')
MODEL = env.get('AI_MODEL', 'deepseek-chat')

# Simulated Telemetry State
cidade_atual = "São Paulo"
temperatura = 22.5
condicao_clima = "céu limpo e ensolarado"
umidade = 68
vento = 3.6
gps_lat = -23.55052
gps_lon = -46.633308
velocidade = 88.0 # km/h

mensagens_recebidas = [
    "Matheus: Estou a caminho do trabalho",
    "Pai: Deus te abençoe na estrada"
]

def formatar_painel(titulo, artista):
    print(f"\n\x1b[36m┌──────────────────────────────────────────────────────────┐")
    print(f"│ 🌐 [PAINEL DO CARRO] TRANSMISSÃO VEICULAR ATIVA          │")
    print(f"├──────────────────────────────────────────────────────────┤")
    print(f"│  🎵 Título: {titulo:<44} │")
    print(f"│  👤 Artista: {artista:<43} │")
    print(f"└──────────────────────────────────────────────────────────┘\x1b[0m")

def chamar_abraao(pergunta):
    if not API_KEY or API_KEY == "SUA_CHAVE_DE_API_DA_IA":
        print("\n\x1b[33m[Abraão - MODO DEMONSTRAÇÃO]\x1b[0m")
        time.sleep(1)
        return obter_resposta_mock(pergunta)

    # Injeta contexto veicular idêntico ao aplicativo Flutter
    bloco_mensagens = " | ".join(mensagens_recebidas)
    info_clima = f"Clima atual em {cidade_atual}: {temperatura}°C, {condicao_clima}, Umidade {umidade}%, Vento {vento}m/s."
    dados_contexto = f"O usuário está dirigindo um carro. Velocidade atual: {velocidade:.0f} km/h. Localização atual: {cidade_atual}. {info_clima} Coordenadas GPS exatas: Lat {gps_lat}, Lon {gps_lon}."
    if bloco_mensagens:
        dados_contexto += f" Mensagens recentes de texto recebidas no celular do usuário: [{bloco_mensagens}]."

    system_prompt = (
        f"Você é o Abraão, o assistente de bordo inteligente do carro. Você é sábio, acolhedor e focado na segurança do trajeto, "
        f"conhece a Bíblia profundamente e tem acesso ao GPS, Clima e Mensagens do celular. Contexto atual: {dados_contexto}. "
        f"Se o usuário disser \"olá Abraão, quais as novidades para hoje?\" ou perguntar pelas novidades, faça um resumo unificado "
        f"super rápido com o clima da cidade atual, o trânsito geral, mencione as mensagens recentes no celular e finalize com "
        f"uma brevíssima palavra bíblica de força e fé para o dia. Responda de forma extremamente curta, calorosa, natural "
        f"e cativante em português."
    )

    url = f"{BASE_URL}/chat/completions" if not BASE_URL.endswith('/chat/completions') else BASE_URL
    headers = {
        "Content-Type": "application/json",
        "Authorization": f"Bearer {API_KEY}"
    }
    body = {
        "model": MODEL,
        "messages": [
            {"role": "system", "content": system_prompt},
            {"role": "user", "content": pergunta}
        ],
        "temperature": 0.6
    }

    formatar_painel("Pensando...", "Buscando clima, trânsito e Bíblia...")
    print("\x1b[33m[Pensando...] Abraão está preparando suas novidades...\x1b[0m")
    
    try:
        response = requests.post(url, headers=headers, json=body, timeout=12)
        if response.status_code == 200:
            data = response.json()
            resposta = data['choices'][0]['message']['content'].strip()
            return resposta
        else:
            return f"Erro na central de comando: Código {response.status_code}. Detalhes: {response.text}"
    except Exception as e:
        return f"Não consegui me conectar aos servidores de IA: {e}"

def obter_resposta_mock(pergunta):
    cmd = pergunta.toLowerCase() if hasattr(pergunta, 'toLowerCase') else pergunta.lower()
    if 'novidade' in cmd or 'novidades' in cmd or ('olá' in cmd and 'abraão' in cmd):
        msgStatus = "sem mensagens novas no celular." if not mensagens_recebidas else "você tem mensagens recentes no painel."
        return f'Olá! Sou o Abraão. Suas novidades: clima em {cidade_atual} está com {condicao_clima}. Trânsito fluindo bem e {msgStatus} Para hoje, guarde Josué 1:9: "Não se apavore, pois o Senhor, o seu Deus, estará com você por onde você andar". Siga firme!'
    if 'bíblia' in cmd or 'palavra' in cmd or 'versículo' in cmd or 'deus' in cmd or 'fé' in cmd or 'fe' in cmd:
        return 'Olá! Sou o Abraão. No trânsito da vida, lembre-se de Salmos 121:8: "O Senhor guardará a tua saída e a tua entrada, desde agora e para sempre". Sua viagem está sob proteção divina!'
    if 'clima' in cmd or 'tempo' in cmd or 'chover' in cmd or 'temperatura' in cmd:
        return f'Abraão informa: Análise de clima ativa! Em {cidade_atual}, o clima está com {condicao_clima} e temperatura de {temperatura}°C. Excelente trajeto!'
    if 'mensagem' in cmd or 'whatsapp' in cmd or 'celular' in cmd or 'notificação' in cmd:
        if not mensagens_recebidas:
            return 'Abraão informa: Nenhuma notificação recebida recentemente enquanto você dirige. Foco na pista!'
        return f'Abraão informa: Você tem {len(mensagens_recebidas)} mensagens no painel. A mais recente é de {mensagens_recebidas[-1]}. Se for responder, pare o carro!'
    if 'trânsito' in cmd or 'tráfego' in cmd or 'congestionamento' in cmd:
        return f'Abraão informa: Vias principais em {cidade_atual} fluindo normalmente nesta faixa. Atenção aos limites da pista!'
    return f'Olá, eu sou o Abraão! Monitorando seu trajeto em {cidade_atual}. Para ativar a IA completa por voz, configure sua chave no .env!'

def simular_nova_notificacao():
    remetentes = ["Matheus", "Ana Maria", "Pastor Cláudio", "Esposa", "Chefe"]
    conteudos = [
        "A reunião foi remarcada para as 15h.",
        "Não esqueça de comprar o pão no caminho!",
        "Deus abençoe sua viagem irmão, estamos em oração.",
        "Chegou bem? Me avise quando estacionar.",
        "Excelente trabalho no deploy do Abraão!"
    ]
    nova = f"{random.choice(remetentes)}: {random.choice(conteudos)}"
    mensagens_recebidas.append(nova)
    if len(mensagens_recebidas) > 5:
        mensagens_recebidas.pop(0)
    print(f"\n\x1b[31m⚠️  [NOTIFICAÇÃO INTERCEPTADA] Nova mensagem no painel: {nova}\x1b[0m")
    
    # Simula o TTS falando a notificação
    formatar_painel("Falando...", f"Nova mensagem de {nova.split(':')[0]}")
    time.sleep(1.5)

def main():
    global velocidade, temperatura, condicao_clima
    
    while True:
        print("\n" + "=" * 65)
        print("  🛸 \x1b[1;36mABRAÃO — SIMULADOR INTERATIVO DE BORDO (CONECTOR VEÍCULO)\x1b[0m 🛸")
        print("=" * 65)
        print(f" 🛰️  GPS: {cidade_atual} (Lat {gps_lat:.4f}, Lon {gps_lon:.4f})")
        print(f" 🌦️  Clima: {temperatura}°C, {condicao_clima}")
        print(f" ⚡ Velocidade do Carro: \x1b[32m{velocidade:.0f} km/h\x1b[0m")
        print(f" 💬 Notificações Interceptadas: {len(mensagens_recebidas)} mensagens ativas")
        print("-" * 65)
        print(" \x1b[36m🎤 SHORTCUT DE CONSOLE (DIGITE O NÚMERO OU COMANDO):\x1b[0m")
        print(" [1] 🎤 Digitar pergunta / Falar com Abraão")
        print(" [2] 🔥 Olá Abraão, quais as novidades para hoje?")
        print(" [3] 💡 Pedir palavra bíblica de fé")
        print(" [4] 🌦️ Como está o clima na rota?")
        print(" [5] 🚧 Como está o trânsito?")
        print(" [6] 💬 Simular recebimento de nova mensagem (WhatsApp/SMS)")
        print(" [7] 🏎️ Alterar velocidade simulada do carro")
        print(" [8] ❌ Sair")
        print("=" * 65)
        
        escolha = input("\x1b[1mSelecione uma opção (1-8) ou digite sua pergunta direto: \x1b[0m").strip()
        
        if not escolha:
            continue
            
        pergunta = ""
        
        if escolha == "1":
            pergunta = input("\n\x1b[36m🎤 Fale (Digite sua pergunta para Abraão):\x1b[0m ").strip()
            if not pergunta:
                continue
        elif escolha == "2":
            pergunta = "Olá Abraão, quais as novidades para hoje?"
            print(f"\n\x1b[33mVocê acionou shortcut: '{pergunta}'\x1b[0m")
        elif escolha == "3":
            pergunta = "Fale uma palavra motivadora baseada na Bíblia."
            print(f"\n\x1b[33mVocê acionou shortcut: '{pergunta}'\x1b[0m")
        elif escolha == "4":
            pergunta = "Como está o clima atual na minha rota?"
            print(f"\n\x1b[33mVocê acionou shortcut: '{pergunta}'\x1b[0m")
        elif escolha == "5":
            pergunta = "Como está o fluxo de trânsito à frente?"
            print(f"\n\x1b[33mVocê acionou shortcut: '{pergunta}'\x1b[0m")
        elif escolha == "6":
            simular_nova_notificacao()
            continue
        elif escolha == "7":
            nova_vel = input(f"Velocidade atual é {velocidade:.0f} km/h. Digite nova velocidade: ").strip()
            try:
                velocidade = float(nova_vel)
                print(f"Velocidade atualizada para {velocidade:.0f} km/h!")
            except ValueError:
                print("Velocidade inválida.")
            continue
        elif escolha == "8":
            print("\nDesligando ignição... Central Abraão finalizada. Dirija com segurança!")
            break
        else:
            # Permite digitar a pergunta direto
            pergunta = escolha
            
        # Altera status do painel veicular para Ouvindo
        formatar_painel("Ouvindo cabine...", "Aguardando comando de voz...")
        time.sleep(0.5)
        
        resposta = chamar_abraao(pergunta)
        
        # Altera status do painel veicular para Falando
        formatar_painel("Falando...", resposta)
        
        print(f"\n\x1b[1;32m🎙️  Abraão respondeu:\x1b[0m")
        print(f"\x1b[1m\"{resposta}\"\x1b[0m")
        print("-" * 65)
        input("\nPressione [ENTER] para continuar no painel...")

if __name__ == "__main__":
    main()
