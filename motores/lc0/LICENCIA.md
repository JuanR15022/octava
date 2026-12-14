# Lc0 (Leela Chess Zero) y las redes de Maia

## Lc0
- Versión: Lc0 v0.32.1, binario oficial para Windows «cpu-dnnl» (no necesita tarjeta gráfica).
- Licencia: **GNU GPL versión 3** (con un permiso adicional de sus autores para enlazarlo con bibliotecas de NVIDIA, que aquí no se usan). Texto completo en `bin/COPYING` tras instalar y en https://www.gnu.org/licenses/gpl-3.0.txt
- Código fuente exacto de esta versión: https://github.com/LeelaChessZero/lc0/tree/v0.32.1
- Binario oficial: https://github.com/LeelaChessZero/lc0/releases/tag/v0.32.1
- Viene con dos bibliotecas, cada una con su licencia junto al programa: oneDNN/DNNL (Apache 2.0, `bin/DNNL-LICENSE`) y mimalloc (MIT, `bin/mimalloc-LICENSE`).

## Redes de Maia (maia-1100 … maia-1900)
- Qué son: nueve redes entrenadas con partidas de personas de lichess para jugar **como una persona** de ese nivel (no como un motor fuerte al que se le quita fuerza).
- Autores: proyecto Maia Chess (CSSLab, Universidad de Toronto; McIlroy-Young, Sen, Kleinberg y Anderson, 2020).
- Licencia: **GNU GPL versión 3**. Fuente y pesos: https://github.com/CSSLab/maia-chess (carpeta `maia_weights`).

## Cómo los usa OCTAVA
Como **programa aparte**: OCTAVA arranca `lc0.exe` con una red de Maia y le habla por texto (protocolo UCI, `go nodes 1`). No lo enlaza, no lo modifica y no incluye su código. Ni Lc0 ni las redes están en el repositorio: los baja `tools/instalar_motores.sh` a `motores/lc0/bin/`. Sin ellos, los rivales de 1100 a 1900 juegan con Stockfish limitado.

Si OCTAVA se distribuye con Lc0 y Maia dentro del instalador, hay que incluir esta nota, el texto de la GPL y el código fuente de Lc0 y de Maia (o estos enlaces junto con una copia de los fuentes).
