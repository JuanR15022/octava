# PLAN — OCTAVA · ajedrez de escritorio para Windows

Fase 1 (investigación y decisiones). Escrito el 9 dic 2026 por Claude Code · Fable 5.2.
Estado: **aprobado por Juan el 9 dic 2026, con añadidos (sección 14).** Fase 2 en marcha. Donde la sección 14 y las fases de la sección 10 choquen con algo anterior, mandan ellas.

**Nombre: OCTAVA.** La octava fila es donde un peón deja de ser peón. Sirve para un programa hecho para mejorar, y es un guiño al peón de Pawned Souls. Lema: «Todo peón llega». Otros que consideré: *Marfil y Ébano* (bonito pero largo), *Zugzwang* (difícil de decir), *Gambito de Almas* (demasiado pegado a Pawned Souls). Si no te gusta, cambiarlo cuesta una línea.

Cómo leer las fuentes: **[C]** = comprobado leyendo la fuente primaria hoy · **[P]** = visto solo en resumen de búsqueda o de memoria; se verifica antes de usarlo.

---

## 0. Resumen de decisiones

| Tema | Decisión | Por qué (corto) |
|---|---|---|
| Tecnología | **Godot 4.7.2 + GDScript tipado** | Ya tienes el flujo montado (check.sh, pruebas headless, capturas, cola). Lo que pides de animación es de motor de juegos. UCI y audio en streaming están documentados. |
| Reglas del ajedrez | **Motor de reglas propio**, validado con perft y contra Stockfish | Las bibliotecas buenas son GPL/AGPL y contagiarían todo el programa. |
| Motor de análisis | **Stockfish 19** como programa aparte (UCI) | El más fuerte, GPLv3, se distribuye como .exe separado. |
| Bots humanos | Stockfish (UCI_Elo) en el MVP → **Maia-1 sobre Lc0** para 1100–1900 → prueba de Maia-3 | Maia juega como humano; Stockfish debilitado no. |
| Revisión de partida | Fórmulas de lichess (precisión) + tabla de chess.com (clasificación) + reglas propias de brillante/gran jugada | Todo público y reimplementable sin copiar código AGPL. |
| Explicaciones | **Hechos primero**: detectores deterministas sobre las líneas del motor; el texto sale de plantillas. Un LLM solo puede redactar esos hechos | Así no se inventa nada. |
| Voz | ElevenLabs con **tope de 30.000 créditos/mes**, caché en disco y respaldo local | Tu cuenta tiene 131.000/mes y la comparten Eco, LifeOS y los juegos. |
| Estilo | «Clásico con alma»: tablero 2D Staunton con capturas que rompen la pieza, ambiente que reacciona y **vista 3D opcional** más adelante | No sacrificar lectura del tablero, que es lo que hace aprender. |
| Mi nivel | Glicko-2 con margen de error, partidas de ubicación y rivales recomendados | Sección 14-B. |
| Bot Juan | Juega con tus aperturas y estilo; tu voz solo cuando la verifiques | Sección 14-C. |
| Licencia de lo nuestro | Código propio sin dependencias GPL enlazadas; motores GPL como procesos aparte, con su licencia y fuente | Te deja la puerta abierta a publicarlo como quieras. |

---

## 1. Estilo y animaciones

### El juego que recordabas
**Pawned Souls existe y se llama así.** Lo hace un desarrollador solo (Mika). Es un *soulslike* de ajedrez: manejas un peón y peleas contra piezas enemigas que atacan según su movimiento (caballo en L, alfil con proyectiles en diagonal, torre en líneas). Steam previsto para Q3 2027.
- Artículo [C]: https://www.dexerto.com/gaming/new-steam-game-turns-chess-into-dark-souls-with-brutal-bosses-3421812/
- Ficha de Steam (capturas y tráiler) [P]: https://store.steampowered.com/app/5327580/Pawned_Souls/
- Versión gratis en itch.io desde ago 2026 [P]: https://gaming-st.com/pc-games/pawned-souls-chess-soulslike-steam-coming-2026/

Otros oscuros con piezas animadas, por si era otro:
- **Chess: Blood The Board** (VH Games, 29 sep 2026) [C]: ajedrez estándar; en cada captura la pieza cruza el tablero, saca el arma y pelea. Caminar, combate y sangre se apagan por separado. https://store.steampowered.com/app/5084100/
- **Stonemachia** (soulslike donde eres un peón) [P]: https://ixbt.games/en/news/2026/05/26/v-steam-vysel-saxmatnyi-soulslike-pro-pesku-prevrashhaiushhuiusia-v-drugie-figury.html
- **Chase the King** (ajedrez gótico, 20 nov 2026) [P]: https://cogconnected.com/2026/10/chase-the-king-will-make-its-move-on-steam-this-november/
- **Chess Ultra** (Ripstone), referente de ajedrez clásico vistoso [P]: https://nintendoworldreport.com/review/45808

### Opinión honesta
Copiar el combate de Pawned Souls en cada captura sería un error para este programa: alarga la partida, tapa el tablero y se vuelve repetitivo a la décima vez. Blood The Board lo sabe y por eso deja apagarlo. Lo que sí vale la pena llevarse es **el peso**: que cada jugada se sienta física y cada captura duela.

### Propuesta «Clásico con alma»
Base: tablero 2D visto desde arriba, piezas Staunton, madera/mármol, luz cálida. Encima:

| Momento | Efecto | Tiempo |
|---|---|---|
| Mover | Deslizamiento con ease-out; la pieza se levanta un poco y su sombra se separa | 180–220 ms (lichess usa 200 ms por defecto [C]) |
| Arrastrar | Pieza +8 % de tamaño, sombra suave, casilla destino iluminada, «fantasma» en el origen | inmediato |
| Soltar | Pequeño asentamiento (squash 4 %) + sonido de madera según la fuerza | 80 ms |
| Captura | Pausa de impacto, la pieza capturada se deshace en ceniza/brasas, temblor de 2–3 px | pausa 50–70 ms, total ≤ 350 ms |
| Jaque | Pulso rojo en la casilla del rey, tono grave | 300 ms |
| Mate | Cámara lenta, la luz baja, el rey cae | ~1,2 s (se puede saltar) |
| Enroque / promoción | Dos piezas coreografiadas / destello dorado | 250 ms |
| Jugada brillante (en revisión) | Destello frío + nota musical | 400 ms |

