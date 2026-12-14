#!/usr/bin/env python3
"""Descarga OPCIONAL de las tablas de finales Syzygy a motores/syzygy/ (fuera del programa: el motor las lee solo).

  python -X utf8 tools/bajar_syzygy.py --tres     -> solo las de 3 piezas (menos de 1 MB; sirve de prueba)
  python -X utf8 tools/bajar_syzygy.py            -> tablas de 3 y 4 piezas (unos 70 MB)
  python -X utf8 tools/bajar_syzygy.py --cinco    -> tambien las de 5 piezas (cerca de 1 GB en total)

Con ellas, el rival de "Finales" juega perfecto. Sin ellas juega el motor a toda su fuerza, que para los finales
que trae OCTAVA es lo mismo en la practica. Las tablas las publico Ronald de Man y las sirve lichess en
https://tablebase.lichess.ovh/tables/standard/ ; no forman parte de OCTAVA ni se reparten con el.
"""
import os
import re
import sys
import urllib.request

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = "https://tablebase.lichess.ovh/tables/standard/"
CARPETAS = ["3-4-5-wdl/", "3-4-5-dtz/"]
AGENTE = {"User-Agent": "octava-datos/0.1"}


def piezas(nombre):
    return len(nombre.split(".")[0].replace("v", ""))


def main():
    tope = 5 if "--cinco" in sys.argv else (3 if "--tres" in sys.argv else 4)
    destino = os.path.join(RAIZ, "motores", "syzygy")
    os.makedirs(destino, exist_ok=True)
    elegidos = []
    for carpeta in CARPETAS:
        with urllib.request.urlopen(urllib.request.Request(BASE + carpeta, headers=AGENTE), timeout=60) as r:
            indice = r.read().decode("utf-8", "replace")
        nombres = sorted(set(re.findall(r'href="([A-Za-z]+v[A-Za-z]+\.rtb[wz])"', indice)))
        elegidos += [carpeta + n for n in nombres if piezas(n) <= tope]
    if not elegidos:
        print("No se encontraron tablas en", BASE)
        return 1
    for i, relativa in enumerate(elegidos, 1):
        nombre = relativa.split("/")[-1]
        ruta = os.path.join(destino, nombre)
        if os.path.exists(ruta) and os.path.getsize(ruta) > 0:
            continue
        with urllib.request.urlopen(urllib.request.Request(BASE + relativa, headers=AGENTE), timeout=300) as r:
            datos = r.read()
        with open(ruta + ".tmp", "wb") as f:
            f.write(datos)
        os.replace(ruta + ".tmp", ruta)
        print(f"{i}/{len(elegidos)} {nombre} ({len(datos) // 1024} KiB)")
    print("Listo:", len(elegidos), "tablas en", destino)
    return 0


if __name__ == "__main__":
    sys.exit(main())
