#!/usr/bin/env python3
"""Fabrica la musica de OCTAVA desde cero: sintesis aditiva pura, sin muestras ni grabaciones de terceros.

Uso: python -X utf8 tools/musica.py [menu|sala|todas]
Deja sonido/musica/<pista>.ogg (necesita ffmpeg en el PATH solo para pasar de WAV a OGG).
Todo sale de este archivo y de una semilla fija, asi que el resultado es repetible y la obra es propia
(ver CREDITS.md). Cada pista es un bucle sin costura: la cola de la reverberacion se dobla sobre el principio.
"""
import math
import os
import random
import subprocess
import sys
import tempfile
import wave
from array import array

SR = 32000
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


class Pista:
    def __init__(self, segundos, cola=7.0):
        self.n = int(segundos * SR)
        self.total = self.n + int(cola * SR)
        self.izq = array("d", bytes(8 * self.total))
        self.der = array("d", bytes(8 * self.total))
        self.envio = array("d", bytes(8 * self.total))

    def tono(self, inicio, f, amp, ataque, tau, dur, suelta, pan=0.0, envio=0.3):
        """Un seno: sube 'ataque' s, decae con constante 'tau' s mientras dura, y al soltar se apaga con 'suelta' s."""
        i0 = int(inicio * SR)
        if i0 >= self.total or amp <= 0.0:
            return
        w = 2.0 * math.pi * f / SR
        k = 2.0 * math.cos(w)
        s1 = 0.0
        s2 = -math.sin(w)
        gl = amp * math.cos((pan + 1.0) * math.pi / 4.0)
        gr = amp * math.sin((pan + 1.0) * math.pi / 4.0)
        ge = amp * envio
        L, R, E = self.izq, self.der, self.envio
        na = max(1, int(ataque * SR))
        nd = max(na, int(dur * SR))
        d1 = math.exp(-1.0 / (tau * SR)) if tau > 0 else 1.0
        d2 = math.exp(-1.0 / (suelta * SR))
        fin = self.total
        # Ataque en coseno alzado: sin chasquido.
        i1 = min(fin, i0 + na)
        paso = math.pi / na
        j = 0
        for i in range(i0, i1):
            s = k * s1 - s2
            s2 = s1
            s1 = s
            v = s * (0.5 - 0.5 * math.cos(paso * j))
            j += 1
            L[i] += v * gl
            R[i] += v * gr
            E[i] += v * ge
        env = 1.0
        i2 = min(fin, i0 + nd)
        for i in range(i1, i2):
            s = k * s1 - s2
            s2 = s1
            s1 = s
            v = s * env
            env *= d1
            L[i] += v * gl
            R[i] += v * gr
            E[i] += v * ge
        i = i2
        while i < fin and env > 0.0002:
            s = k * s1 - s2
            s2 = s1
            s1 = s
            v = s * env
            env *= d2
            L[i] += v * gl
            R[i] += v * gr
            E[i] += v * ge
            i += 1

    def piano(self, t, midi, fuerza=0.5, pan=0.0, dur=2.6):
        """Piano de fieltro: pocos armonicos, los agudos se apagan antes, ataque blando."""
        f = hz(midi)
        largo = 2.4 * (0.55 + 0.45 * (72 - min(72, midi)) / 36.0) + 0.9
        for n, a in enumerate((1.0, 0.42, 0.16, 0.07, 0.025), start=1):
            fn = f * n * (1.0 + 0.00035 * n * n)
            if fn > 7000:
                break
            self.tono(t, fn, fuerza * a * 0.16, 0.007 + 0.004 / n, largo / (1.0 + 0.75 * (n - 1)), dur, 0.35, pan, 0.42)

    def colchon(self, t, midi, dur, amp=0.05, pan=0.0, ataque=1.6, suelta=1.3):
        """Colchon de cuerdas suaves: dos voces apenas desafinadas y un poco de octava."""
        f = hz(midi)
        for desafino, lado in ((-0.0018, -0.5), (0.0018, 0.5)):
            self.tono(t, f * (1.0 + desafino), amp, ataque, 0, dur, suelta, max(-1.0, min(1.0, pan + lado)), 0.5)
        self.tono(t, f * 2.0, amp * 0.22, ataque * 1.2, 0, dur, suelta, pan, 0.5)
        self.tono(t, f * 3.0, amp * 0.06, ataque * 1.4, 0, dur, suelta, -pan, 0.5)

    def bajo(self, t, midi, dur, amp=0.11):
        f = hz(midi)
        self.tono(t, f, amp, 0.25, 0, dur, 0.9, 0.0, 0.12)
        self.tono(t, f * 2.0, amp * 0.3, 0.3, 0, dur, 0.9, 0.0, 0.12)

    def campana(self, t, midi, fuerza=0.3, pan=0.0):
        f = hz(midi)
        for razon, a, tau in ((1.0, 1.0, 2.2), (2.0, 0.3, 1.3), (3.01, 0.1, 0.7), (4.2, 0.04, 0.4)):
            self.tono(t, f * razon, fuerza * a * 0.12, 0.012, tau, 4.0, 0.5, pan, 0.7)

    def mezclar(self, humedad=0.5):
        """Reverberacion (peines y pasatodos), doblar la cola sobre el inicio, limitar y devolver enteros de 16 bits."""
        colas = []
        for canal, corrimiento in ((self.izq, 0), (self.der, 17)):
            suma = array("d", bytes(8 * self.total))
            for largo, realimenta in ((1087, 0.86), (1171, 0.85), (1259, 0.84), (1361, 0.83)):
                d = largo + corrimiento
                memoria = [0.0] * d
                idx = 0
                grave = 0.0
                E = self.envio
                for i in range(self.total):
                    y = memoria[idx]
                    grave = y * 0.72 + grave * 0.28
                    memoria[idx] = E[i] + grave * realimenta
                    suma[i] += y
                    idx += 1
                    if idx == d:
                        idx = 0
            for largo in (403 + corrimiento, 131 + corrimiento):
                memoria = [0.0] * largo
                idx = 0
                for i in range(self.total):
                    guardado = memoria[idx]
                    entrada = suma[i]
                    memoria[idx] = entrada + guardado * 0.5
                    suma[i] = guardado - entrada * 0.5
                    idx += 1
                    if idx == largo:
                        idx = 0
            for i in range(self.total):
                canal[i] += suma[i] * humedad * 0.25
            colas.append(canal)
        n = self.n
        salida = []
        for canal in colas:
            for i in range(self.total - n):
                canal[i] += canal[n + i]
            # Un pasabajos suave para que suene a sala y no a sintetizador.
            previo = canal[n - 1]
            for vuelta in range(2):
                for i in range(n):
                    previo = previo + 0.55 * (canal[i] - previo)
                    if vuelta == 1:
                        canal[i] = previo
            salida.append(canal)
        pico = max(max(abs(v) for v in salida[0][:n]), max(abs(v) for v in salida[1][:n]), 1e-9)
        escala = 0.72 / pico
        datos = array("h", bytes(4 * n))
        for i in range(n):
            datos[2 * i] = int(max(-1.0, min(1.0, math.tanh(salida[0][i] * escala * 1.15) / 1.15 * 1.08)) * 32767)
            datos[2 * i + 1] = int(max(-1.0, min(1.0, math.tanh(salida[1][i] * escala * 1.15) / 1.15 * 1.08)) * 32767)
        return datos


