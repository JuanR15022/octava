#!/usr/bin/env bash
# Vitrina de la auditoria visual: piezas 3D de cerca y tiras de fotogramas de cada evento (2D y 3D), con ventana.
# Uso: bash tools/vitrina.sh [carpeta] [todo|piezas|eventos]   (por defecto logs/vitrina todo)
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-./tools/godot/Godot_v4.7.2-stable_win64_console.exe}"
salida="${1:-logs/vitrina}"
que="${2:-todo}"
mkdir -p "$salida" logs/appdata/Godot
touch logs/.gdignore
if command -v cygpath >/dev/null; then
    export APPDATA
    APPDATA="$(cygpath -m "$PWD/logs/appdata")"
    export LOCALAPPDATA="$APPDATA"
    if [[ "$salida" = /* || "$salida" =~ ^[A-Za-z]: ]]; then
        salida="$(cygpath -m "$salida")"
    else
        salida="$(cygpath -m "$PWD/$salida")"
    fi
fi
timeout 600 "$godot" --path . --resolution 1280x720 --audio-driver Dummy -s tools/vitrina.gd -- "--salida=$salida" "--que=$que" 2>&1 | tee logs/vitrina.log
if grep -nE 'SCRIPT ERROR|ERROR:|WARNING' logs/vitrina.log; then
    echo "VITRINA: hay ERROR o WARNING" >&2
    exit 1
fi
grep -q "VITRINA OK" logs/vitrina.log
