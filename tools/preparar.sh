#!/usr/bin/env bash
# Enlaza el Godot 4.7.2 de vector-zero (mismo disco: enlace duro, no ocupa espacio dos veces).
set -euo pipefail
cd "$(dirname "$0")/.."
origen="${GODOT_ORIGEN:-../vector-zero/tools/godot}"
mkdir -p tools/godot
for binario in Godot_v4.7.2-stable_win64.exe Godot_v4.7.2-stable_win64_console.exe; do
    [[ -f "$origen/$binario" ]] || { echo "Falta $origen/$binario" >&2; exit 1; }
    ln -f "$origen/$binario" "tools/godot/$binario"
done
# Las plantillas de exportacion (para tools/exportar.sh) viven junto al Godot de vector-zero.
mkdir -p tools/godot/templates
for plantilla in windows_release_x86_64.exe windows_debug_x86_64.exe version.txt; do
    [[ -f "$origen/templates/$plantilla" ]] && ln -f "$origen/templates/$plantilla" "tools/godot/templates/$plantilla"
done
: > tools/godot/._sc_
echo "Godot listo en tools/godot"