def pista_menu():
    """«Octava fila»: re menor, 60 pulsos por minuto, 16 compases. El motivo es un salto de octava (re-re)."""
    azar = random.Random(8)
    p = Pista(64.0)
    # (bajo, colchon, notas del arpegio)
    acordes = [
        (38, (53, 57, 60, 64), (62, 69, 76, 77, 72)),        # Dm9
        (34, (50, 53, 57, 62), (58, 65, 69, 74, 70)),        # Bbmaj7
        (41, (53, 57, 60, 64), (60, 65, 69, 76, 72)),        # Fmaj7
        (36, (52, 55, 57, 62), (60, 67, 69, 74, 76)),        # C6/9
        (43, (53, 58, 62, 69), (58, 62, 69, 74, 77)),        # Gm9
        (41, (50, 57, 62, 65), (62, 65, 69, 74, 77)),        # Dm/F
        (34, (50, 53, 57, 62), (58, 62, 65, 69, 74)),        # Bbmaj7
        (45, (52, 55, 57, 62), (57, 64, 67, 69, 74)),        # A7sus4 -> A7
    ]
    patron = (0.0, 0.5, 1.0, 2.0, 2.5, 3.0)
    for vuelta in range(2):
        for c, (grave, colchon, arpegio) in enumerate(acordes):
            t = (vuelta * 8 + c) * 4.0
            p.bajo(t, grave, 3.6)
            for n, nota in enumerate(colchon):
                if c == 7 and nota == 62:
                    p.colchon(t, 62, 1.9, 0.04, -0.3 + 0.2 * n)
                    p.colchon(t + 2.0, 61, 1.6, 0.04, -0.3 + 0.2 * n)   # la sensible: pide volver a re menor
                else:
                    p.colchon(t, nota, 3.4, 0.042, -0.3 + 0.2 * n)
            for n, golpe in enumerate(patron):
                if vuelta == 1 and n in (1, 4) and c % 2 == 1:
                    continue  # la segunda vuelta deja aire para la melodia
                nota = arpegio[(n + c) % len(arpegio)] if n else arpegio[0]
                p.piano(t + golpe + azar.uniform(-0.012, 0.012), nota, azar.uniform(0.3, 0.46) * (1.15 if n == 0 else 1.0),
                        azar.uniform(-0.35, 0.35))
    # Melodia de la segunda vuelta (compases 9 a 16): tiempo dentro del compas, nota, fuerza.
    melodia = [
        (0, 0.0, 74, 0.5), (0, 1.0, 86, 0.62), (0, 3.0, 84, 0.5),
        (1, 0.0, 81, 0.55), (1, 2.0, 77, 0.45), (1, 3.0, 79, 0.45),
        (2, 0.0, 81, 0.6), (2, 1.5, 84, 0.5), (2, 3.0, 81, 0.45),
        (3, 0.0, 79, 0.55), (3, 2.0, 76, 0.45),
        (4, 0.0, 74, 0.5), (4, 1.0, 86, 0.62), (4, 3.0, 82, 0.5),
        (5, 0.0, 81, 0.55), (5, 2.0, 77, 0.5), (5, 3.5, 74, 0.4),
        (6, 0.0, 77, 0.55), (6, 1.5, 74, 0.45), (6, 3.0, 70, 0.45),
        (7, 0.0, 69, 0.55), (7, 2.0, 73, 0.5), (7, 3.0, 76, 0.45),
    ]
    for compas, tiempo, nota, fuerza in melodia:
        p.piano(32.0 + compas * 4.0 + tiempo + azar.uniform(-0.01, 0.01), nota, fuerza * 0.9, 0.12, 3.4)
    return p.mezclar(0.55)


