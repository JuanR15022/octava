# Código fuente de los programas GPL que acompañan a OCTAVA

OCTAVA no es GPL ni contiene código GPL. En la carpeta `motores/` van, como **programas aparte**, tres cosas con
licencia GNU GPL versión 3 (texto completo en `GPL-3.0.txt`, en esta misma carpeta). OCTAVA los arranca y les habla
por texto (protocolo UCI); no los enlaza ni los modifica: son los binarios oficiales, sin cambios.

| Programa | Versión exacta | Código fuente |
|---|---|---|
| Stockfish | 19 (etiqueta `sf_19`) | https://github.com/official-stockfish/Stockfish/tree/sf_19 — zip: https://github.com/official-stockfish/Stockfish/archive/refs/tags/sf_19.zip |
| Lc0 (Leela Chess Zero) | v0.32.1 | https://github.com/LeelaChessZero/lc0/tree/v0.32.1 — zip: https://github.com/LeelaChessZero/lc0/archive/refs/tags/v0.32.1.zip |
| Redes de Maia (maia-1100 … maia-1900) | Maia-1 | https://github.com/CSSLab/maia-chess (carpeta `maia_weights`) |

Lc0 trae además oneDNN (Apache 2.0, `motores/lc0/bin/DNNL-LICENSE`) y mimalloc (MIT, `motores/lc0/bin/mimalloc-LICENSE`).

**Antes de publicar OCTAVA** (hoy no se publica: esta carpeta es de uso personal): la GPL pide entregar el código
fuente junto con los binarios, o una oferta escrita válida. Lo seguro es meter en el paquete los zip de fuentes de
esas versiones exactas (los enlaces de arriba) en una carpeta `fuentes/`. Queda anotado como pendiente de la Fase 7.
