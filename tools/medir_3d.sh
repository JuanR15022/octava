#!/usr/bin/env bash
# Vista 3D con ventana (la GPU de verdad): mide los fotogramas de cada calidad con la exhibicion del menu, guarda
# capturas (menu, partida, captura rompiendose, destinos, tableros, mate, revision) y el informe medida_3d.json.
# Con --video graba ademas un recorrido corto con el Movie Maker de Godot y lo pasa a MP4 (ffmpeg).
# Uso: bash tools/medir_3d.sh [--video] [carpeta] [estudio|sala|2d]  (sin ambiente: recorrido habitual)
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-./tools/godot/Godot_v4.7.2-stable_win64_console.exe}"
video=0
if [[ "${1:-}" == "--video" ]]; then
    video=1
    shift
fi
salida="${1:-logs/vista3d}"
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
if (( video )); then
    escena=()
    argumentos=("--vista3d=$salida/video" --solo-video)
    if [[ -n "${2:-}" ]]; then
        case "$2" in estudio|sala|2d) ;; *) echo "Ambiente no valido" >&2; exit 2 ;; esac
        escena=(-s tools/vitrina.gd)
        argumentos=("--salida=$salida/video" "--que=video" "--ambiente=$2")
    fi
    timeout 1200 "$godot" --path . --resolution 1600x900 --write-movie "$salida/octava3d.avi" --fixed-fps 30 \
        "${escena[@]}" -- "${argumentos[@]}" 2>&1 | tee logs/medir_3d.log
    if (( ${#escena[@]} )); then grep -q '^VITRINA OK' logs/medir_3d.log; fi
else
    timeout 600 "$godot" --path . --resolution 1600x900 -- "--vista3d=$salida" --silencio 2>&1 | tee logs/medir_3d.log
fi
if grep -nE 'ERROR|WARNING|ABORTADA' logs/medir_3d.log; then
    echo "MEDIR3D: hay ERROR o WARNING en logs/medir_3d.log" >&2
    exit 1
fi
if (( video )); then
    command -v ffmpeg >/dev/null || { echo "MEDIR3D OK (sin ffmpeg: queda el AVI en $salida/octava3d.avi)"; exit 0; }
    ffmpeg -y -loglevel error -i "$salida/octava3d.avi" -vf "scale=1280:-2" -c:v libx264 -preset slow -crf 27 \
        -pix_fmt yuv420p -map 0:v:0 -map 0:a:0 -c:a aac -b:a 192k -movflags +faststart "$salida/octava3d.mp4"
    ls -la "$salida/octava3d.mp4"
fi
echo "MEDIR3D OK"
