# Créditos y licencias

Todo lo que entra a OCTAVA se anota aquí con autor, licencia y enlace. Nada GPL, AGPL ni «no comercial» va dentro del programa
(lista de lo permitido en `docs/PLAN.md` §5).

## Programas que OCTAVA usa como procesos aparte
| Qué | Versión | Licencia | Fuente |
|---|---|---|---|
| Stockfish | 19 (`sf_19`) | GPL-3.0 | https://github.com/official-stockfish/Stockfish/tree/sf_19 |
| Lc0 (Leela Chess Zero), binario cpu-dnnl | 0.32.1 | GPL-3.0 (incluye oneDNN, Apache 2.0, y mimalloc, MIT) | https://github.com/LeelaChessZero/lc0/tree/v0.32.1 |
| Redes de Maia 1100–1900 (las usa Lc0) | Maia-1 | GPL-3.0 | https://github.com/CSSLab/maia-chess |

No se enlazan con OCTAVA: se arrancan y se les habla por texto (UCI). Detalle en `motores/<motor>/LICENCIA.md`.

## Herramientas
| Qué | Licencia |
|---|---|
| Godot Engine 4.7.2 | MIT |
| FFmpeg (solo para pasar la música de WAV a OGG al fabricarla; no se distribuye) | LGPL/GPL |

## Piezas (arte de terceros)
Detalle archivo por archivo en `arte/piezas/LICENCIAS.md`.

| Juego | Autor | Licencia |
|---|---|---|
| chessnut | Alexis Luengas | Apache 2.0 |
| rhosgfx | RhosGFX | CC0 1.0 |
| fantasy, celtic, spatial | Maurizio Monge | MIT |

## Vista 3D (recursos de terceros, todos CC0)

