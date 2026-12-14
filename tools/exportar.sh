#!/usr/bin/env bash
# Exporta OCTAVA para Windows a build/Octava/Octava.exe (un solo .exe con todo dentro), pone los motores de ajedrez
# al lado con sus licencias (son programas aparte, GPL: nunca van dentro del .exe) y hace una prueba de humo abriendo
# el programa exportado de verdad, con sus datos en logs/humo/appdata (no toca las partidas guardadas de nadie).
# El .exe anterior se guarda en build/anteriores/.
# Uso: bash tools/exportar.sh [--sin-humo|--humo-ensenanza]
set -euo pipefail
cd "$(dirname "$0")/.."

fallar() {
    echo "EXPORTAR FALLA: $*" >&2
    exit 1
}

humo="${1:-ventana}"
case "$humo" in
    ventana|--sin-humo|--humo-ensenanza) ;;
    *) fallar "uso: bash tools/exportar.sh [--sin-humo|--humo-ensenanza]" ;;
esac
godot="${GODOT:-./tools/godot/Godot_v4.7.2-stable_win64_console.exe}"
plantilla="tools/godot/templates/windows_release_x86_64.exe"
carpeta="${OCTAVA_SALIDA:-build/Octava}"
[[ "$carpeta" =~ ^build/[A-Za-z0-9_-]+$ ]] || fallar "OCTAVA_SALIDA debe ser una subcarpeta directa de build/."
salida="$carpeta/Octava.exe"
[[ -x "$godot" && -f "$plantilla" ]] || bash tools/preparar.sh
[[ -f "$plantilla" ]] || fallar "no encuentro la plantilla $plantilla (tools/preparar.sh la enlaza desde vector-zero)."
[[ -f motores/stockfish/bin/stockfish.exe ]] || bash tools/instalar_motores.sh

# Mismo candado que tools/check.sh: importar a la vez que otro proceso estropea .godot/.
mkdir -p logs
touch logs/.gdignore
while ! mkdir logs/.check.lock 2>/dev/null; do
    if [[ -n "$(find logs/.check.lock -maxdepth 0 -mmin +25 2>/dev/null)" ]]; then
        rmdir logs/.check.lock 2>/dev/null || true
    else
        echo "Hay un check o una exportacion en curso; espero..." >&2
        sleep 5
    fi
done
trap 'rmdir logs/.check.lock 2>/dev/null || true' EXIT

# La version del ejecutable sale de project.godot: un solo sitio donde cambiarla.
version="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fallar "version rara en project.godot: '$version'."
sed -i "s/^application\/file_version=.*/application\/file_version=\"$version.0\"/; s/^application\/product_version=.*/application\/product_version=\"$version.0\"/" export_presets.cfg

echo "== Icono =="
if [[ ! -f arte/marca/icono.ico || arte/marca/icono.svg -nt arte/marca/icono.ico ]]; then
    "$godot" --headless --path . -s tools/hacer_marca.gd 2>&1 | grep -E 'Hecho|No se pudo' || true
fi
[[ -s arte/marca/icono.ico ]] || fallar "no hay arte/marca/icono.ico."

echo "== Importacion =="
(
    if command -v cygpath >/dev/null; then
        mkdir -p logs/appdata/Godot
        export APPDATA
        APPDATA="$(cygpath -m "$PWD/logs/appdata")"
        export LOCALAPPDATA="$APPDATA"
    fi
    timeout 300 "$godot" --headless --path . --import > logs/exportar-import.log 2>&1
) || { tail -n 30 logs/exportar-import.log; fallar "la importacion termino con error (logs/exportar-import.log)."; }

echo "== Exportacion (version $version) =="
mkdir -p "$carpeta" build/anteriores
if [[ -f "$salida" ]]; then
    mv "$salida" "build/anteriores/Octava-$(date -r "$salida" +%Y%m%d-%H%M%S).exe"
    # Solo se guardan las cinco ultimas: cada una pesa mas de 100 MB.
    ls -t build/anteriores/Octava-*.exe 2>/dev/null | tail -n +6 | while read -r vieja; do rm -f -- "$vieja"; done
fi
rm -f "$carpeta/Octava.pck"
timeout 600 "$godot" --headless --path . --export-release "Windows Desktop" "$salida" > logs/exportar.log 2>&1 || { tail -n 30 logs/exportar.log; fallar "Godot no pudo exportar (logs/exportar.log)."; }
[[ -f "$salida" ]] || { tail -n 30 logs/exportar.log; fallar "no se creo $salida."; }
if grep -nE 'ERROR|WARNING' logs/exportar.log; then
    fallar "la exportacion dejo errores o avisos (logs/exportar.log)."