def pista_sala():
    """«Sala»: ambiente de partida. Casi quieto, para acompanar sin distraer ni dar pistas."""
    azar = random.Random(64)
    p = Pista(96.0, 9.0)
    acordes = [
        (38, (50, 57, 64, 65)), (34, (50, 53, 57, 62)), (43, (50, 55, 58, 62)), (38, (50, 57, 62, 64)),
        (41, (48, 53, 57, 64)), (36, (48, 55, 60, 64)), (34, (46, 53, 58, 62)), (45, (52, 57, 62, 64)),
    ]
    for c, (grave, colchon) in enumerate(acordes):
        t = c * 12.0
        p.bajo(t, grave, 10.5, 0.07)
        for n, nota in enumerate(colchon):
            p.colchon(t + 0.4 * n, nota, 9.0, 0.034, -0.45 + 0.3 * n, 3.5, 2.6)
    escala = (62, 65, 67, 69, 72, 74, 77, 79, 81)
    t = 3.0
    while t < 92.0:
        nota = azar.choice(escala)
        p.campana(t, nota, azar.uniform(0.16, 0.3), azar.uniform(-0.6, 0.6))
        if azar.random() < 0.35:
            p.campana(t + azar.choice((0.75, 1.5)), nota + azar.choice((-5, 7, 12 if nota < 72 else -12)), 0.14,
                      azar.uniform(-0.6, 0.6))
        t += azar.uniform(5.0, 9.5)
    return p.mezclar(0.7)


def guardar(nombre, datos):
    destino = os.path.join(RAIZ, "sonido", "musica")
    os.makedirs(destino, exist_ok=True)
    with tempfile.TemporaryDirectory() as carpeta:
        ruta_wav = os.path.join(carpeta, nombre + ".wav")
        with wave.open(ruta_wav, "wb") as archivo:
            archivo.setnchannels(2)
            archivo.setsampwidth(2)
            archivo.setframerate(SR)
            archivo.writeframes(datos.tobytes())
        ruta_ogg = os.path.join(destino, nombre + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", ruta_wav, "-c:a", "libvorbis", "-q:a", "5",
                        "-map_metadata", "-1", ruta_ogg], check=True)
    pico = max(abs(v) for v in datos) / 32767.0
    media = math.sqrt(sum(v * v for v in datos) / len(datos)) / 32767.0
    salto = max(abs(datos[0] - datos[-2]), abs(datos[1] - datos[-1])) / 32767.0
    print(f"{nombre}: {len(datos) // 2 / SR:.1f} s, pico {pico:.2f}, media {media:.3f}, salto en la costura {salto:.4f}")


if __name__ == "__main__":
    cual = sys.argv[1] if len(sys.argv) > 1 else "todas"
    if cual in ("menu", "todas"):
        guardar("menu", pista_menu())
    if cual in ("sala", "todas"):
        guardar("sala", pista_sala())
