#!/usr/bin/env python3
"""Baja los datos libres que usa «Aprender» y deja solo lo necesario dentro del proyecto.

  python -X utf8 tools/bajar_datos.py aperturas   -> logs/datos/aperturas/{a..e}.tsv (luego tools/hacer_aperturas.gd)
  python -X utf8 tools/bajar_datos.py puzzles     -> datos/puzzles/<rating>.tsv

Fuentes (las dos con licencia CC0, dominio publico):
  - Aperturas: https://github.com/lichess-org/chess-openings
  - Puzzles:   https://database.lichess.org/#puzzles  (lichess_db_puzzle.csv.zst)
De los puzzles se guarda un subconjunto repartido por nivel: bien valorados, muy jugados y con nivel estable.
No hace falta bajar el archivo entero: se lee en flujo y se corta al tener suficientes.
"""
import os
import sys
import urllib.request

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AGENTE = {"User-Agent": "octava-datos/0.1"}
POR_TRAMO = 1000
TRAMOS = list(range(400, 2800, 100))
TOPE_BYTES = 170 * 1024 * 1024


def aperturas():
    destino = os.path.join(RAIZ, "logs", "datos", "aperturas")
    os.makedirs(destino, exist_ok=True)
    for letra in "abcde":
        url = f"https://raw.githubusercontent.com/lichess-org/chess-openings/master/{letra}.tsv"
        with urllib.request.urlopen(urllib.request.Request(url, headers=AGENTE), timeout=60) as r:
            datos = r.read()
        with open(os.path.join(destino, letra + ".tsv"), "wb") as f:
            f.write(datos)
        print(letra, len(datos), "bytes,", datos.count(b"\n"), "lineas")


def puzzles():
    import compression.zstd as zstd
    url = "https://database.lichess.org/lichess_db_puzzle.csv.zst"
    tramos = {t: [] for t in TRAMOS}
    leidos = 0
    vistos = 0
    resto = b""
    descompresor = zstd.ZstdDecompressor()

    def descomprimir(datos):
        # El archivo viene en varios tramos zstd seguidos: al acabar uno se abre otro con lo que sobro.
        nonlocal descompresor
        salida = b""
        while datos:
            if descompresor.eof:
                descompresor = zstd.ZstdDecompressor()
            salida += descompresor.decompress(datos)
            datos = descompresor.unused_data if descompresor.eof else b""
        return salida

    with urllib.request.urlopen(urllib.request.Request(url, headers=AGENTE), timeout=120) as r:
        while leidos < TOPE_BYTES:
            trozo = r.read(1 << 20)
            if not trozo:
                break
            leidos += len(trozo)
            texto = resto + descomprimir(trozo)
            lineas = texto.split(b"\n")
            resto = lineas.pop()
            for cruda in lineas:
                # PuzzleId,FEN,Moves,Rating,RatingDeviation,Popularity,NbPlays,Themes,GameUrl,OpeningTags
                campos = cruda.decode("utf-8", "replace").split(",")
                if len(campos) < 8 or campos[0] == "PuzzleId":
                    continue
                vistos += 1
                try:
                    nivel, desviacion, gusto, veces = int(campos[3]), int(campos[4]), int(campos[5]), int(campos[6])
                except ValueError:
                    continue
                if desviacion > 90 or gusto < 85 or veces < 400:
                    continue
                tramo = nivel // 100 * 100
                if tramo not in tramos or len(tramos[tramo]) >= POR_TRAMO:
                    continue
                jugadas = campos[2].split(" ")
                if len(jugadas) < 2 or len(jugadas) % 2 != 0:
                    continue
                tramos[tramo].append("\t".join((campos[0], campos[1], campos[2], campos[3], campos[7])))
            if all(len(v) >= POR_TRAMO for v in tramos.values()):
                break
    destino = os.path.join(RAIZ, "datos", "puzzles")
    os.makedirs(destino, exist_ok=True)
    total = 0
    for tramo, filas in tramos.items():
        with open(os.path.join(destino, f"{tramo:04d}.tsv"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(filas) + ("\n" if filas else ""))
        total += len(filas)
    print(f"leidos {leidos // (1024 * 1024)} MiB comprimidos, {vistos} puzzles vistos, guardados {total}")
    print(" ".join(f"{t}:{len(v)}" for t, v in tramos.items()))


if __name__ == "__main__":
    cual = sys.argv[1] if len(sys.argv) > 1 else ""
    if cual == "aperturas":
        aperturas()
    elif cual == "puzzles":
        puzzles()
    else:
        print(__doc__)
        sys.exit(2)