fi
[[ -f "$carpeta/Octava.pck" ]] && fallar "salio un .pck aparte: el programa debe ir en un solo .exe."

echo "== Motores junto al programa (programas aparte, con su licencia) =="
mkdir -p "$carpeta/motores/stockfish/bin" "$carpeta/motores/lc0/bin/maia" "$carpeta/licencias"
cp -u motores/stockfish/bin/stockfish.exe motores/stockfish/bin/COPYING.txt "$carpeta/motores/stockfish/bin/"
cp -u motores/stockfish/LICENCIA.md "$carpeta/motores/stockfish/"
cp -u motores/lc0/LICENCIA.md "$carpeta/motores/lc0/"
find motores/lc0/bin -maxdepth 1 -type f -exec cp -u {} "$carpeta/motores/lc0/bin/" \;
cp -u motores/lc0/bin/maia/*.pb.gz "$carpeta/motores/lc0/bin/maia/"
# Las tablas de finales, si el jugador las bajo, tambien se leen desde ahi.
if [[ -d motores/syzygy ]] && ls motores/syzygy/*.rtbw >/dev/null 2>&1; then
    mkdir -p "$carpeta/motores/syzygy"
    cp -u motores/syzygy/* "$carpeta/motores/syzygy/"
fi
cp CREDITS.md "$carpeta/CREDITS.md"
cp arte/piezas/LICENCIAS.md "$carpeta/licencias/piezas.md"
cp datos/LICENCIAS.md "$carpeta/licencias/datos.md"
if [[ -f docs/LEEME-programa.md ]]; then cp docs/LEEME-programa.md "$carpeta/LEEME.md"; fi
if [[ -d docs/licencias ]]; then cp -u docs/licencias/* "$carpeta/licencias/"; fi

bytes="$(stat -c %s "$salida")"
echo "Archivo: $salida ($(( bytes / 1048576 )) MB), version $version"
echo "SHA-256: $(sha256sum "$salida" | cut -d' ' -f1)"
echo "Carpeta: $(du -sh "$carpeta" | cut -f1)"

a_windows() { if command -v cygpath >/dev/null; then cygpath -m "$1"; else printf '%s' "$1"; fi; }
if [[ "$humo" == "--humo-ensenanza" ]]; then
    echo "== Prueba de humo de enseñanza (el .exe exportado, headless) =="
    mkdir -p logs/humo
    registro="$(mktemp -d logs/humo/ensenanza-XXXXXX)"
    datos="$registro/perfil"
    perfil="$datos/Godot/app_userdata/OCTAVA"
    mkdir -p "$perfil"
    echo "perfil sembrado por tools/exportar.sh" > "$perfil/perfil_de_humo.txt"
    cp tests/datos/juan-0.7.2/2026-12-11_164849.pgn "$perfil/humo_revision.pgn"
    cat > "$perfil/ajustes.json" <<'JSON'
{"vista_3d":false,"sabe_mover":true,"hablar":2,"hablar_por_que":2,"revision_automatica":true,"ia_redacta":false,"idioma":"es","sobrio":true}
JSON
    programa_humo="$salida"
    if [[ -n "${OCTAVA_CERTIFICADOS_HUMO:-}" ]]; then
        # Si el proceso de prueba no puede leer el almacén ROOT de Windows, la copia usa un bundle local de CA.
        # El override vive al lado de la copia del humo y queda fuera de la carpeta de entrega.
        [[ -s "$OCTAVA_CERTIFICADOS_HUMO" ]] || fallar "no se puede leer OCTAVA_CERTIFICADOS_HUMO."
        mkdir -p "$registro/motores/stockfish/bin"
        cp "$salida" "$registro/Octava.exe"
        cp "$carpeta/motores/stockfish/bin/stockfish.exe" "$registro/motores/stockfish/bin/stockfish.exe"
        cp "$OCTAVA_CERTIFICADOS_HUMO" "$registro/humo-ca.crt"
        printf '[network]\ntls/certificate_bundle_override="%s"\n' "$(a_windows "$PWD/$registro/humo-ca.crt")" > "$registro/override.cfg"
        programa_humo="$registro/Octava.exe"
    fi
    APPDATA="$(a_windows "$PWD/$datos")" LOCALAPPDATA="$(a_windows "$PWD/$datos")" \
        timeout 75 "$programa_humo" --headless --log-file "$(a_windows "$PWD/$registro/godot.log")" -- --silencio --humo-ensenanza \
        > "$registro/salida.log" 2>&1 || { cat "$registro/salida.log"; fallar "el humo de enseñanza falló ($registro)."; }
    cat "$registro/salida.log"
    if grep -nE 'ERROR|WARNING' "$registro/godot.log" "$registro/salida.log"; then
        fallar "el exportado dejó errores o avisos ($registro)."
    fi
    grep -q '^HUMO ENSEÑANZA OK$' "$registro/godot.log" || fallar "no consta el resultado del humo ($registro)."
elif [[ "$humo" == "ventana" ]]; then
    echo "== Prueba de humo (el .exe exportado, con ventana; sus datos van a logs/humo/appdata) =="
    mkdir -p logs/humo/appdata
    rm -f logs/humo/*.png logs/humo/humo.json logs/humo/godot.log
    find logs/humo/appdata -name 'godot*.log' -type f -delete
    # El humo vive lo que le fallo a Juan en la 0.7.0: un perfil con una partida a medias (tal como la guarda el
    # programa) y la vista 3D elegida, sin guia hecha. Tiene que salir la guia, saltarse, continuar la partida en 3D
    # con el tablero bien encuadrado, mover una pieza con dos clics y recibir la respuesta del rival.
    perfil_humo="logs/humo/appdata/Godot/app_userdata/OCTAVA"
    mkdir -p "$perfil_humo"
    rm -f "$perfil_humo/guia_inicio.json" "$perfil_humo/en_curso_guia.json"
    # La marca que el programa exige para correr el humo: sin ella no toca la carpeta de datos (ver _humo).
    echo "perfil sembrado por tools/exportar.sh para la prueba de humo" > "$perfil_humo/perfil_de_humo.txt"
    cat > "$perfil_humo/ajustes.json" <<'JSON'
{"vista_3d": true, "sabe_mover": true, "hablar": 1, "idioma": "es"}
JSON
    cat > "$perfil_humo/en_curso.json" <<'JSON'
{"comentarios":{"0":"[%clk 0:10:00]","1":"[%clk 0:09:59]"},"config":{"color":0.0,"modo":"bot","nivel":3.0,"ritmo":"10+0"},"fecha":"2026.12.11","oferta_en":-100,"reloj":[561222,594355],"ucis":["e2e4","c7c5","d1h5","g8f6","h5c5","e7e6","d2d4","f8c5","d4c5","b7b6","c5b6","d8b6"],"version":1}
JSON
    codigo=0
    APPDATA="$(a_windows "$PWD/logs/humo/appdata")" LOCALAPPDATA="$(a_windows "$PWD/logs/humo/appdata")" \
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/humo_ventana.ps1 \
        -Exe "$(a_windows "$PWD/$salida")" -Salida "$(a_windows "$PWD/logs/humo")" || codigo=$?
    registro="$(find logs/humo/appdata -name 'godot.log' | head -1)"
    if [[ -n "$registro" ]]; then cp "$registro" logs/humo/godot.log; fi
    (( codigo == 0 )) || fallar "el programa exportado salio con codigo $codigo (logs/humo)."
    [[ -s logs/humo/humo.json ]] || fallar "el programa exportado no escribio logs/humo/humo.json."
    [[ -f logs/humo/godot.log ]] || fallar "no encontre el registro del programa exportado."
    if grep -nE 'ERROR|WARNING' logs/humo/godot.log; then
        fallar "el programa exportado dejo errores o avisos (logs/humo/godot.log)."
    fi
    cat logs/humo/humo.json
    echo
    for dato in '"exportado": true' '"menu": true' '"motor": true' '"maia": true' '"piezas": true' '"vista_3d": true' \
        '"guia": true' '"continuar": true' '"continuar_3d": true' '"continuar_encuadre": true' '"continuar_mover": true' \
        '"continuar_rival": true'; do
        grep -qF "$dato" logs/humo/humo.json || fallar "la prueba de humo no dice $dato."
    done
    grep -qF "$carpeta/motores/stockfish/bin/stockfish.exe" logs/humo/humo.json || fallar "el programa no uso el Stockfish que tiene al lado."
    [[ -s logs/humo/humo_logo.png && -s logs/humo/humo_guia.png && -s logs/humo/humo_menu.png && -s logs/humo/humo_continuar.png && -s logs/humo/humo_mover.png ]] \
        || fallar "faltan las imagenes de la prueba de humo."
    ls logs/humo
fi
echo "EXPORTAR OK"
