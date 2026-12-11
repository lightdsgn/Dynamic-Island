#!/bin/bash
# Dois cliques (ou botão direito → Abrir) para gerar o Ilha.dmg. Funciona com ou sem o Xcode.
cd "$(dirname "$0")" || exit 1
bash ./build.sh dmg
echo ""
read -n 1 -s -r -p "Aperte qualquer tecla para fechar…"
