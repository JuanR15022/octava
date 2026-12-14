#!/usr/bin/env bash
# Abre el juego con ventana, recorre las pantallas, guarda una imagen de cada una y se cierra solo.
# Uso: bash tools/capturas.sh [carpeta]   (por defecto logs/capturas)
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-./tools/godot/Godot_v4.7.2-stable_win64_console.exe}"
salida="${1:-logs/capturas}"
mkdir -p "$salida" logs/appdata/Godot
touch logs/.gdignore
if command -v cygpath >/dev/null; then
    export APPDATA
    APPDATA="$(cygpath -m "$PWD/logs/appdata")"
    export LOCALAPPDATA="$APPDATA"
    salida="$(cygpath -m "$PWD/$salida")"
fi
# Sin sonido: las capturas se hacen con la maquina en uso. OCTAVA_CAPTURAS_CON_SONIDO=1 para oirlas.
# (Callado con -- --silencio y no con --audio-driver Dummy: con ese controlador la musica quedaba sin soltar al cerrar.)
audio=(--silencio)
[[ -n "${OCTAVA_CAPTURAS_CON_SONIDO:-}" ]] && audio=()
timeout 300 "$godot" --path . --resolution "${OCTAVA_RESOLUCION:-1600x900}" -- "--captura=$salida" "${audio[@]}" 2>&1 | tee logs/capturas.log
if grep -nE 'ERROR|WARNING' logs/capturas.log; then
    echo "CAPTURAS: hay ERROR o WARNING" >&2
    exit 1
fi
ls "$salida"
