#!/usr/bin/env bash
# Hace el ZIP portable de OCTAVA a partir de build/Octava (lo deja tools/exportar.sh): el .exe, los motores con sus
# licencias, CREDITS, LEEME y la carpeta de licencias. No publica nada: el ZIP queda en build/.
# Fuera del ZIP: las tablas Syzygy (descarga opcional de cada jugador; no se reparten con el programa).
# Uso: bash tools/empaquetar.sh
set -euo pipefail
cd "$(dirname "$0")/.."

fallar() {
    echo "EMPAQUETAR FALLA: $*" >&2
    exit 1
}

carpeta="build/Octava"
version="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fallar "version rara en project.godot: '$version'."
[[ -f "$carpeta/Octava.exe" ]] || fallar "no hay $carpeta/Octava.exe: corre antes bash tools/exportar.sh."
for pieza in CREDITS.md LEEME.md licencias/GPL-3.0.txt licencias/Apache-2.0.txt licencias/Godot-MIT.txt licencias/FUENTES-GPL.md \
    licencias/piezas.md licencias/datos.md motores/stockfish/bin/stockfish.exe motores/stockfish/bin/COPYING.txt \
    motores/stockfish/LICENCIA.md motores/lc0/bin/lc0.exe motores/lc0/bin/COPYING motores/lc0/LICENCIA.md; do
    [[ -s "$carpeta/$pieza" ]] || fallar "falta $carpeta/$pieza (corre bash tools/exportar.sh)."
done
ls "$carpeta"/motores/lc0/bin/maia/*.pb.gz >/dev/null 2>&1 || fallar "faltan las redes de Maia."
# El .exe que se empaqueta tiene que ser el de esta version del codigo.
if [[ -n "$(find src i18n datos project.godot -newer "$carpeta/Octava.exe" -type f 2>/dev/null | head -1)" ]]; then
    fallar "hay cambios mas nuevos que $carpeta/Octava.exe: corre antes bash tools/exportar.sh."
fi

salida="build/Octava-$version-portable.zip"
rm -f "$salida"
python -X utf8 - "$carpeta" "$salida" <<'PY'
import os, sys, zipfile
carpeta, salida = sys.argv[1], sys.argv[2]
fuera = ("motores/syzygy/",)
cuantos = 0
with zipfile.ZipFile(salida, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as paquete:
    for raiz, _, archivos in os.walk(carpeta):
        for nombre in sorted(archivos):
            ruta = os.path.join(raiz, nombre)
            relativa = os.path.relpath(ruta, carpeta).replace(os.sep, "/")
            if relativa.startswith(fuera) or relativa.endswith((".tmp", ".log")):
                continue
            paquete.write(ruta, "Octava/" + relativa)
            cuantos += 1
with zipfile.ZipFile(salida) as paquete:
    malo = paquete.testzip()
    if malo:
        sys.exit("archivo danado dentro del ZIP: " + malo)
    nombres = set(paquete.namelist())
for hace_falta in ("Octava/Octava.exe", "Octava/CREDITS.md", "Octava/LEEME.md", "Octava/licencias/GPL-3.0.txt",
                   "Octava/motores/stockfish/bin/stockfish.exe", "Octava/motores/lc0/bin/lc0.exe"):
    if hace_falta not in nombres:
        sys.exit("falta en el ZIP: " + hace_falta)
if any(n.startswith("Octava/motores/syzygy/") for n in nombres):
    sys.exit("las tablas Syzygy no van en el ZIP")
print("Archivos en el ZIP: %d" % cuantos)
PY
bytes="$(stat -c %s "$salida")"
echo "ZIP: $salida ($(( bytes / 1048576 )) MB)"
echo "SHA-256: $(sha256sum "$salida" | cut -d' ' -f1)"
echo "EMPAQUETAR OK"
