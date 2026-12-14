#!/usr/bin/env bash
# Descarga los motores (todos GPLv3, todos programas aparte) a motores/<motor>/bin. No van en git: se bajan con este script.
#   - Stockfish 19: analisis y niveles.
#   - Lc0 0.32.1 (version para procesador) + las 9 redes de Maia-1 (1100 a 1900): rivales que juegan como personas.
# La licencia y el enlace al codigo fuente de cada uno quedan en motores/<motor>/LICENCIA.md.
set -euo pipefail
cd "$(dirname "$0")/.."
version="sf_19"
zip="stockfish-windows-x86-64-universal.zip"
url="https://github.com/official-stockfish/Stockfish/releases/download/$version/$zip"
destino="motores/stockfish"
mkdir -p "$destino/descarga" "$destino/bin"
if [[ ! -f "$destino/bin/stockfish.exe" ]]; then
    curl -L --fail -o "$destino/descarga/$zip" "$url"
    rm -rf "$destino/descarga/extraido"
    mkdir -p "$destino/descarga/extraido"
    unzip -q -o "$destino/descarga/$zip" -d "$destino/descarga/extraido"
    exe="$(find "$destino/descarga/extraido" -name '*.exe' | head -1)"
    [[ -n "$exe" ]] || { echo "No hay .exe en el zip" >&2; exit 1; }
    cp "$exe" "$destino/bin/stockfish.exe"
    find "$destino/descarga/extraido" -iname 'Copying*' -exec cp {} "$destino/bin/COPYING.txt" \; || true
fi
sha256sum "$destino/bin/stockfish.exe"
echo "uci" | "$destino/bin/stockfish.exe" | head -1

# --- Lc0 + Maia-1 ---------------------------------------------------------------------------------------------------
lc0_version="v0.32.1"
lc0_zip="lc0-$lc0_version-windows-cpu-dnnl.zip"
mkdir -p motores/lc0/descarga/extraido motores/lc0/bin/maia
if [[ ! -f motores/lc0/bin/lc0.exe ]]; then
    curl -L --fail -o "motores/lc0/descarga/$lc0_zip" "https://github.com/LeelaChessZero/lc0/releases/download/$lc0_version/$lc0_zip"
    unzip -q -o "motores/lc0/descarga/$lc0_zip" -d motores/lc0/descarga/extraido
    exe="$(find motores/lc0/descarga/extraido -name 'lc0.exe' | head -1)"
    [[ -n "$exe" ]] || { echo "No hay lc0.exe en el zip" >&2; exit 1; }
    # El programa, sus bibliotecas y sus textos de licencia; la red que trae de muestra no hace falta.
    find "$(dirname "$exe")" -maxdepth 1 -type f \( -name '*.exe' -o -name '*.dll' -o -iname 'COPYING*' -o -iname '*LICENSE*' -o -iname 'README*' \) -exec cp {} motores/lc0/bin/ \;
fi
for nivel in 1100 1200 1300 1400 1500 1600 1700 1800 1900; do
    red="motores/lc0/bin/maia/maia-$nivel.pb.gz"
    [[ -s "$red" ]] || curl -L --fail -o "$red" "https://github.com/CSSLab/maia-chess/releases/download/v1.0/maia-$nivel.pb.gz"
done
sha256sum motores/lc0/bin/lc0.exe
ls motores/lc0/bin/maia | wc -l
printf 'uci\nquit\n' | motores/lc0/bin/lc0.exe --weights=motores/lc0/bin/maia/maia-1100.pb.gz 2>/dev/null | head -1
