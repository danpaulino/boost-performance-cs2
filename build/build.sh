#!/usr/bin/env bash
# Gera o .exe no Linux/macOS com o Mono (pacote mono-mcs). No Windows, use build/build.ps1.
#   bash build/build.sh
set -euo pipefail
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$RAIZ/src"
N=$(grep -oP "\\\$AppVersaoTxt\s*=\s*'v\.\K\d+" "$SRC/Boost Performance CS2.ps1")
VERSAO=$(printf 'v.%02d' "$N"); VERSAONUM="0.$N.0.0"
NOME="Boost Performance CS2_$VERSAO"
DIST="$RAIZ/dist"; PASTA="$DIST/$NOME"; TMP="$DIST/tmp"
mkdir -p "$PASTA" "$TMP"
cp "$SRC/Boost Performance CS2.ps1" "$SRC/Abrir Boost Performance CS2.cmd" "$PASTA/"
sed "s/__VERSAO__/$VERSAO/g" "$SRC/LEIA-ME.txt" > "$PASTA/LEIA-ME.txt"
sed -e "s/__VERSAONUM__/$VERSAONUM/g" -e "s/__VERSAO__/$VERSAO/g" "$RAIZ/launcher/Launcher.cs" > "$TMP/Launcher.cs"
mcs -target:winexe -platform:anycpu -optimize+ -win32icon:"$RAIZ/launcher/icone.ico" \
  "-resource:$PASTA/Boost Performance CS2.ps1,Boost Performance CS2.ps1" \
  "-resource:$PASTA/LEIA-ME.txt,LEIA-ME.txt" \
  "-out:$DIST/$NOME.exe" "$TMP/Launcher.cs"
rm -rf "$TMP"
echo "Pronto: $DIST/$NOME.exe"