Todo viene de **Poly Haven** (https://polyhaven.com), que publica bajo **CC0 1.0** (dominio público: uso comercial, modificación y redistribución sin condiciones; la atribución es cortesía). Los originales bajados están en `arte/piezas3d/fuente/` y `arte/fondos/fuente/` (no se exportan); lo que usa el juego lo generan `tools/hacer_piezas_3d.gd` y `tools/hacer_fondos.gd`.

| Qué | Dónde | Autor | Fuente | Licencia |
|---|---|---|---|---|
| Juego de ajedrez esculpido: solo la geometría de las 6 piezas, su mapa de relieve y su oclusión (los materiales son los del juego) | `arte/piezas3d/` | Riley Queen | https://polyhaven.com/a/chess_set | CC0 1.0 |
| Luz y fondo del «Estudio» (panorama, reducido y desenfocado) | `arte/fondos/estudio_cielo.exr` | Greg Zaal | https://polyhaven.com/a/fireplace | CC0 1.0 |
| Luz y fondo de la «Sala de piedra» (panorama, reducido y desenfocado) | `arte/fondos/sala_cielo.exr` | Andreas Mischok | https://polyhaven.com/a/castle_zavelstein_cellar | CC0 1.0 |
| Madera de la mesa del «Estudio» | `arte/fondos/estudio_mesa_*.jpg` | Jenelle van Heerden | https://polyhaven.com/a/smoked_walnut_veneer | CC0 1.0 |
| Piedra de la mesa de la «Sala de piedra» | `arte/fondos/sala_mesa_*.jpg` | Dimitrios Savva | https://polyhaven.com/a/mixed_rock_tiles | CC0 1.0 |

Los libros, la taza, las velas y el polvo de los ambientes están hechos por código (propios).

## Obra propia de OCTAVA

- **Vista 3D** (`src/ui/vista3d/`): tablero, materiales (madera, mármol, metal, laca), piezas «Torneadas», trozos y partículas generados por código. Desde la 0.7.2 las piezas «Clásicas» (las de por defecto), el caballo de los dos juegos y los ambientes usan recursos CC0 de Poly Haven: ver la tabla «Vista 3D (recursos de terceros)» más abajo. Ningún sonido de terceros. El video y las capturas de `docs/vista3d/` salen del propio programa (Movie Maker de Godot; FFmpeg solo para pasarlo a MP4, no se distribuye).
Hecha para este proyecto por Juan José Restrepo con ayuda de IA (Claude Code). Sin muestras, grabaciones ni imágenes de terceros.

| Qué | Dónde | Cómo se hizo | Licencia |
|---|---|---|---|
| Música «Octava fila» (menú) | `sonido/musica/menu.ogg` | Síntesis aditiva escrita en `tools/musica.py` (semilla fija, repetible) | Propia, todos los derechos del autor |
| Música «Sala» (partida) | `sonido/musica/sala.ogg` | Igual: `tools/musica.py` | Propia |
| Sonidos del tablero y de la interfaz | `src/autoload/sonido.gd` | Se sintetizan al vuelo dentro del programa (modos de vibración por material) | Propia |
| Codificador de GIF (exportar el mejor momento) | `src/revision/gif.gd` | Escrito desde la especificación pública GIF89a (LZW; sus patentes vencieron en 2003-2004), sin código de terceros | Propia |
| Logo, icono e imagen de arranque | `src/ui/marca.gd`, `arte/marca/` | Dibujo vectorial propio | Propia |
| Rivales de la escalera: nombres, personalidades, frases y retratos | `src/bots/rivales.gd`, `src/ui/retrato.gd`, `i18n/textos.csv` | Personajes inventados para OCTAVA (ninguno imita a una persona real); los retratos se dibujan por código | Propia |
| Bot Juan: perfil de estilo y libro de aperturas | `src/bots/bot_juan.gd` | Sale solo de las partidas del dueño del programa (las jugadas aquí y los PGN que él traiga), que se quedan en su PC. Su voz clonada solo suena con su interruptor encendido; si no, una voz estándar de reemplazo | Propia |
| Modos de juego (Chess960, mano y cerebro, Armagedón, ventajas, Bronstein y retraso) | `src/bots/modos.gd`, `src/nucleo/ajedrez960.gd`, `src/nucleo/reloj.gd` | Reglas públicas del ajedrez, escritas para OCTAVA | Propia |
| Calibración de niveles | `tools/calibrar.gd`, `datos/calibracion.json` | Torneo propio contra Stockfish con UCI_Elo fijo; los números son de esa escala, con su margen de error | Propia |
| Glicko-2 (nivel del jugador) | `src/clasificacion/glicko.gd` | Escrito desde el artículo público de Mark Glickman (glicko.net), sin código de terceros | Propia |
| Tableros de premio (ébano, coral, jade, medianoche) | `src/ui/estilo.gd` | Los mismos sombreadores con otros colores | Propia |
| Tableros (nogal, verde de torneo, mármol, pizarra) y fondo | `src/ui/tablero.gdshader`, `src/ui/fondo.gdshader` | Pintados por fórmula (sombreadores) | Propia |

## Tipografías
OCTAVA no incluye archivos de fuentes: usa las que ya tiene Windows (Palatino Linotype, Segoe UI, Consolas) y, si faltan, las
genéricas del sistema. Si algún día se distribuye para otro sistema, se elegirán fuentes con licencia libre (OFL) y se anotarán aquí.

## Partidas de exhibición del menú
Cinco partidas clásicas (`src/ui/exhibicion.gd`): la «Inmortal» (Anderssen–Kieseritzky, Londres 1851), la de la Ópera
(Morphy–duque de Brunswick y conde Isouard, París 1858), la «Siempreviva» (Anderssen–Dufresne, Berlín 1852), la «Inmortal
peruana» (Canal–N. N., Budapest 1934) y la «Partida del siglo» (D. Byrne–Fischer, Nueva York 1956). Las jugadas de una
partida son hechos y no tienen derechos de autor; los rótulos están escritos para OCTAVA.

## Referencias usadas para las pruebas
- Números de perft: https://www.chessprogramming.org/Perft_Results

## Datos de «Aprender»

| Qué | Fuente | Licencia |
|---|---|---|
| Nombres de aperturas y códigos ECO (`datos/aperturas.tsv`, 3.865 líneas) | lichess-org/chess-openings — https://github.com/lichess-org/chess-openings | CC0 1.0 (dominio público) |
| 24.000 puzzles de táctica (`datos/puzzles/`) | Base de puzzles de lichess — https://database.lichess.org/#puzzles | CC0 1.0 (dominio público) |
| Ideas de las 62 aperturas, 8 lecciones, 10 finales, logros y frases del «¿por qué?» (`i18n/aprender.csv`, `src/aprender/`) | Obra propia de OCTAVA | Del proyecto |

Detalle en `datos/LICENCIAS.md`. No se copió código de lichess: solo se usan esos dos conjuntos de datos.

**«Traer de lichess»** (Mis partidas) baja, a pedido del jugador y por la API pública de lichess, un estudio, un capítulo
o partidas suyas, y las guarda en su PC para uso personal. Nada de eso viene dentro de OCTAVA ni se reparte con él: los
estudios pertenecen a sus autores.

## Voces nativas en español (ElevenLabs Voice Library)

Con la interfaz en español, los personajes hablan con voces de la **Voice Library** compartida de ElevenLabs
(no clonadas por nosotros, no imitan a nadie real y ninguna es la de Juan). Se usan por su id con la API de
texto a voz, sin añadirlas a la cuenta. Licencia: la de la Voice Library de ElevenLabs — con plan de pago
(la cuenta es Creator) el audio generado admite uso comercial; quien comparte la voz puede retirarla;
el plazo de aviso (730 días en todas) protege a quien la añadió a su cuenta, y la cuenta no tiene huecos libres, así que aquí no cuenta. Si una desaparece, el servicio
devuelve error y suena el respaldo local (`src/voz/voz.gd`). En inglés siguen las voces premade de ElevenLabs.
Lista en `src/voz/voces.gd` (`NATIVAS`). Elegidas el 10 dic 2026.

Las frases fijas de partida (las de los rivales, las del narrador y la prueba de voz, en español y en inglés) vienen
ya grabadas dentro del programa (`sonido/voz/`, 262 audios, 14 dic 2026, plan de pago Creator): suenan en cualquier PC
sin clave ni conexión. Se rehacen con `tools/empaquetar_voces.gd`. Igual que las frases de estudio de `sonido/ensenanza/`,
ese audio solo se puede usar como parte de OCTAVA (ver `LICENSE`).

| Voz | id | Acento | Quién la usa |
|---|---|---|---|
| Leo Timoteo | `la6RPabI2cxKM6nIEr7B` | latinoamericano | Nico |
| Grandma Aurora | `aYQAm4rWuigkeuRA5i92` | latinoamericano | Doña Rosa |
| Mario | `tomkxGQGz4b1kE0EM722` | latinoamericano | Tomás |
| Marcela | `86V9x9hrQds83qf7zaGn` | colombiano | Lucía |
| El Boga | `NGuczaxV7CJACyG07XxA` | colombiano | Beto |
| Isabel | `rixsIpPlTphvsJd2mI03` | mexicano | Irene |
| Tony | `851ejYcv2BoNPjrkw93G` | de España | Samuel |
| Lina | `yfUfwZTRubVrsUZWqzwp` | colombiano | Valentina |
| Mauricio | `94zOad0g7T7K4oa7zhDq` | latinoamericano | Ramiro |
| Sara Martin | `gD1IexrzCvsXPHUuT0s3` | de España | Sofía |
| Arturo Casares | `N2HSRirbsHTZ8DE2WqjB` | latinoamericano | Don Aurelio |
| Tatiana Martin | `2rigMbVWLdqtBSCahJFX` | latinoamericano | La maestra Elena |
| Enrique M. Nieto | `gbTn1bmCvNgk0QEAVyfM` | mexicano | Narrador (pareja de George, por defecto) |
| Lydia | `SDVJaMLoJa7wc3s2sn7d` | de España | Narrador (pareja de Matilda) |
| Alberto Rodríguez | `l1zE9xgNpUTaQCZzpNJa` | latinoamericano | Narrador (pareja de Daniel) |
| Martin Alvarez | `Wl3O9lmFSMgGFTTwuS6f` | latinoamericano | Narrador (pareja de Brian) |
| Pilar Durán | `x6LHvMgpXmty838MUqHh` | colombiano | Narrador (pareja de Alice) |
| Ninoska | `zl1Ut8dvwcVSuQSB9XkG` | latinoamericano | Entrenador |
| Jero | `BA9cNjWbhQS21s1zvak0` | colombiano | Bot Juan (voz de reemplazo) |
| Raquel | `1eHrpOW5l98cxiSRjbzJ` | de España | Narrador (pareja de Sarah) |

## Retratos de los rivales
OCTAVA incluye cinco expresiones de cada uno de sus doce personajes ficticios (`arte/rivales/<id>/`).
Samuel, Valentina, Ramiro, Sofía, Don Aurelio y la maestra Elena se ilustraron con ImageGen de OpenAI en Codex el
10 de diciembre de 2026. Para esas ilustraciones se aplican los [términos de OpenAI sobre el contenido generado](https://openai.com/policies/terms-of-use/#content).
Las ilustraciones de Beto, Irene, Lucía, Nico, Doña Rosa y Tomás se recibieron en el relevo de OCTAVA del mismo día.
El dibujo propio por código sirve de respaldo. El estilo y el proceso están en `arte/rivales/LEEME.md`.

## Textos de las licencias
En `docs/licencias/` (y en la carpeta `licencias/` junto al programa): GPL-3.0 (motores), Apache-2.0 (piezas chessnut
y oneDNN), la licencia MIT de Godot y `FUENTES-GPL.md`, que dice dónde está el código fuente exacto de cada motor.
Pendiente para el día que se publique: meter en el paquete los zip de fuentes de los motores, el `COPYRIGHT.txt` de
Godot y el texto MIT de las piezas de Maurizio Monge tal como viene en su repositorio.

Las tablas de finales Syzygy (de Ronald de Man) **no** se reparten con OCTAVA: son una descarga opcional del
jugador (`tools/bajar_syzygy.py`) que queda en `motores/syzygy/` y que el motor lee por su cuenta.
