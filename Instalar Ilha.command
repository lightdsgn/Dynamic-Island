#!/bin/bash
# Dois cliques: fecha a Ilha antiga, compila a nova, instala em Aplicativos e abre.
cd "$(dirname "$0")" || exit 1
clear
echo ""
echo "🏝  Instalando a Ilha… (leva 1 a 2 minutos)"
echo ""

# Fecha qualquer Ilha aberta e espera ela sair de verdade.
pkill -x Ilha 2>/dev/null
for _ in $(seq 1 50); do pgrep -x Ilha >/dev/null || break; sleep 0.2; done
pkill -9 -x Ilha 2>/dev/null

if ! bash ./build.sh app; then
    echo ""
    echo "❌ Deu erro. Copie o texto acima e mande para o Claude."
    read -n 1 -s -r -p "Aperte qualquer tecla para fechar…"
    exit 1
fi

DEST="/Applications"
if ! { rm -rf "$DEST/Ilha.app" && cp -R build/Ilha.app "$DEST/"; } 2>/dev/null; then
    DEST="$HOME/Applications"
    mkdir -p "$DEST"
    rm -rf "$DEST/Ilha.app"
    cp -R build/Ilha.app "$DEST/"
fi

open "$DEST/Ilha.app"
echo ""
echo "✅ Pronto! A Ilha foi instalada em $DEST e já está aberta."
echo "   Confira a versão clicando no ✨ da barra de menus."
echo ""
sleep 3
osascript -e 'tell application "Terminal" to close front window' >/dev/null 2>&1 &
