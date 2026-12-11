# Ilha: a sua Dynamic Island para o Mac

App nativo em Swift/SwiftUI que transforma o notch do MacBook numa ilha interativa.
Requer **macOS 14 (Sonoma) ou mais novo** e **Xcode 15 ou mais novo**.

## Atualizações automáticas

Toda vez que o código muda no GitHub, o próprio GitHub compila a Ilha e publica uma versão nova em **Releases**.
A Ilha confere isso sozinha a cada 2 horas: quando houver novidade, aparece um aviso no notch e o item
**"⬇︎ Atualizar para a versão…"** no menu ✨. Um clique baixa, troca o app e reabre.

> Depois de uma atualização, o macOS pode pedir as permissões (Spotify, calendário…) de novo. É normal para apps fora da App Store.

## Instalar ou atualizar (o jeito fácil)

1. Na primeira vez, abra o Terminal e rode `xcode-select --install` (se disser "already installed", tudo certo).
2. Clique com o **botão direito** em **`Instalar Ilha.command`** → **Abrir** → **Abrir**. Nas próximas vezes, dois cliques bastam.
3. Pronto: a Ilha é instalada em Aplicativos e já abre. Para atualizar no futuro, é só repetir com a pasta nova.

## Gerar o instalador (.dmg), sem precisar do Xcode

1. Abra o **Terminal** e rode `xcode-select --install`. Isso instala as Command Line Tools da Apple (~1 GB, uma vez só).
2. Nesta pasta, clique com o **botão direito** em **`Criar DMG.command`** → **Abrir** → **Abrir**.
3. Em 1 a 2 minutos o **`Ilha.dmg`** aparece aqui. Abra e arraste a **Ilha** para **Aplicativos**.

## Usando o VS Code

1. Instale as Command Line Tools (passo 1 acima).
2. No VS Code: **File → Open Folder…** e escolha esta pasta `Ilha`. Aceite instalar a extensão **Swift** recomendada (autocompletar e erros).
3. **⌘⇧B** compila e abre o app.
4. Para o instalador: **⌘⇧P → Tasks: Run Task → Ilha: criar DMG**.

Pelo Terminal também funciona: `./build.sh` (compila e abre) ou `./build.sh dmg`.

## Como rodar pelo Xcode (opcional)

1. Instale o **Xcode** pela App Store (é grátis) e abra uma vez para ele terminar de instalar os componentes.
2. Descompacte esta pasta e dê dois cliques em **`Ilha.xcodeproj`**.
3. No topo do Xcode, confira se o destino é **"My Mac"**.
4. Aperte **⌘R** (ou o botão ▶︎). O app compila e aparece no notch. Um ícone ✨ aparece na barra de menus.
5. Na primeira vez, o macOS vai pedir algumas permissões (veja abaixo). É só aceitar.

> **Assinatura:** o projeto já vem com *Sign to Run Locally*, então não precisa de conta de desenvolvedor.
> Se o Xcode reclamar de assinatura, vá em *Ilha (target) → Signing & Capabilities* e escolha seu Apple ID em **Team**.

### Para usar sem o Xcode aberto
No Xcode: **Product → Archive → Distribute App → Copy App**, e arraste o `Ilha.app` para a pasta Aplicativos.
Depois ative **Ajustes → Abrir ao iniciar o Mac**.

## O que ele faz

| Recurso | Como usar |
|---|---|
| **Abrir a ilha** | Passe o mouse no notch (ou clique). Sai com o mouse para fechar. 📌 fixa aberta. |
| **Música** | Mostra capa, faixa, progresso e controles do **Spotify** e do **Música**. Com a ilha fechada, a capa e as barrinhas aparecem nas laterais do notch. Clique/arraste na barra para avançar. |
| **HUDs** | Volume, brilho, carregador ligado/desligado, bateria baixa (20/10/5%) e AirPods/fones conectados aparecem nas "asas" do notch. |
| **Shelf** | Arraste qualquer arquivo até o notch: ele abre na Shelf e guarda o arquivo. Arraste de volta para onde quiser. Clique para selecionar, duplo clique para abrir, botão direito para mais opções (AirDrop, Finder, converter…). |
| **Conversor de imagens** | Na Shelf, solte imagens na área rosa **"Solte imagens aqui para converter"** → vira PNG (ou o formato escolhido). Lê **WebP, AVIF, HEIC, PNG, JPG, TIFF, GIF, BMP, SVG, PDF**; grava **PNG, JPG, HEIC, TIFF** (e WebP se o seu macOS suportar). O arquivo novo fica ao lado do original e também aparece na Shelf. Também dá para arrastar imagens direto do navegador. |
| **Calendário** | Próximos eventos de hoje e amanhã (usa os calendários do app Calendário: iCloud, Google etc.). |
| **Timer / Pomodoro** | Foco (25 min), pausa (5 min) ou personalizado. A contagem fica visível ao lado do notch mesmo com a ilha fechada, e toca um som no fim. |
| **Área de transferência** | Guarda os últimos 40 itens copiados (texto, imagens, arquivos). Clique para copiar de novo. Senhas de gerenciadores são ignoradas. |
| **Clima e hora** | Open-Meteo (grátis, sem chave). Usa sua localização ou a cidade digitada nos Ajustes. |
| **Pingo, o mascote** | Segue o mouse com os olhos, dança quando tem música, foca no timer, se assusta quando chega arquivo, comemora quando termina um foco ou uma conversão, dorme quando você some e fica alerta com bateria baixa. |

## Permissões que o macOS vai pedir

- **Automação (Spotify / Música):** para ler o que está tocando e pausar/pular.
- **Calendários:** para mostrar seus eventos.
- **Localização:** para o clima (ou digite a cidade nos Ajustes e negue).

Se negar algo sem querer: *Ajustes do Sistema → Privacidade e Segurança* → item correspondente → ative a **Ilha**.

> Dica: como o app é assinado localmente, o macOS às vezes pede as permissões de novo depois de recompilar. É normal.

## Estrutura do código

```
Ilha/
├── App/          IlhaApp, AppDelegate (menu bar, ajustes), AppEnvironment (liga tudo), Prefs
├── Notch/        Janela no notch, detecção de mouse/arrastar, formato, estado
├── Views/        Telas: fechada, HUD, aberta, Início, Shelf, Clipboard, Timer, Mascote, Ajustes
└── Services/     Música, HUDs do sistema, Calendário, Timer, Clima, Clipboard, Shelf, Conversor, Mascote
```

Tamanhos da ilha aberta: `NotchViewModel.openSize`. Cores e humor do Pingo: `MascotView.swift` e `MascotBrain.swift`.

## Limitações conhecidas

- O HUD do volume/brilho do próprio macOS continua aparecendo junto (esconder o HUD do sistema exige truques que quebram a cada versão do macOS).
- "Tocando agora" funciona com Spotify e Música. Players no navegador (YouTube etc.) não aparecem, porque a Apple bloqueou a API que permitia isso para apps de terceiros no macOS 15.4.
- O brilho usa uma API privada do macOS; se uma atualização quebrar, só esse HUD para de funcionar.
