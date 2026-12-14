#!/usr/bin/env bash
# Comprobacion completa en headless: importacion + pruebas. Sale 0 solo si todo pasa y el log no tiene ERROR ni WARNING.
# Uso: bash tools/check.sh [--largo] [--solo=test_a,test_b]
set -euo pipefail
cd "$(dirname "$0")/.."

extra=()
for argumento in "$@"; do
    case "$argumento" in
        --largo) export OCTAVA_LARGO=1 ;;
        --solo=*) extra+=("$argumento") ;;
        *) echo "Uso: bash tools/check.sh [--largo] [--solo=test_a,test_b]" >&2; exit 2 ;;
    esac
done

godot="${GODOT:-./tools/godot/Godot_v4.7.2-stable_win64_console.exe}"
[[ -x "$godot" ]] || bash tools/preparar.sh
mkdir -p logs
touch logs/.gdignore
while ! mkdir logs/.check.lock 2>/dev/null; do
    if [[ -n "$(find logs/.check.lock -maxdepth 0 -mmin +25 2>/dev/null)" ]]; then
        rmdir logs/.check.lock 2>/dev/null || true
    else
        echo "Otro check en curso; espero..." >&2
        sleep 5
    fi
done
trap 'rmdir logs/.check.lock 2>/dev/null' EXIT
if command -v cygpath >/dev/null; then
    mkdir -p logs/appdata/Godot
    export APPDATA
    APPDATA="$(cygpath -m "$PWD/logs/appdata")"
    export LOCALAPPDATA="$APPDATA"
fi
# El perfil de pruebas (logs/appdata) junta las partidas que dejan las pruebas y las capturas. Pasadas de 150 se
# apartan (no se borran): si no, "Mis partidas" llega a su tope de 300 y las pruebas de importar dejan de ver la nueva.
pruebas_partidas="logs/appdata/Godot/app_userdata/OCTAVA/partidas"
if [[ -d "$pruebas_partidas" ]] && (( $(ls "$pruebas_partidas" | wc -l) > 150 )); then
    mkdir -p logs/anteriores
    mv "$pruebas_partidas" "logs/anteriores/partidas-$(date +%Y%m%d-%H%M%S)"
fi

limite=900
[[ -n "${OCTAVA_LARGO:-}" ]] && limite=3600
# En una copia nueva las traducciones aun no existen y la primera importacion se queja: se generan antes, aparte.
if ! ls i18n/*.translation >/dev/null 2>&1; then
    timeout 300 "$godot" --headless --path . --import >/dev/null 2>&1 || true
fi
{
    echo "== Importacion =="
    timeout 300 "$godot" --headless --path . --import || exit 1
    echo "== Pruebas =="
    timeout "$limite" "$godot" --headless --path . -s tests/run_tests.gd -- "${extra[@]}" || exit 1
} 2>&1 | tee logs/check.log

if grep -nE 'ERROR|WARNING' logs/check.log; then
    echo "CHECK FALLA: hay ERROR o WARNING en logs/check.log" | tee -a logs/check.log
    exit 1
fi
grep -q "^Pruebas: .* | fallos: 0" logs/check.log || { echo "CHECK FALLA: pruebas" | tee -a logs/check.log; exit 1; }
echo "CHECK OK" | tee -a logs/check.log
