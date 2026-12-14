# Datos de terceros dentro de OCTAVA

Los dos conjuntos son de **dominio público (CC0 1.0)**: se pueden usar, cambiar y repartir sin condiciones,
también en un producto comercial. Aun así se nombra la fuente por cortesía.

| Archivo | Qué es | Fuente | Licencia |
|---|---|---|---|
| `aperturas.tsv` | 3.865 líneas de apertura con código ECO y nombre. Se añadió la huella de la posición final de cada línea (`tools/hacer_aperturas.gd`). | lichess-org/chess-openings — https://github.com/lichess-org/chess-openings | CC0 1.0 |
| `puzzles/*.tsv` | 24.000 puzzles de táctica: 1.000 por cada tramo de 100 puntos entre 400 y 2.799, elegidos entre los mejor valorados y más jugados (`tools/bajar_datos.py puzzles`). Solo id, posición, jugadas, nivel y temas. | Base de puzzles de lichess — https://database.lichess.org/#puzzles | CC0 1.0 |

No se copió código de lichess: solo estos datos. Las ideas de las aperturas, las lecciones, los finales y las
frases del «¿por qué?» son texto propio de OCTAVA (`i18n/aprender.csv`).

Las tablas de finales Syzygy **no** vienen dentro: son una descarga opcional (`tools/bajar_syzygy.py`) que queda
en `motores/syzygy/`, fuera del programa, y el motor las lee por su cuenta.

## Contenido de la comunidad de lichess (revisado el 10 dic 2026)

| Contenido | ¿Dentro del juego? | Por qué |
|---|---|---|
| Base de puzzles (con sus etiquetas de tema) | **Sí** (ya estaba). Desde hoy se ofrecen 16 temas más de la misma base: ataque en cada flanco, rey expuesto, f2/f7, peón avanzado, jaque descubierto y doble, despeje, jugada intermedia, eliminar al defensor, interferencia, rayos X, mate en 4 y finales de alfiles, caballos y damas. Los ids de los temas vienen en la columna `Themes` del CSV; los **nombres** que se muestran son traducción propia. | CC0 1.0 (database.lichess.org: las exportaciones de la base se publican bajo CC0). |
| Aperturas con nombre (chess-openings) | **Sí** (ya estaba). | CC0 1.0. |
| Base de partidas y base de evaluaciones | No se incluyeron: pesan decenas de GB y el juego no las necesita (el análisis lo hace el motor en el PC). Se podrían incluir. | CC0 1.0. |
| Descripciones de los temas (`puzzleTheme.xml` de lila) | **No.** | Es parte del código de lichess (AGPL): no se copia. |
| **Estudios** que suben los usuarios | **No se incluye ninguno.** | Son de sus autores y no llevan una licencia abierta por estudio; no se pudo confirmar en los términos de lichess un permiso para redistribuirlos. |
| Explorador de aperturas (maestros), retransmisiones, práctica | **No.** | Sin licencia de datos abierta confirmada. |

### En su lugar: «Traer de lichess» (Mis partidas)

El jugador puede traer **por su cuenta y para su uso** un estudio, un capítulo, una partida o las últimas 50
partidas de un usuario, pegando el enlace o escribiendo el usuario. El programa lo pide a la API pública de
lichess (sin cuenta ni clave): `/api/study/{id}.pgn`, `/api/study/{id}/{capitulo}.pgn`, `/game/export/{id}`
y `/api/games/user/{usuario}`. Lo traído se guarda como PGN en la carpeta de partidas del usuario
(`%APPDATA%\Godot\app_userdata\OCTAVA\partidas`), **no** dentro del programa ni de sus datos, y no se
reparte con él. Se hace una petición a la vez y, si lichess responde 429, se pide esperar un minuto, como
indica su documentación. El programa se identifica como «Octava (ajedrez de escritorio)», sin datos de la persona.