- **Modo dramático** (apagado por defecto, nunca en bullet/blitz): en capturas importantes la pieza embiste a la otra con una mini coreografía de 0,6–0,8 s. Es el guiño a Pawned Souls.
- **Velocidades** como chess.com: ninguna / lenta / media / rápida / natural (chess.com ofrece Slow, Medium, Fast, Natural, Arcade [P]: https://support.chess.com/article/2004-live-chess-settings).
- **Reducir movimiento**: un interruptor que deja solo deslizamiento corto, sin temblor ni partículas.
- Además: resaltado de última jugada, puntos de jugadas legales, premove, flechas y círculos con clic derecho (como lichess; valores por defecto de chessground [C]: https://raw.githubusercontent.com/lichess-org/chessground/master/src/state.ts).
- Regla de diseño: los efectos se añaden por capas y se prueban uno a uno («Juice it or lose it», Jonasson y Purho, 2012 [P]). Ninguno puede tapar una pieza más de 100 ms.

---

## 2. Tecnología

| Criterio | Godot 4.7.2 | Tauri 2 + web | Electron | Flutter / Rust (Bevy) |
|---|---|---|---|---|
| Animación, partículas, shaders | **Excelente**, es su terreno | Buena, pero el look «juego» cuesta más en DOM/canvas | Igual que Tauri | Buena / mucho trabajo de UI |
| Motor UCI | `OS.execute_with_pipe` da stdin/stdout sin bloquear [C]; hay que matar el proceso al salir | Sidecar con eventos, lo más cómodo [C] | Fácil | Fácil |
| Voz en streaming | PCM por `AudioStreamGeneratorPlayback.push_buffer` [C]; MP3 solo frase completa [C]; micrófono con `AudioEffectCapture` [C] | WebAudio, trivial | Trivial | Regular |
| Instalador | Exportar + Inno Setup | NSIS/MSI incluidos | Incluido | Incluido / manual |
| Actualizaciones | **No trae**; hay que hacerlo (JSON de versión + descargar instalador) [C] | Updater firmado incluido [C] | Incluido | Manual |
| Bibliotecas de ajedrez | Casi nada usable (la que hay es AGPL [C]) | chess.js BSD [C]; chessground/chessops GPL-3 [C] | Igual | shakmaty GPL-3 [C], cozy-chess MIT [C] |
| Lo que ya tienes | AGENTS.md, check.sh, run_tests.gd, capturas, cola, voces | Nada | Nada | Nada |

**Decisión: Godot 4.7.2**, misma versión de vector-zero (`tools/godot/Godot_v4.7.2-stable_win64_console.exe`).
Lo que se paga: escribir el motor de reglas y un actualizador sencillo. Lo primero se necesitaba igual para no caer en GPL; lo segundo es un día de trabajo.
Si en el futuro lo quisieras en web o celular, Tauri sería el segundo lugar; no vale la pena hoy.

Fuentes: https://docs.godotengine.org/en/stable/classes/class_os.html · https://docs.godotengine.org/en/stable/classes/class_audiostreamgeneratorplayback.html · https://docs.godotengine.org/en/stable/classes/class_audiostreammp3.html · https://docs.godotengine.org/en/stable/classes/class_httpclient.html · https://v2.tauri.app/develop/sidecar/ · https://v2.tauri.app/plugin/updater/ · https://godotengine.org/asset-library/asset/4112

---

## 3. Bot con niveles

### Lo que se encontró
- **Stockfish 19** (5 sep 2026), binario universal de Windows que detecta la CPU solo [C]: https://github.com/official-stockfish/Stockfish/releases/tag/sf_19
  - `Skill Level` 0–20 y `UCI_Elo` **1320–3190**, calibrado contra otros motores (CCRL Blitz), no contra humanos [C]: https://raw.githubusercontent.com/official-stockfish/Stockfish/master/src/search.h
  - Problema conocido: se debilita metiendo errores al azar, así que alterna jugadas perfectas con regalos absurdos. No se siente humano.
  - Los 8 niveles de lichess combinan skill, profundidad y tiempo (del nivel 1 = skill −9, prof. 5, 50 ms, al 8 = skill 20, prof. 22, 1 s) [C]: https://raw.githubusercontent.com/lichess-org/fishnet/master/src/api.rs
- **Maia** (redes entrenadas para jugar como humanos de cierto Elo):
  - Maia-1: 9 redes, de 1100 a 1900, sobre Lc0 con `go nodes 1`; GPL [C]: https://github.com/CSSLab/maia-chess
  - Maia-2: código y pesos MIT, pero es un paquete de Python/PyTorch [C]: https://github.com/CSSLab/maia2
  - **Maia-3** (2026): un solo modelo para Elo 600–2600 [P], tamaños 5M/23M/79M, trae modo UCI; código y pesos **AGPLv3**; hoy necesita Python + PyTorch [C]: https://github.com/CSSLab/maia3 · https://huggingface.co/UofTCSSLab/Maia3-79M
- **Con personalidad**: Patricia, muy agresivo y sacrificador, **MIT** [C]: https://github.com/Adam-Kulju/Patricia · Rodent IV, con carpeta de personalidades, GPL-3 [C]: https://github.com/nescitus/rodent-iv

### Decisión: escalera de niveles en tres capas
| Tramo | Quién juega | Cuándo llega |
|---|---|---|
| Principiante (aprox. 400–1000) | Stockfish con selección propia entre varias líneas (MultiPV) y errores «creíbles»: deja piezas colgando a veces, no ve tácticas de 3 jugadas | MVP |
| Club (1100–1900) | MVP: Stockfish `UCI_Elo`. Después: **Maia-1 + Lc0**, que es liviano y sin Python | MVP / Fase 5 |
| Fuerte (2000–3190) y máximo | Stockfish `UCI_Elo` y Stockfish completo | MVP |
| Todo el rango con una sola red | **Maia-3 5M**, solo si la prueba técnica sale bien (correrlo sin arrastrar 1 GB de PyTorch) | Fase 5, prueba |

**Personalidades** (Fase 5), cada una = motor + libro de aperturas propio + manejo del tiempo + voz + frases:
- p. ej. «el Atacante» (Patricia), «el Muro» (Stockfish con aperturas sólidas y cambios), «el Aprendiz» (Maia 1100 que se apura y se equivoca), «la Maestra» (Stockfish fuerte, juega y luego explica).
- Tiempo humano: piensa más en posiciones complicadas, responde rápido en recapturas y aperturas.
- Los Elo mostrados se calibran con torneos automáticos entre bots; hasta entonces se llaman «nivel 1–10», no Elo, para no prometer algo falso.

### Licencias (no soy abogado; esto es la lectura habitual)
- Stockfish, Lc0, Maia-1 y Rodent son **GPLv3**; Maia-3 es **AGPLv3**.
- La FAQ de la GPL dice que pipes, sockets y línea de comandos «son mecanismos normalmente usados entre dos programas separados» [C]: https://www.gnu.org/licenses/gpl-faq.html#MereAggregation. Hablarle a Stockfish por UCI como proceso aparte encaja ahí, así que **tu programa no queda obligado a ser GPL**.
- Lo que **sí** obliga al distribuir: incluir el texto de la licencia, decir qué versión exacta va, y entregar el código fuente de esos motores (lo más simple: meter el .zip de fuentes en el instalador o al lado). No se pueden enlazar dentro del ejecutable.
- Caso real: ChessBase distribuyó Stockfish sin cumplir, fue demandada y en nov 2022 aceptó un año sin distribuirlo y un responsable de cumplimiento [C]: https://stockfishchess.org/blog/2022/chessbase-stockfish-agreement/
- Mientras el programa sea solo para ti, nada de esto aplica: las obligaciones nacen al **distribuir**.
- Pendiente de verificar: licencia de las redes NNUE de Stockfish y sección 6 de la GPLv3 (la página no cargó).

---

## 4. Modos de juego

| Modo | Vale la pena | Cuándo |
|---|---|---|
| Contra el bot, sin reloj, con deshacer y pista | Sí, es el corazón | **MVP** |
| Contra un amigo en el mismo PC (con giro de tablero opcional) | Sí | **MVP** |
| Con reloj: tiempo fijo e **incremento Fischer** (suma N s tras cada jugada) | Sí | **MVP** |
| Ritmos listos: bullet 1+0, 2+1 · blitz 3+0, 3+2, 5+0, 5+3 · rápida 10+0, 10+5, 15+10 · clásica 30+0, 30+20 · a medida | Sí | **MVP** |
| Desde una posición (pegar FEN) y editor de tablero | Sí, sirve para aprender | Fase 3 |
| Tablero de análisis libre con motor | Sí | Fase 3 |
| Puzzles (por tema y nivel, racha, contrarreloj) | Sí | Fase 4 |
| Practicar aperturas y finales contra el bot | Sí | Fase 4 |
| **Retraso Bronstein** (devuelve lo gastado, hasta N s) y **retraso simple** (el reloj espera N s antes de correr) | Sí, barato una vez hecho el reloj | Fase 7 |
| **Chess960** | Sí | Fase 7 |
| **Partidas con ventaja** (sin dama, sin torre, sin caballo, peón y jugada; ventaja de tiempo) | Sí, muy bueno para aprender contra bots fuertes | Fase 7 |
| **Armagedón** (blancas con más tiempo, tablas = ganan negras) | Sí, es solo una regla de resultado | Fase 7 |
| Reloj de arena, tiempo por jugada | Curiosidad | Fase 7 si sobra |
| Variantes (Rey de la colina, Tres jaques, Atómico, Crazyhouse, Horda, Antiajedrez) | Dudoso: cada una rompe el motor de reglas, los bots y la revisión | No, salvo que las pidas |
| En línea contra otras personas | No: exige servidor, cuentas y antitrampas | Fuera de alcance |

Categorías por duración (como lichess: tiempo estimado = inicial + 40 × incremento; bullet < 3 min, blitz < 8, rápida < 25, clásica el resto) [P, de memoria: se verifica en lichess.org/faq antes de mostrarlas].
Reglas de tablas: triple repetición y 50 jugadas por reclamación; quíntuple repetición y 75 jugadas automáticas; ahogado; material insuficiente [P: handbook.fide.com].

---

## 5. Temas, piezas y sonidos

**Ojo con «los de lichess son libres»: no todos.** Licencia de cada juego de piezas [C]: https://raw.githubusercontent.com/lichess-org/lila/master/COPYING.md

| Se pueden usar sin problema | Licencia |
|---|---|
| rhosgfx | CC0 |
| fantasy, spatial, celtic (Maurizio Monge) · staunton (James Clarke) | MIT |
| chessnut | Apache 2.0 |
| kiwen-suwi, firi, totoy, papercut | CC BY 4.0 (dar crédito) |
| shapes | CC BY-SA 4.0 |

| Mejor no | Por qué |
|---|---|
| cburnett (el clásico de lichess), mono, merida, mpchess | GPL: usables, pero complican si algún día vendes; decidir aparte |
| horsey, california, maestro, fresca, cardinal, gioco, tatiana, staunty, dubrovny y otros | CC BY-NC-SA: prohibido uso comercial |
| alpha, chess7, companion, leipzig, reillycraig, riohacha | «Freeware», uso personal o sin licencia |
| Los de chess.com | Son propiedad de chess.com |

- **Tableros**: el tablero por defecto de lichess es AGPL [C]. Los hacemos nosotros: madera, mármol, verde torneo, pizarra oscura, hechos con shaders (cambian de color sin dibujar nada).
- **Los tuyos**: carpeta `temas/` con un formato simple (12 SVG/PNG + un JSON con colores). Sets propios generados con IA de imagen (por la vía de tu sistema) y retocados: uno clásico Staunton, uno «oscuro» inspirado en Pawned Souls.
- **Sonidos**: los de lichess son AGPL o no libres [C]. Se graban/sintetizan propios (madera al mover, captura, jaque, enroque, promoción, fin, reloj bajo), con las herramientas de audio que ya usas en vector-zero. Kenney (CC0) como apoyo [P].
- Todo lo de terceros queda en `CREDITS.md` con licencia y enlace, como en tus otros juegos.

---

## 6. Aprender

| Parte | Datos | Cómo se usa |
|---|---|---|
| **Aperturas** | lichess-org/chess-openings, **CC0**, TSV con ECO, nombre y jugadas [C]: https://github.com/lichess-org/chess-openings | Nombre de la apertura en vivo mientras juegas; explorador; «practicar esta apertura» contra el bot. La **idea** de cada una (planes, casillas clave, trampas típicas) la escribimos nosotros para ~60 aperturas principales, revisada contra el motor. |
| **Medio juego** | Contenido propio | Lecciones cortas interactivas: desarrollo, centro, seguridad del rey, estructuras de peones (aislado, doblado, pasado, cadena), piezas buenas y malas. Cada lección termina con posiciones para resolver. |
| **Tácticas** | Base de puzzles de lichess: **6.217.718 puzzles, CC0**, con rating y temas [C]: https://database.lichess.org/#puzzles | Se empaqueta un subconjunto (~50.000, repartidos por tema y nivel); el resto, descarga opcional. Modos: por tema, racha, repaso espaciado de los fallados. |
| **Finales** | **Syzygy**: 3–5 piezas pesan 939 MiB; 6 piezas, 149 GiB; 7 piezas, 16,7 TiB [C]: https://www.chessprogramming.org/Syzygy_Bases | Stockfish las lee solo (`SyzygyPath`). 3–5 piezas como descarga opcional; para 6–7 piezas, consulta en línea a la tabla de lichess [P: tablebase.lichess.ovh]. Lecciones de finales básicos (rey y dama, rey y torre, oposición, regla del cuadrado, Lucena, Philidor) donde el rival juega perfecto. |
| **Entrenador** | Motor + detectores | En partida: pista graduada (primero «mira tu caballo», luego la casilla, luego la jugada). Después de cada jugada tuya, una línea en lenguaje simple. Nivel de detalle ajustable. |

Progreso guardado: qué temas fallas más, y el entrenador propone qué practicar.

---

## 7. Revisión de partida

### Cómo lo hacen los grandes
**Lichess** (código abierto):
- De centipeones a probabilidad de ganar: `Win% = 50 + 50 × (2 / (1 + e^(−0,00368208 × cp)) − 1)` [C]: https://raw.githubusercontent.com/lichess-org/scalachess/master/core/src/main/scala/eval.scala
- Precisión de una jugada: `103,1668 × e^(−0,04354 × caída de Win%) − 3,1669`, limitada a 0–100 [C]: https://raw.githubusercontent.com/lichess-org/lila/master/modules/analyse/src/main/AccuracyPercent.scala
- Precisión de la partida: promedio entre una media ponderada por «volatilidad» (las jugadas en momentos tensos pesan más) y una media armónica (castiga los errores graves) [C, mismo archivo].
- Imprecisión / error / error grave: caída de 0,1 / 0,2 / 0,3 en «winning chances» (escala −1 a 1); reglas aparte para mates perdidos [C]: https://raw.githubusercontent.com/lichess-org/lila/master/modules/tree/src/main/Advice.scala

**Chess.com** [C]: https://support.chess.com/en/articles/8572705-how-are-moves-classified-what-is-a-blunder-or-brilliant
- Usa «puntos esperados» (0 a 1). Pérdida: Mejor 0 · Excelente ≤ 0,02 · Buena ≤ 0,05 · Imprecisión ≤ 0,10 · Error ≤ 0,20 · Error grave > 0,20.
- **Brillante**: buen sacrificio de pieza que es la mejor o casi la mejor jugada, sin quedar mal y sin estar ya ganando de sobra.
- **Gran jugada**: crítica para el resultado (la única buena, o la que salva la partida).
- **Oportunidad perdida**: no castigar el error del rival.
- Su fórmula exacta de precisión (CAPS2) no es pública.

**Código abierto que lo replica**: Chesskit (AGPL) tiene reglas concretas para brillante y gran jugada [C]: https://raw.githubusercontent.com/GuillaumeSD/Chesskit/main/src/lib/engine/helpers/moveClassification.ts. Sirve como referencia de comportamiento; **no se copia código** (es AGPL), se reescribe desde la descripción.

### Nuestro diseño
1. **Análisis**: Stockfish recorre la partida con MultiPV 3 y un número fijo de nodos por jugada (resultado repetible, no depende de la velocidad del PC). Modo rápido y modo profundo. Se guarda en caché por posición.
2. **Clasificación** por jugada, en este orden:
   - **Libro**: la posición está en la base de aperturas.
   - **Forzada**: solo había una legal.
   - **Brillante**: sacrifica material (medido siguiendo la línea del motor) + pierde ≤ 2 % de Win% frente a la mejor + no estaba ya ganado (< 97 %) ni queda peor.
   - **Gran jugada**: única jugada que mantiene el resultado (la segunda mejor pierde > 10 %) y no es una recaptura obvia.
   - **Mejor**: coincide con la primera del motor. Luego Excelente / Buena / Imprecisión / Error / Error grave con los cortes de chess.com sobre la caída de Win%.
   - **Oportunidad perdida**: el rival acababa de fallar y había una jugada que ganaba > 10 % que no se jugó.
3. **Precisión** por jugador: fórmula de lichess tal cual. También por fase (apertura, medio juego, final).
4. **Momentos clave**: los 3–5 mayores cambios de Win%, más el primer momento en que la partida se decidió.
5. **El porqué, sin inventar**. Tres capas:
   - **Hechos** (deterministas, del motor): evaluación antes y después, mejor jugada, línea principal, línea de refutación, material al final de cada línea, mate en N.
   - **Motivos** detectados sobre esas líneas: pieza colgada, horquilla, clavada, enfilada, ataque descubierto, desviación, jaque doble, mate del pasillo, peón pasado, pieza atrapada, defensor capturado. (La lista sale de los temas que etiqueta lichess en sus puzzles; su código es referencia, no se copia.)
   - **Texto** con plantillas en español: «Con Cxe5 perdiste la dama: después de …Axe5, tu alfil de g2 queda clavado y no puedes recapturar. Era mejor Tfe1, que defendía e5.»
   - Opcional: un LLM redacta más natural, pero **solo recibe los hechos** y un validador comprueba que cada jugada y casilla que nombre exista en ellos; si no, se muestra la plantilla.
6. Gráfica de evaluación, flechas de la mejor jugada, botón «muéstrame» que reproduce la línea, y «reintentar» para jugar tú la corrección.

Pendiente de medir en tu PC: cuánto tarda una partida de 40 jugadas en cada modo.

---

## 8. Voz (ElevenLabs)

### Tu cuenta hoy (leído de la API con tu clave, sin gastar créditos)
- Plan **Creator**, **131.000 créditos al mes**, usados **30.841**; se reinicia el **1 ene 2027**.
- Modelos y costo por carácter: `eleven_v4` ×1 · `eleven_v4_turbo` ×0,5 · `eleven_v3` ×1 · `eleven_v3_conversational` ×0,5 · `eleven_multilingual_v2` ×1 · `eleven_flash_v2_5` ×0,5. Todos hablan español.
- Al agotar créditos el servicio se **pausa**; no hay cobros sorpresa si no activas recargas [C]: https://elevenlabs.io/docs/overview/administration/pay-as-you-go.md
- Se puede poner **tope de créditos por clave** [C]: https://elevenlabs.io/docs/overview/administration/workspaces/api-keys.md

### Propuesta
| Tema | Decisión |
|---|---|
| **Tope mensual** | **30.000 créditos** (23 % del plan). Con modelos ×0,5 son ~60.000 caracteres, cerca de una hora de voz nueva al mes. Lo repetido sale de la caché y no gasta. |
| Tope diario | 2.000 créditos. Avisos al 50, 80 y 100 %. Al llegar al tope: voz local o solo texto, sin interrumpir la partida. |
| Doble seguro | El programa lleva su propia cuenta **y** se recomienda una clave aparte para el ajedrez con tope en el panel (ese paso es tuyo: yo no toco claves). |
| Caché | En disco, por huella de texto + voz + modelo + ajustes. Frases fijas («jaque», «buena jugada», saludos, nombres de aperturas) se generan una sola vez con el modelo de más calidad. |
| En vivo | `eleven_flash_v2_5` o `eleven_v4_turbo` (latencia ~100 ms [C]: https://elevenlabs.io/docs/overview/models), en streaming PCM hacia Godot. |
| **Tu voz clonada** | **Bloqueada en todo el programa salvo en «Bot Juan»**, y ahí solo cuando tú actives el interruptor «mi voz está verificada» (sección 14-C). Los tres ids van en una lista vigilada, con una prueba que falla si otro personaje los usa. |
| Voces | Nuevas, diseñadas para esto (como hiciste con las «NR» y «VZ»): una entrenadora y una por personalidad de bot. Mientras tanto, voces predeterminadas. |
| Conversar | Pulsar para hablar → transcripción → respuesta de un LLM que solo ve los hechos de la partida → voz. Armado a mano, no con «Agents» (0,08 USD/min [C]: https://elevenlabs.io/pricing/api), para controlar el gasto. |
| Sin internet | Piper o Kokoro, que ya están en las herramientas de vector-zero. Peor calidad, pero funciona. |

Dos avisos:
- **Conversar con el bot necesita un LLM**, y eso es otra clave y otro gasto aparte de ElevenLabs. Ver «Qué necesito de ti».
- Sin verificar todavía: si la transcripción en tiempo real descuenta de los mismos créditos, y los términos sobre guardar audio en caché para uso personal.

---

## 9. Antes de empezar

### Arquitectura
```
src/
  nucleo/      reglas puras, sin nodos: tablero, generador de jugadas, FEN, PGN, SAN, relojes, Chess960
  motor/       cliente UCI (proceso aparte, hilo de lectura), cola de análisis, caché
  bots/        niveles, personalidades, libros de aperturas, tiempo humano
  revision/    win%, clasificación, precisión, momentos clave, detectores de motivos, plantillas
  aprender/    aperturas, puzzles, finales, lecciones, progreso
  voz/         ElevenLabs, caché, presupuesto, respaldo local, lista negra de voces
  ui/          tablero, piezas, animaciones, temas, pantallas
  autoload/    Ajustes, Guardado, Eventos, Sonido
datos/         aperturas, puzzles, temas
motores/       stockfish/, lc0/ … cada uno con su LICENCIA y su fuente
tests/  tools/  docs/  i18n/
```
Regla de oro: `nucleo/` no sabe nada de pantalla ni de motores, así se prueba en headless en segundos.

### Guardado
- Cada partida en **PGN estándar** (con reloj `[%clk]` y evaluación `[%eval]` como lichess), en `Documentos/Ajedrez/partidas/`. Autoguardado tras cada jugada; se retoma si se cierra el programa.
- Importar PGN de chess.com y lichess para revisarlas aquí.
- Ajustes y progreso en `user://` (JSON con versión, para poder migrar).

### Pruebas
| Qué | Cómo |
|---|---|
| Reglas | **Perft** en las 6 posiciones estándar (inicial: 20, 400, 8.902, 197.281, 4.865.609; Kiwipete: 48, 2.039, 97.862, 4.085.603…) [C]: https://www.chessprogramming.org/Perft_Results. Profundidad baja en cada check; profunda en una pasada larga. |
| Reglas, segunda red | Comparar contra Stockfish (`go perft`) en miles de posiciones al azar, incluidas Chess960. |
| Tablas y finales de partida | Casos de mesa: repetición, 50/75 jugadas, material insuficiente, ahogado, enroques raros, al paso, promociones. |
| PGN/FEN/SAN | Ida y vuelta con partidas reales. |
| Relojes | Con tiempo simulado: Fischer, Bronstein, retraso, caída de bandera, pausa. |
| Revisión | Partidas «doradas» con resultado esperado fijo (nodos fijos = mismo resultado siempre). Las fórmulas se comparan con valores calculados a mano. |
| Explicaciones | El validador: ninguna frase puede nombrar una jugada que no esté en los hechos. |
| Voz | Sin red: el presupuesto corta, la caché acierta, la lista negra bloquea. |
| Visual | Capturas automáticas por pantalla en cada fase, como en tus otros juegos. |

### Accesibilidad
Jugar solo con teclado (escribir «e4» o moverse con flechas), lectura de jugadas en voz, piezas y coordenadas grandes, temas de alto contraste, marcas que no dependan solo del color, reducir movimiento, volúmenes separados, todo el texto por `tr()` en español e inglés.

### Rendimiento
Motor en proceso aparte y lectura en hilo: la pantalla nunca espera. Hilos y memoria del motor ajustables (por defecto, la mitad de los núcleos). El análisis se pausa mientras piensas en bullet. Proceso del motor cerrado siempre al salir (si no, queda huérfano [C]).

### Instalador y actualizaciones
- **Inno Setup 7** [C]: https://jrsoftware.org/isinfo.php (gratis para uso no comercial; si vendes, pide licencia).
- Actualizador propio: mira un JSON de versión, descarga el instalador nuevo y lo lanza. Apagado hasta que decidas publicar.
- **Sin firma**, Windows muestra «Windows protegió su PC». Firmar cuesta ~10 USD/mes con Artifact Signing de Microsoft [C]: https://learn.microsoft.com/en-us/azure/artifact-signing/faq — falta ver si acepta personas de Colombia. Solo importa si lo vas a repartir.

---

## 10. Fases (orden que pidió Juan)

Cada fase: traspaso en `mente-maestra/traspasos`, pruebas en verde, capturas, revisión de otra familia y commit local. Nada de push. **Una fase no se cierra hasta que esté pulida**: sin errores conocidos, sin pantallas a medias, con sus ajustes y sus textos.

| Fase | Qué queda funcionando | Lo difícil (Fable) | Lo mecánico (se delega) |
|---|---|---|---|
| **0. Cimientos** | Proyecto, check.sh, motor de reglas con perft en verde, FEN/SAN/PGN, relojes | Núcleo y generador de jugadas | Casos de prueba |
| **1. MVP jugable y precioso** | Tablero con arrastre y clic; animaciones con peso (pieza que se quiebra, alma en humo, rey que cae, cámara lenta en el mate); sonidos por material y pieza; contra Stockfish por niveles; **contra tu hermano en el mismo PC con giro automático**; reloj con incremento; guardar PGN; **revisión básica** (gráfica, clasificación, precisión); modo sobrio | Cliente UCI, dirección de arte, fórmulas de revisión | Menús, ajustes, sonidos, capturas |
| **2. Aprender** | Aperturas con nombre e idea; entrenador de aperturas con **repaso espaciado**; puzzles, **puzzle del día**, rachas y logros; «tus errores» como puzzles; finales con Syzygy; lecciones; botón **«¿por qué?»** por texto | Entrenador, repaso espaciado, detectores | Importadores, pantallas |
| **3. Revisión completa con voz** | Brillante/gran jugada/oportunidad perdida; momentos clave con explicación; **narrador** estilo comentarista; «¿por qué?» por voz; **rejugar desde aquí**; **exportar el mejor momento** como GIF o video; tarjeta de la partida | Motor de explicaciones, conversación anclada a hechos | Cliente de voz, exportador |
| **4. Rivales, mi nivel y campaña** | Escalera de bots ficticios con nombre, estilo, voz y frases; Maia + Lc0; **Glicko-2**, partidas de ubicación, rivales recomendados; **mapa de campaña** con desbloqueos; ambiente que reacciona | Personalidades, calibración | Empaquetar motores, libros, arte del mapa |
| **5. Bot Juan** | Perfil sacado de tus partidas, libro de aperturas propio, voz de reemplazo y la tuya tras verificarla | Modelo de estilo | Importador de PGN |
| **6. Más modos y vista 3D** | **Mano y cerebro**, Chess960, ventajas, Armagedón, Bronstein y retraso; tablero 3D opcional con las mismas animaciones | Chess960, cámara y luz 3D | Menús, modelos |
| **7. Entrega** | Instalador, licencias y fuentes de motores, actualizador, firma si publicas | Auditoría de licencias | Empaquetado |

Sobre tu duda del punto 7 de mis preguntas: era solo el orden. Con tu prioridad queda resuelto: el MVP ya sale bonito **y** con revisión básica; la revisión completa llega justo después de Aprender.

### Reparto real hoy (ESTADO.md, 9 dic 3:12 p. m.)
Codex está agotado hasta el 10 dic 5:38 a. m. y Antigravity tiene 7 %; Claude, 57 %. La Fase 0 es justo lo que le toca a Fable (el núcleo), así que arranca ya. Desde mañana Codex entra para lo mecánico y como revisor de otra familia. Cada traspaso va con «EJECUTOR: según la nivelación».

---

## 11. Riesgos

| Riesgo | Qué tan grave | Qué se hace |
|---|---|---|
| El alcance es enorme (9 fases) | Alto | MVP primero; cada fase deja algo usable; se puede parar en cualquiera |
| Motor de reglas propio con errores sutiles | Alto | Perft + comparación masiva contra Stockfish antes de construir encima |
| GDScript lento para perft profundo | Medio | Perft profundo solo en pasada larga; el juego no lo necesita (Stockfish hace el cálculo pesado) |
| Explicaciones que suenan bien pero son falsas | Alto | Hechos primero + validador; el LLM nunca ve el tablero «libre» |
| «Brillante» mal calibrado (demasiadas o ninguna) | Medio | Partidas doradas y ajuste de umbrales con partidas famosas |
| Bots que no se sienten humanos | Medio | Maia en Fase 5; en el MVP se avisa que son niveles de Stockfish |
| Maia-3 exige Python + PyTorch | Medio | Es una prueba, no una promesa; Maia-1 cubre 1100–1900 |
| Gasto de voz compartido con otros proyectos | Medio | Tope propio + clave aparte + caché + respaldo local |
| Licencias al distribuir | Medio | Lista cerrada de recursos permitidos, CREDITS.md, fuentes de motores incluidas |
| Proceso de Stockfish huérfano o colgado | Bajo | Vigilante, reinicio automático, cierre al salir, prueba dedicada |
| Poco cupo de las otras IA esta semana | Medio | Empezar por lo que necesita a Fable (núcleo); lo mecánico espera a Codex |

---

## 12. Qué necesito de ti

Ya respondiste lo principal (sí al plan, es Pawned Souls, por ahora es solo para ti pero quizá se publique, tope de voz aprobado, nombre a mi criterio). Queda:

1. **Clave de un LLM** para «¿por qué?» conversado y para el narrador en vivo (Fase 3). Sin ella todo funciona con plantillas, pero no conversa.
2. **Una clave de ElevenLabs solo para Octava** con tope de 30.000 créditos, cuando llegue la Fase 3.
3. **Avisarme cuando tu voz profesional quede verificada** (Fase 5). Hasta entonces Bot Juan usa una voz de reemplazo.
4. **Tus partidas**: si tienes cuenta en lichess o chess.com, exporta tus PGN; con ellas la prueba de nivel y Bot Juan arrancan mejor.
5. Probar el MVP cuando esté y decirme qué se siente raro.

Como quizá lo publiques, **todo se construye como si se fuera a publicar**: solo recursos con licencia que lo permita, y nada de piezas «solo uso personal».

---

## 13. Lo que no quedó comprobado

Para que no se dé por cierto sin mirar:
- Capturas y tráiler de Pawned Souls (el artículo no los describe; la ficha de Steam no se abrió) y su versión en itch.io.
- Rango de Elo y velocidad en CPU de Maia-3 (su anuncio dio error 403).
- Licencia de las redes NNUE de Stockfish; sección 6 de la GPLv3.
- Categorías de tiempo de lichess, reglas FIDE de tablas, definiciones exactas de Bronstein y retraso (las conozco, pero no se leyeron hoy en la fuente).
- Licencia de los archivos de datos de Syzygy; límites de la tabla en línea de lichess.
- Kenney y otras fuentes CC0 de sonido; el set «staunton» aparece en la lista de lila dos veces con datos distintos: se revisa archivo por archivo antes de incluirlo.
- Duraciones exactas de las animaciones de chess.com; fórmula CAPS2 (no es pública).
- Si la transcripción de ElevenLabs gasta de los mismos créditos; países admitidos en la firma de Microsoft.
- Las características de tu PC (la consulta se colgó): se mide al empezar la Fase 3.

Este plan no pasó por revisión de otra familia: Codex está agotado y Antigravity casi. Se puede hacer mañana con `ia revisa`.

---

## 14. Añadidos de Juan (9 dic 2026)

### A. Nada genérico: qué entra, qué cambia y qué descarté

| Idea | Veredicto | Cómo queda |
|---|---|---|
| Pieza que se quiebra como mármol o porcelana, o «se le va el alma» | **Entra, Fase 1** | Cada juego de piezas declara su material; el material decide cómo muere la pieza (madera: astillas; mármol: fragmentos; porcelana: añicos finos; ébano «oscuro»: el alma sale en humo). En 2D los fragmentos son trozos reales de la imagen de la pieza, así que se rompe *esa* pieza. |
| Cámara lenta en el mate, rey que cae de lado | **Entra, Fase 1** | ~1,2 s, se salta con un clic. Al rendirse o perder por tiempo el rey también cae. |
| Sonido por material y por pieza; especial para dama y enroque | **Entra, Fase 1** | Un peón suena ligero y una torre pesada. Capturar la dama tiene su propio golpe; el enroque suena a dos piezas. |
| Ambiente que reacciona (música, luz, latido, tablero que respira) | **Entra con una condición** | Ver «Ojo con las pistas» abajo. Latido con poco tiempo y respiración: Fase 1. Música por capas y luz: Fase 4. |
| Modo sobrio | **Entra, Fase 1** | Un solo interruptor: sin partículas, sin cámara lenta, sin ambiente. Además cada cosa se baja por separado. |
| Narrador estilo comentarista | **Entra, Fase 3** | Habla solo en momentos clave (apertura reconocida, sacrificio, error grave, final). Máximo una intervención cada varias jugadas. |
| Escalera de rivales ficticios | **Entra, Fase 4** | Unos 12, del principiante al maestro. Cada uno: nombre, retrato, estilo (agresivo, posicional, celadas, defensivo), aperturas favoritas, manejo del tiempo, voz y frases. **Ninguno imita a una persona real**, ni de nombre, ni de cara, ni de voz. |
| Campaña o mapa con desbloqueos | **Entra, Fase 4** | Ganarle a un rival abre su tablero, sus piezas o sus sonidos. Todo lo desbloqueable es estético; nada que dé ventaja. |
| Entrenador de aperturas con repaso espaciado, puzzle del día, rachas, logros | **Entra, Fase 2** | Repaso tipo tarjetas: te pregunta tus líneas justo antes de que se te olviden. |
| Botón «¿por qué?» | **Entra**: texto en Fase 2, voz en Fase 3 | En partidas con clasificación responde sin revelar la mejor jugada (o cuenta como pista y lo dice antes). |
| Gráfica, momentos clave, «rejugar desde aquí» | **Entra**: gráfica en Fase 1, lo demás en Fase 3 | |
| Exportar el mejor momento como GIF o video | **Entra, Fase 3** | Se graban los cuadros dentro del programa. GIF con codificador propio; video MP4 solo si se puede sin meter dependencias con licencia difícil (se verifica entonces). |
| Con tu hermano: giro automático, reloj, mano y cerebro | **Giro y reloj en Fase 1**; mano y cerebro en Fase 6 | Mano y cerebro en un PC: uno dice la pieza («caballo») y el otro elige cuál y adónde; el programa solo deja mover ese tipo de pieza. También vale tú + bot como «cerebro». |
| Vista 3D | **Opcional, Fase 6** | El tablero se dibuja por una capa separada de las reglas, así que la vista 3D se añade sin tocar nada más. En 3D la pieza se rompe de verdad en trozos. |

**Ideas mías que sí mejoran el juego**
- **«Tus errores» como puzzles.** Cada error grave de tus partidas se guarda y vuelve como puzzle con repaso espaciado. Es lo que más rápido sube el nivel, porque entrenas justo lo que fallas.
- **Rivales con memoria.** Cada bot recuerda cómo le fue contigo: «La última vez me sorprendiste con la Siciliana; hoy vengo preparado», y de verdad cambia de apertura.
- **Tarjeta de la partida.** Al terminar queda una tarjeta con la apertura, la precisión, el momento clave y la «pieza héroe». Se guardan en un álbum; es lo que se exporta junto al GIF.
- **Sala que acompaña.** La luz del tablero sigue la hora real (tarde cálida, noche con lámpara). Barato y da mucha vida.
- **Rival que piensa a la vista.** El retrato del bot reacciona: se inclina cuando calcula, se tensa cuando va perdiendo. Sin voz, sin gastar créditos.

**Descartadas, y por qué**
- Poderes, cartas o reglas nuevas: deja de ser ajedrez clásico.
- Combate animado en cada captura: cansa a la décima vez. Queda la pieza que se rompe, que dura menos de medio segundo.
- Monedas, tienda o cofres: los desbloqueos se ganan jugando y ya.
- Narrador que habla en cada jugada: molesta y quema créditos.

**Ojo con las pistas (importante).** Si la música sube cuando la evaluación cambia mucho, el programa te está avisando de que hay una táctica: es una pista escondida y tu Elo dejaría de ser real. Por eso:
- En partidas **con clasificación**, el ambiente y el narrador solo reaccionan a lo que cualquiera ve en el tablero: capturas, jaques, rey expuesto, material, tiempo.
- En partidas **amistosas, de práctica y en la revisión**, reaccionan también a la evaluación del motor.

### B. Clasificación y mi nivel

**Cómo se calcula**
- **Glicko-2**: además del número guarda cuánta duda tiene (el margen). Se muestra así: **1450 ± 120**. Con pocas partidas el margen es grande y el número se mueve rápido; con muchas se asienta. Si pasas semanas sin jugar, el margen vuelve a crecer.
- **Prueba de nivel**: 5 partidas de ubicación contra bots calibrados, donde cada rival se elige según cómo te fue en la anterior, más ~20 puzzles. Los puzzles solo ayudan a elegir el primer rival; **no entran al Elo**, porque el nivel de puzzles y el de partida son cosas distintas. Se guarda aparte un «nivel de táctica».
- Después, cada partida con clasificación lo ajusta. Deshacer jugadas o pedir pistas la vuelve amistosa.
- Un Elo por ritmo (blitz, rápida, clásica), como en lichess.

**Rivales recomendados**: uno a tu nivel (victoria esperada ~50 %) y uno entre +100 y +150 (victoria esperada ~35 %), que es donde más se aprende sin frustrarse.

**Cómo se calibran los bots**
1. **Anclas**: las redes de Maia se entrenaron con partidas de jugadores de lichess de cada nivel (1100, 1200… 1900). Son el puente con el Elo de lichess.
2. **Torneos automáticos**: todos los bots juegan miles de partidas entre sí de noche; de los resultados sale el Elo de cada uno en la misma escala que las anclas.
3. **Corrección**: una red de Maia suele jugar por encima de su etiqueta, porque predice la jugada típica y no tiene días malos. Se corrige con el Elo real de las cuentas públicas de Maia en lichess, si se pueden consultar.
4. Tus partidas contra esos bots te ponen en esa misma escala.

**Cuánto confiar en el número**
- Sirve muy bien para **ver si mejoras** y para **elegir rival**.
- Como equivalente a lichess, espera un error de unos **±150 a 200 puntos** aunque el margen mostrado sea menor: jugar contra bots no es igual que contra personas (no se ponen nerviosos, no caen en las mismas trampas).
- **Chess.com usa otra escala**: sus números suelen ser más bajos que los de lichess para el mismo jugador. La app mostrará «escala lichess» y, como referencia aproximada, el equivalente en chess.com.
- Hasta que los torneos de calibración se hayan corrido (Fase 4), los bots se llaman «nivel 1 a 10» y tu Elo sale marcado como **provisional**.
- Sin verificar todavía: el Elo real de las cuentas de Maia y la diferencia media entre lichess y chess.com. Se buscan en la Fase 4 antes de mostrar equivalencias.

### C. Bot Juan

**Cómo juega como tú**
- **Aperturas**: un libro hecho con tus partidas (las de la app y los PGN que importes); elige cada línea con la frecuencia con que tú la juegas.
- **Estilo**: la revisión ya mide cada partida tuya. De ahí sale un perfil: cuánto cambias piezas, cuánto atacas al rey, qué tan rápido juegas, en qué fase fallas más y qué tácticas se te escapan.
- **Jugadas**: una red humana (Maia a tu Elo o un poco más) propone varias jugadas naturales, y el perfil escoge entre ellas la más «tuya». Así se equivoca como tú, no como una máquina.
- **Nivel**: el tuyo, o +100 para que te exija.
- **Honestidad**: con menos de ~30 partidas tuyas, Bot Juan es solo «un bot de tu nivel con tus aperturas». El parecido crece con cada partida; la app muestra cuántas lleva y qué tan fiable es el perfil.

**Voz**
- Hoy tu clon profesional tiene la verificación pendiente. Todo queda listo con una **voz de reemplazo**.
- Tu voz se activa con un interruptor que **solo tú** enciendes en Ajustes («mi voz está verificada»). Yo no la activo ni la pruebo antes.
- Es el **único** personaje que puede usarla; una prueba automática falla si cualquier otro lo intenta.
- Sus frases fijas se generan una vez y quedan en caché, así que hablar no gasta créditos cada vez.

**Otras personas contra Bot Juan**: sí, en tu PC, como un rival más de la escalera.

**Si algún día publicas el juego**: Bot Juan y tu voz **no salen en la versión pública** por defecto (son tus partidas y tu voz). Si los quisieras incluir, sería decisión tuya aparte, con el audio ya generado y sin tu clave.
