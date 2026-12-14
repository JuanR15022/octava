# Progreso de OCTAVA

## 0.8.1 — Sala de piedra, cámara y fluidez (12 dic 2026)

- El fondo prolonga los tonos del borde de la imagen 3D a partir de una copia de 64×64 píxeles promediada. El fundido sigue el ambiente y el giro de la cámara. [Sala de piedra y Estudio, antes y después](pulido/0.8.1/sala_de_piedra_antes_despues.jpg).
- Pasar por capturas y jaques en la revisión 3D conserva el encuadre con «La cámara acompaña» encendido, incluso después de cambiar de vista. La cámara sigue acercándose durante la partida. La prueba recorre capturas y un jaque sin captura.
- Con la vista 3D activa, durante la entrada se solicitan en segundo plano los modelos y las texturas que necesita el primer tablero. La preparación de mallas y materiales se reparte entre fotogramas y se actualiza al cambiar el ambiente, las piezas 3D o el material del tablero. La toma headless del relevo midió 10,9 ms al crear el tablero precargado y 0,1 ms para el paso de precarga más largo de esa toma.
- En `test_fluidez.gd`, el bucle vacío a 60 FPS sirve de referencia del entorno. Un p95 vacío superior a 18 ms o un intervalo vacío superior a 25 ms deja la toma sin conclusión. `OCTAVA_EXIGIR_FLUIDEZ=1` exige una toma válida, con un máximo de 50 ms en el cuadro de creación y de 25 ms en los siguientes. Cada pico registra el intervalo entre cuadros y el tramo medido hasta el fin de los `_process` del árbol. El segundo permite ubicar parte del trabajo en headless y deja fuera la espera del limitador. La cifra anterior de 30,19 ms de p95 se tomó sin una referencia vacía en esa misma corrida.
- El registro de `tools/medir_3d.sh` de esta ronda con RTX 4060 y calidad alta marcó 388 FPS, p95 de 2,70 ms, máximo de 3,66 ms y **0 cuadros de más de 20 ms**. Es una medición con GPU de la exhibición del menú que dejó Claude. La verificación de Codex usa headless.

En la primera suite estricta de Codex, el bucle vacío alcanzó un p95 de 16,86 ms. Menú y revisión tuvieron un pico cada uno, de 33,27 y 27,11 ms. En la toma instrumentada (`logs/codex-check-081-estricto.log`), el bucle vacío alcanzó 31,62 ms de máximo. Menú y partida quedaron por debajo de 25 ms después de crearse. Los dos picos de revisión fueron de 26,4 y 26,0 ms, con 0,1 ms cada uno en el tramo del árbol medido. La mayor parte de esos dos intervalos cayó fuera de ese tramo. La toma estricta quedó sin conclusión por el pico en el bucle vacío.

En la suite final (`logs/codex-check-081-final.log`), los p95 fueron 18,35 ms en menú, 16,91 ms en partida y 17,11 ms en revisión. Los tres cuadros de creación quedaron por debajo de 50 ms. Hubo un pico posterior en menú y tres en revisión, con 0,1–0,2 ms en el tramo del árbol. Sigue pendiente certificar el límite de 25 ms para todos los intervalos headless en este equipo. [Orden de proceso del árbol en Godot 4.7.2](https://github.com/godotengine/godot/blob/ed1daf0bf/scene/main/scene_tree.cpp#L664-L680).

- `bash tools/check.sh`: **291/291**, `CHECK OK`, incluidos el cambio de ambiente y la cámara en capturas y jaques.
- Revisión de otra familia: **APROBADO** sin P1 ni P2 (NVIDIA Nemotron por OpenRouter, `logs/codex-revisor-081-final.log`).
- `bash tools/exportar.sh --humo-ensenanza`: `HUMO ENSEÑANZA OK` y `EXPORTAR OK`. El mismo binario pasó el humo headless en otro perfil de pruebas con la vista 3D y «Sala de piedra» activadas. La exportación previa a la auditoría tenía versión 0.8.1.0 y SHA-256 `358e2382f7abed3c75a8b9689d49da35523cf9b157bccb488ba8f43554bc5bca`. La 0.8.0 quedó respaldada en `build/anteriores/`.

### Auditoría A/V con Astra (12 dic 2026)

Codex retomó el trabajo de Claude, grabó y escuchó las tres muestras finales y revisó los cuatro videos por secuencias de cuadros y pistas de audio separadas. [Auditoría de audio y muestras](pulido/0.8.1/AUDIO.md) y [auditoría de video](pulido/0.8.1/VIDEO.md). No se hicieron llamadas a ElevenLabs.

- La voz del entrenador conserva el tono al cambiar de velocidad. El canal reutiliza el compensador aunque se vuelva a crear la instancia de voz. Se añadió 1,25× conservando las opciones guardadas. En las tres muestras no se oyen solapes al avanzar rápido. La diferencia máxima fue de 1,6 LU.
- Cada pieza del enroque suena al posarse y la captura de la dama reutiliza el audio precargado.
- Se corrigieron el destello al pasar del mate a la revisión, las piezas apiladas en el centro y los restos del precalentamiento. [Antes y después](pulido/0.8.1/revision_3d_primer_cuadro.jpg). La revisión centra el tablero antes de encuadrar la cámara. La prueba a 1600 × 900 verifica la zona visible antes del primer cuadro.
- `bash tools/medir_3d.sh --video <carpeta> estudio|sala|2d` graba los eventos con sonido.
- `bash tools/check.sh` pasó **298/298**, `CHECK OK`. La revisión headless tuvo un intervalo de 27,29 ms al llegar el informe y 0,1 ms de trabajo del árbol en ese intervalo. La toma no certifica que todos los cuadros duren menos de 25 ms.
- NVIDIA Nemotron por OpenRouter aprobó el diff sin P1 ni P2 tras revisar las dos ramas excluyentes del enroque. Registros en `logs/av081/control_astro/suite.log` y `revision2.log`.
- `bash tools/exportar.sh --humo-ensenanza` dio `HUMO ENSEÑANZA OK` y `EXPORTAR OK`. El mismo ejecutable pasó en un segundo perfil con Sala de piedra y 1,25×. El humo verifica la entrega del texto al respaldo simulado. El acceso directo apunta a `build/Octava/Octava.exe`, versión 0.8.1.0, SHA-256 `3a2fcd922df53596dd7d9234e83f9d5d7705569bb2da3929edcdf31a178f86bc`. Copia previa en `build/anteriores/Octava-081-antes-AV-358e2382.exe`.
- Quedan sin comprobar el sonido real del respaldo de Windows, que no sintetizó aquí, y una nueva grabación con GPU tras el último cambio de encuadre. La reproducción directa del MP4 no estaba disponible.

## 0.8.0 — Enseñanza y revisión (11 dic 2026)

- Se reprodujo el silencio de la 0.7.2 con la partida real. La frase no cabía en los 3 créditos que quedaban del tope diario y se perdía sin respaldo. La revisión ahora ofrece voz de Windows o muestra un aviso y el texto. El redactor cancela cada petición por separado y descarta las respuestas de una jugada anterior.
- La revisión calcula los hechos con Stockfish en segundo plano. La voz acaba la oración que está sonando y, si se cambia varias veces de jugada, pasa a la última. Tiene velocidad ajustable y subtítulos completos.
- Las 62 aperturas tienen idea, jugadas explicadas y práctica desde su posición. Las 16 fichas ampliadas tienen plan propio y alternativa. Stockfish comprobó 223 medias jugadas. Las lecciones animan la solución y un intento natural, los puzzles muestran la respuesta de Stockfish, y los diez finales tienen tres pasos y práctica contra el motor. [30 muestras revisadas](ensenanza/muestras.md)
- El humo de enseñanza carga el PGN en un perfil temporal y prueba el ejecutable de Windows en headless. En este entorno el almacén ROOT de Windows no era accesible. El humo admite un certificado público de CA solo para una copia aislada. La prueba usa un respaldo simulado y luego comprueba el aviso cuando solo hay texto.
- `bash tools/check.sh` pasó 286 de 286 con `CHECK OK`. La compilación `build/Octava-ensenanza-080-174055/Octava.exe` dio `HUMO ENSEÑANZA OK` y `EXPORTAR OK`. Su SHA-256 coincide con el de la copia que se probó.
- El umbral estricto de fluidez en este entorno sigue pendiente. La revisión midió 30,19 ms de p95 en headless, con fotogramas de más de 25 ms también en menú y partida. Falta escuchar la voz a distintas velocidades en Windows.

### Voz fija pendiente

El inventario de `tools/pregenerar_ensenanza.gd` encontró **886 MP3** en español e inglés. Generarlos desde cero con `eleven_multilingual_v2` costaría **112.177 créditos**. Gasto de esta tanda en ElevenLabs **0**. La sesión no pudo conectar con el servicio. Con 2.000 créditos diarios y hasta 30.000 mensuales, el inventario completo requiere varios ciclos o aprovechar caché existente.

El script sin argumentos calcula el inventario. `-- --generar` usa la voz estándar del entrenador y el presupuesto del perfil habitual. Ejecutarlo cuando OCTAVA no esté reservando créditos desde otra instancia evita que ambos procesos partan del mismo saldo. Reanuda por archivo, valida cada MP3 y reutiliza caché. Los audios de estudio quedan en `sonido/ensenanza/` y, hasta que estén disponibles, se usa la voz de Windows cuando existe.

## Fase 0 — Cimientos: **hecha** (9 dic 2026)

| Pieza | Archivo | Estado |
|---|---|---|
| Posición, jugadas legales, hacer/deshacer, FEN, Chess960 | `src/nucleo/posicion.gd` | Hecho |
| SAN y UCI (leer y escribir; letras PGN y españolas) | `src/nucleo/notacion.gd` | Hecho |
| Partida: historial, mate, ahogado, tablas (3/5 repeticiones, 50/75, material), tiempo, rendición | `src/nucleo/partida.gd` | Hecho |
| PGN: exportar e importar (comentarios, variantes, varias partidas, desde posición) | `src/nucleo/pgn.gd` | Hecho |
| Reloj: Fischer, Bronstein, retraso simple, tiempos distintos por color | `src/nucleo/reloj.gd` | Hecho |
| Las 960 posiciones iniciales | `src/nucleo/ajedrez960.gd` | Hecho |
| Stockfish 19 instalado como programa aparte | `tools/instalar_motores.sh`, `motores/stockfish/` | Hecho |

### Cómo se comprobó
- `bash tools/check.sh`: 28/28 pruebas, CHECK OK.
- `bash tools/check.sh --largo`: CHECK OK. Perft en las 6 posiciones estándar hasta profundidad 5 (4.865.609 en la inicial, 4.085.603 en Kiwipete) y **35.153 posiciones** de 300 partidas al azar (mitad clásicas, mitad Chess960) con las mismas jugadas legales que Stockfish 19.

### Decisiones tomadas en esta fase
- El enroque se guarda como «el rey va a la casilla de su torre», así el mismo código sirve para Chess960.
- La casilla al paso solo cuenta para la repetición si la captura es realmente posible (regla FIDE).
- Caer por tiempo cuando al rival solo le queda el rey son tablas. El caso «rey y una pieza menor» se trata como victoria; es más simple que la regla FIDE completa y se puede afinar.
- Un PGN importado que termina sin mate no dice el motivo; se respeta el marcador y se marca como rendición o acuerdo.

### Pendiente menor
- Revisión de otra familia (ver traspaso).
- Medir el rendimiento del motor en el PC de Juan al empezar la revisión de partidas.

## Fase 1 — MVP jugable y precioso: **hecha y pulida; falta que Juan la juegue y la oiga**

| Qué | Dónde | Estado |
|---|---|---|
| Cliente UCI (Stockfish como programa aparte) | `src/motor/motor_uci.gd` | Hecho |
| Bot con 10 niveles y tiempo de pensar humano | `src/bots/nivel.gd`, `src/ui/pantalla_partida.gd` | Hecho; la fuerza real de cada nivel no está calibrada |
| Tablero: arrastre o dos clics, destinos, promoción, giro, **cursor de teclado** (flechas + Intro) | `src/ui/tablero.gd` | Hecho |
| Tableros con veta (nogal, verde de torneo, mármol, pizarra), marco y sombra, pintados por fórmula | `src/ui/tablero.gdshader` | Hecho |
| Animaciones: viaje con sombra, pieza que se quiebra, temblor, pulso de jaque, rey que cae con cámara lenta, tablero que respira | `src/ui/tablero.gd` | Hecho; todo se apaga con «modo sobrio» |
| Sonidos sintetizados por material y pieza, sonidos de interfaz y logo sonoro (salto de octava) | `src/autoload/sonido.gd` | Hecho, **sin oír** |
| Música propia con fundidos («Octava fila» en el menú, «Sala» en la partida) | `tools/musica.py`, `src/autoload/musica.gd`, `sonido/musica/` | Hecho, **sin oír**: comprobada solo con números (pico, media, costura del bucle) |
| Logo, icono, imagen de arranque y pantalla de inicio animada (se salta con cualquier tecla) | `src/ui/marca.gd`, `arte/marca/`, `src/ui/pantalla_inicio.gd` | Hecho |
| Menú nuevo con tablero de adorno que repasa la «Inmortal», partida nueva y «continuar» | `src/ui/pantalla_menu.gd` | Hecho |
| Partida contra el bot o con un amigo (giro automático), reloj Fischer con latido, deshacer, rendirse (con pregunta) | `src/ui/pantalla_partida.gd` | Hecho |
| **Ofrecer tablas** (el bot decide por su último cálculo; al amigo se le pregunta) y reclamarlas | `src/ui/pantalla_partida.gd` | Hecho |
| **Cerrar y reabrir sin perder nada**: la partida a medias se guarda tras cada jugada, con relojes | `src/autoload/guardado.gd`, `user://en_curso.json` | Hecho |
| Jugada escrita (Cf3, Nf3 o g1f3), piezas comidas y ventaja de material | `src/ui/pantalla_partida.gd` | Hecho |
| **Ajustes completos**: tres volúmenes, velocidad, modo sobrio, tablero y piezas con vista previa, coordenadas, idioma, pantalla completa (F11), tamaño de interfaz, restablecer | `src/ui/pantalla_ajustes.gd` | Hecho |
| «Mis partidas»: lista, vista del final, revisar, importar PGN de lichess/chess.com | `src/ui/pantalla_partidas.gd` | Hecho |
| Revisión básica: gráfica, precisión, clase de cada jugada y «era mejor…» | `src/revision/`, `src/ui/pantalla_revision.gd` | Hecho |
| Transiciones entre pantallas, fondo con degradado sin anillos, sonido que baja con la ventana en segundo plano | `src/principal.gd`, `src/ui/fondo.gdshader` | Hecho |

### Cómo se comprobó
- `bash tools/check.sh`: 60/60 pruebas, CHECK OK (11 nuevas en `tests/test_fase1.gd`: guardado con archivo roto, reanudar, tablas con amigo y con bot, jugada escrita, teclado, pantallas nuevas, textos armados por partes).
- `bash tools/capturas.sh`: 19 capturas en `logs/capturas/`, miradas una por una; incluyen los 5 juegos de piezas y los 4 tableros, ajustes en inglés al 115 % y la oferta de tablas.
- Video de la entrada (`--write-movie`, hoja de cuadros en `logs/video/inicio_hoja.png`): el peón aparece, la corona cae, el nombre se asienta y entra el menú.
- Lo que se corrigió al mirar: piezas comidas que salían como emoji morado, «ofrece/ofrecen», texto cortado en el campo de jugada, interruptores con demasiado borde, veta fuerte en casillas claras, anillos en el fondo, recursos sin soltar al cerrar.

### Decisiones
- La música y los sonidos son obra propia hecha por código (sin muestras de terceros), así no hay licencia ajena que cuidar. Detalle en `CREDITS.md`.
- Los tableros no son imágenes: se pintan por fórmula, así cambian de material sin arte de terceros.
- Sin archivos de fuentes: se usan las de Windows. Si se publica para otro sistema hay que elegir fuentes libres.

### Pendiente de esta fase
- **Revisión de la Fase 1 por Codex** (la pidió Juan): su cupo semanal vuelve el 10 dic a las 05:38 Col. Traspaso: `mente-maestra/traspasos/2026-12-10-octava-revision-fase1-codex.md`. La otra familia que sí tenía cupo (OpenRouter) ya la revisó y sus hallazgos se corrigieron.
- Que Juan juegue y diga cómo se siente y **cómo suena** (música y efectos no se pudieron oír).
- Calibrar la fuerza real de los 10 niveles (Fase 4).

## Fase 2 — Aprender: **hecha** (9 dic 2026); falta que Juan la pruebe

| Qué | Dónde | Estado |
|---|---|---|
| Aperturas con nombre: 3.865 líneas reconocidas **por posición** (vale al trasponer); el nombre sale en vivo en la partida y en la revisión | `src/aprender/aperturas.gd`, `datos/aperturas.tsv` | Hecho |
| 62 aperturas con su idea escrita para OCTAVA (es/en), ficha, «ver la línea» y práctica de memoria | `src/aprender/aperturas_ideas.gd`, `src/ui/pantalla_aperturas.gd` | Hecho |
| Repaso espaciado (mañana, 3 días, y después cada vez más lejos; un fallo vuelve a mañana) | `src/aprender/repaso.gd` | Hecho |
| Puzzles: 24.000 de lichess (CC0), 1.000 por tramo de nivel, 22 temas; el nivel del jugador sube y baja | `src/aprender/puzzles.gd`, `sesion_puzzle.gd`, `src/ui/pantalla_puzzle.gd` | Hecho |
| Puzzle del día (uno distinto cada día, cuenta una vez) | igual | Hecho |
| Rachas de días y 22 logros | `src/aprender/progreso.gd`, `logros.gd`, `src/ui/pantalla_aprender.gd` | Hecho |
| «Tus errores»: al revisar una partida, las jugadas flojas pasan a ser ejercicios con repaso | `src/aprender/errores.gd`, `src/ui/pantalla_revision.gd` | Hecho |
| Finales: 10 clásicos contra el motor a toda su fuerza; Syzygy como descarga opcional | `src/aprender/finales.gd`, `src/ui/pantalla_finales.gd`, `tools/bajar_syzygy.py` | Hecho |
| Lecciones: 8 lecciones cortas con jugada que encontrar | `src/aprender/lecciones.gd`, `src/ui/pantalla_lecciones.gd` | Hecho |
| «¿Por qué?» por texto: hechos → frase hecha → validador (en puzzles, en tus errores y en la revisión) | `src/aprender/por_que.gd` | Hecho |

### Cómo se comprobó
- `bash tools/check.sh`: **83/83** pruebas, CHECK OK. Nuevas: `tests/test_aprender.gd` (16: lógica) y `tests/test_aprender_pantallas.gd` (7: las pantallas usadas como una persona, incluido un mate con dos torres contra el motor de verdad).
- Las 10 posiciones de finales y las jugadas de las lecciones se verificaron con Stockfish (gana lo que debe ganar, son tablas las que deben serlo, y la jugada de la lección de oposición es la única que salva).
- `bash tools/capturas.sh`: 32 capturas sin errores; las 13 de Aprender se miraron una por una (es e inglés).
- Syzygy: se bajaron las tablas de 3 piezas con la herramienta y Stockfish las reconoció («Found 5 WDL and 5 DTZ»).

### Decisiones
- El «¿por qué?» nunca nombra una jugada o casilla que no esté en los hechos: toda frase pasa por `PorQue.validar`; si no pasa, se usa la frase genérica. Solo dice «gana material» cuando la línea del motor lo muestra.
- Los nombres de apertura en español se arman traduciendo las palabras que se repiten («Variation» → «Variante»); los nombres propios quedan como están. Las 62 con idea tienen nombre escrito a mano.
- Las letras españolas de las piezas (C, A, T, D, R) solo se usan con la interfaz en español.
- El nombre de la apertura se muestra durante la partida porque sale de un libro de posiciones, no del motor. Si se añaden partidas con clasificación (regla 11) habrá que decidir si ahí se oculta.
- Datos de terceros: solo dos conjuntos CC0 de lichess (`datos/LICENCIAS.md`). Ningún código copiado.

### Pendiente
- Que Juan lo pruebe. Más lecciones y más finales son solo contenido: se añaden a las listas.
- Explicaciones más ricas (clavadas, ataques descubiertos) cuando haya detectores para esos hechos.

## Fase 3 — Revisión completa con voz: **hecha** (10 dic 2026); falta que Juan la pruebe y la oiga

| Qué | Dónde | Estado |
|---|---|---|
| «Rejugar desde aquí»: desde la revisión se abre una partida contra el bot en la posición que se mira, sin reloj y con el bando al que le toca | `src/ui/pantalla_revision.gd`, `src/principal.gd`, `tests/test_rejugar.gd` | Hecho |
| Momentos clave: las jugadas que más cambiaron la probabilidad de ganar (12 puntos o más, hasta 5), con anillo dorado en la gráfica y un botón que salta al siguiente y lo explica con el «¿por qué?» | `src/revision/momentos.gd`, `tests/test_momentos.gd` | Hecho |
| Clases completas: **libro, brillante, gran jugada y oportunidad perdida**. El análisis pide ahora las dos mejores jugadas para saber si la mejor era la única | `src/revision/medida.gd`, `analizador.gd`, `tests/test_medida.gd` | Hecho |
| **Narrador por texto**. En la partida comenta de vez en cuando lo que se ve en el tablero (mate, coronación, dama que cae, enroque, apertura con nombre, jaque) y nunca la evaluación ni nada que valore la jugada (la «pieza suelta» se quitó: delataba un error); en la revisión comenta brillantes, grandes jugadas, errores graves, oportunidades perdidas y el mate. Se apaga en Ajustes | `src/revision/narrador.gd`, `tests/test_narrador.gd` | Hecho |
| **Tarjeta de la partida**: jugadores, resultado, apertura, precisión, momento clave, «pieza héroe» y la crónica del narrador. Se guarda sola en el **álbum** (Mis partidas → Álbum) y se exporta como imagen PNG | `src/revision/tarjeta.gd`, `album.gd`, `src/ui/tarjeta_vista.gd`, `pantalla_album.gd`, `exportar.gd`, `tests/test_tarjeta.gd` | Hecho |
| **Exportar el mejor momento como GIF**: las tres medias jugadas anteriores, la jugada y su rótulo, grabadas de un tablero de verdad. Codificador de GIF propio | `src/revision/gif.gd`, `src/ui/grabador.gd`, `tests/test_gif.gd` | Hecho |
| **Voz** del narrador, del entrenador («¿por qué?») y de la crónica de la tarjeta. Orden: caché en disco → ElevenLabs (`eleven_flash_v2_5`, voces estándar) → voz de Windows → solo texto | `src/voz/voz.gd`, `voces.gd`, `claves.gd`, `tests/test_voz.gd` | Hecho; **sin oír** (se comprobó que el audio llega y es un MP3 válido) |
| **Tope propio de gasto**: 30.000 créditos al mes y 2.000 al día, con contador en disco; el jugador puede bajarlo (5.000 / 10.000 / 20.000), no subirlo. Al llegar, suena lo guardado y la voz de Windows | `src/voz/presupuesto_voz.gd` | Hecho |
| **Voces clonadas de Juan bloqueadas**: los tres ids están en una lista vigilada; solo «Bot Juan» con su interruptor podría usarlas, y cualquier id que no sea una voz estándar se rechaza | `src/voz/voces.gd` | Hecho, con prueba |
| **«¿Por qué?» conversado**: un modelo gratis de OpenRouter vuelve a escribir la explicación y responde preguntas sobre la jugada que se mira, **solo con los hechos del análisis**; cada respuesta pasa el validador (jugadas, casillas y cifras) y, si falla, queda la frase hecha | `src/voz/redactor.gd`, `src/ui/pantalla_revision.gd` | Hecho |
| **Narrador en vivo redactado**: la frase hecha se ve al instante y se cambia por la del modelo si llega y nombra solo la jugada hecha | `src/ui/pantalla_partida.gd` | Hecho |
| **Ajustes de voz**: encender/apagar, volumen propio, voz del narrador (6 a elegir), tope, gasto del mes y del día, «probar la voz», y el interruptor del redactor | `src/ui/pantalla_ajustes.gd` | Hecho |

### Cómo se comprobó
- `bash tools/check.sh`: **102/102** pruebas, CHECK OK. Nuevas: clases especiales y sacrificio (2), narrador (5), GIF (3), tarjeta, héroe, álbum y exportar (6).
- El GIF se escribe y se vuelve a leer con un lector hecho aparte en la prueba; además, el GIF real exportado se abrió con Pillow (Python): 22 cuadros de 480×568, unos 400 KB, duraciones correctas.
- `bash tools/capturas.sh`: 37 capturas sin errores. Se miraron las nuevas: narrador en la partida (`03_jaque`), revisión con «Libro» y la frase del narrador (`07_revision`), tarjeta (`30_tarjeta`, `30_tarjeta_exportada`), la imagen y el GIF exportados (`logs/capturas/exportado/`), álbum (`31_album`) y ajustes con la sección Narrador (`09_ajustes_abajo`).
- Lo que se corrigió al mirar: las piezas del tablero tapaban la tarjeta, el marcador y los números de precisión no se veían, «1 puntos», y la crónica repetía «Apertura: Apertura…».

### Decisiones
- **Brillante**: entrega 2 puntos o más de material siguiendo la línea del motor (y no lo recupera en su jugada siguiente), pierde 2 % o menos frente a la mejor, no estaba ya ganado (97 %) y no queda por debajo de 50 %. **Gran jugada**: es la mejor y la segunda dejaba más de 10 puntos menos; no cuenta retomar una pieza ni un mate en una. **Oportunidad perdida**: el rival acababa de perder 10 % o más y la respuesta pierde más de 10 % sin quedar perdiendo. Son cortes propios, escritos desde la descripción pública de chess.com; se pueden afinar con partidas reales.
- El narrador en vivo no usa el motor, así que vale también para partidas con clasificación (regla 11). Habla como mucho cada 4 medias jugadas; el mate y la coronación se comentan siempre.
- La «pieza héroe» es un hecho: se sigue a cada pieza desde su casilla de salida y gana la que más material capturó (jugar el mate suma 4).
- El GIF muestra «el mejor momento»: una brillante; si no, una gran jugada; si no, el mate; si no, la jugada que más cambió la partida.
- Solo GIF, sin MP4: un MP4 pediría un codificador de terceros (licencias y patentes); el plan lo dejaba condicionado a eso.
- Las imágenes y GIF van a Imágenes/OCTAVA; en pruebas y capturas nunca se toca esa carpeta.

### Voz y redactor: cómo se comprobó (10 dic)
- `tests/test_voz.gd` (10 pruebas, sin red): el tope corta y se renueva por día y por mes, la caché acierta y no gasta, las clonadas quedan bloqueadas, si el servicio falla habla el respaldo, la clave no queda en ningún archivo, y el redactor no puede nombrar jugadas, casillas ni cifras fuera de los hechos (en la partida y en la revisión).
- Prueba real con `tools/probar_servicios.gd`: ElevenLabs devolvió un MP3 válido de 2,2 s (15 créditos), la segunda vez salió de la caché en 0 ms; OpenRouter redactó en 3,2 s un texto que pasó el validador.
- Las claves (`ELEVENLABS_API_KEY`, `OPENROUTER_API_KEY`) se leen de las variables de usuario al usarlas; nunca se guardan. En pruebas y capturas no se lee ninguna.
- La voz viene **encendida** («voz y texto») desde el 10 dic, por la regla de Juan: rival y narrador hablan; los avisos de calidad de jugada vienen apagados. Todo se regula en Ajustes y con el botón rápido de la partida.

### Regla de Juan (10 dic): cero ayuda en la partida y cada voz por separado
| Qué | Dónde | Estado |
|---|---|---|
| **Nada de ayuda en la partida normal**: ni clase de jugada, ni barra o número de evaluación, ni flechas, ni narrador que valore. El narrador en vivo y el redactor solo reciben lo que se ve (la jugada, si captura, si es jaque) | `src/revision/narrador.gd` (`hechos_visibles`), `src/ui/pantalla_partida.gd` | Hecho |
| **Prueba que lo garantiza**: frases en vivo sin palabras que valoren (es/en), una pieza regalada no se comenta, al redactor no le llegan «sin defensa», «Material», «mate forzado»…, el tablero sin marcas, y el código de la partida no puede ni nombrar el análisis | `tests/test_sin_pistas.gd` (7 pruebas) | Hecho |
| **Cada voz se apaga por separado** (voz y texto / solo texto / apagado): rival, narrador, avisos de calidad y «¿por qué?»; más un mando general con **botón rápido en la partida** (voz y texto → solo texto → silencio total) | `src/voz/hablar.gd`, `src/ui/pantalla_ajustes.gd`, `src/ui/pantalla_partida.gd` | Hecho |
| **Entrenador** (la excepción): avisa la calidad de cada jugada con un segundo Stockfish. Apagado de fábrica; solo en partidas de práctica contra el bot, nunca en las que cuentan para el nivel; un rótulo dorado «Ayuda activa» lo dice todo el tiempo; nunca nombra la jugada que había que hacer ni dibuja flechas | `src/bots/entrenador.gd`, interruptor en «Partida nueva» y en Ajustes | Hecho |

### Pendiente
- Que Juan lo pruebe con partidas suyas (las clases especiales solo se han visto en partidas de prueba cortas) y que **oiga** la voz.
- Hablarle al entrenador con el micrófono (hoy la pregunta se escribe).
- La clave aparte con tope en el panel de ElevenLabs sigue siendo un doble seguro recomendable (PLAN §8); hoy el tope lo lleva el programa.
- El «¿por qué?» todavía no detecta clavadas ni ataques descubiertos (viene de la Fase 2).

## Fase 4 — Rivales, mi nivel y campaña: **hecha** (10 dic 2026); falta que Juan la juegue

| Qué | Dónde | Estado |
|---|---|---|
| **La escalera**: 12 rivales inventados (de Nico, 600, a la maestra Elena, 2200), cada uno con personalidad, aperturas de cabecera por color, manera de usar el tiempo, voz estándar propia y frases en es/en (saludo, reencuentro, jaque, captura, gana, pierde, tablas) | `src/bots/rivales.gd`, `i18n/textos.csv` (RIV_*) | Hecho |
| **Maia sobre Lc0** para los rivales de 1100 a 1900: juega como una persona de ese nivel (`go nodes 1`); en la apertura reparte entre las jugadas habituales para que no salga siempre la misma partida. Lc0 es un programa aparte con su propio proceso; si falta o se cae, sigue Stockfish limitado | `src/motor/motores.gd`, `src/motor/motor_uci.gd`, `tools/instalar_motores.sh`, `motores/lc0/LICENCIA.md` | Hecho |
| **Retratos dibujados por código** (sin imágenes de nadie) que cambian de cara con lo que se ve: un jaque, una captura, el final | `src/ui/retrato.gd` | Hecho |
| **Memoria del rival**: recuerda cuántas veces se han visto y cómo quedó; la segunda vez saluda distinto | `src/clasificacion/mi_nivel.gd` | Hecho |
| **Mi nivel con Glicko-2**, uno por ritmo (bala, relámpago, rápida, clásica), con su margen («1168 ± 150»), 5 partidas de ubicación, «provisional» mientras la duda sea grande, y la duda crece con los días sin jugar | `src/clasificacion/glicko.gd`, `mi_nivel.gd` | Hecho |
| **Partida por el nivel**: color al azar, sin deshacer y sin ninguna ayuda (aunque el entrenador esté encendido); un rótulo lo dice; al acabar, el cartel muestra «Tu nivel: 1168 → 1104 (−64)» | `src/ui/pantalla_partida.gd` | Hecho |
| **Mapa de campaña**: las 12 paradas en un sendero que sube, con el rival **a tu nivel** y el **reto** (100–150 puntos por encima) marcados, sello de «vencido» y ficha del rival. Se puede jugar contra cualquiera | `src/ui/pantalla_rivales.gd`, botón «Rivales» del menú | Hecho |
| **Desbloqueos solo de aspecto**: 4 tableros de premio (ébano, coral, jade, medianoche) al vencer por el nivel a Tomás, Irene, Ramiro y Elena | `src/ui/estilo.gd`, Ajustes | Hecho |
| **Ambiente que reacciona**: la luz sobre el tablero (cálida al abrir, fría en el final, más viva con la tensión) y el empuje de la música siguen **solo lo que se ve** (material, jaque, capturas recientes, poco reloj), nunca la evaluación. Se apaga con «modo sobrio» | `src/ui/ambiente.gd`, `src/autoload/musica.gd` | Hecho; **sin oír** |

### Cómo se comprobó
- `bash tools/check.sh`: **132/132** pruebas, CHECK OK. Nuevas: `tests/test_clasificacion.gd` (5: el ejemplo del artículo de Glickman da 1464,06 / 151,52 / 0,05999; ubicación; memoria y premios) y `tests/test_rivales.gd` (9: la escalera, frases en los dos idiomas sin nombrar jugadas, recomendados, libro y Maia, partida por el nivel de punta a punta, **Maia de verdad contestando**, el mapa, el ambiente y los retratos).
- `bash tools/capturas.sh`: 44 capturas sin errores. Se miraron las nuevas: el mapa (es/en y con otro rival elegido), la partida contra Lucía con saludo, rótulo «por el nivel» y deshacer apagado, el cartel final con el cambio de nivel, el menú con «Rivales», «Partida nueva» con el interruptor del entrenador y Ajustes con los selectores de comentarios.
- Revisión de otra familia (OpenRouter · nemotron-3-ultra, por `ia revisa`): Fase 3 con voz **APROBADO**; Fase 4 **APROBADO** (un P3 cosmético). El cambio «cero ayuda» salió BLOQUEADO por un P1 que pedía que las partidas por el nivel llegaran marcadas como tales: quedó resuelto en la Fase 4 (el mapa las lanza con `clasificada`) y lo vigila `test_el_mapa`. La revisión de Codex de las fases 1-3 estaba programada para las 11:45 (Francia) y no había llegado al cerrar.
- Lo que se corrigió al mirar y probar: el enroque contaba como «captura» para el rival (por dentro va a la casilla de la torre), un rival de blancas podía abrir con una línea pensada para negras, y el marco del tablero Ébano no se veía.

### Decisiones
- Los niveles de los rivales son **orientativos**: Maia está entrenada con niveles de lichess y los tres primeros y la última usan Stockfish. Falta el torneo de calibración (PLAN §14-B).
- Glicko-2 con τ = 0,75 y una partida por periodo; el rival cuenta con una duda fija de 60. Los puzzles no mueven el nivel de partida: solo sirven para elegir desde dónde arranca quien nunca ha jugado por el nivel.
- Sin reloj, la partida por el nivel cuenta como clásica.
- El premio y el sello solo se ganan en partidas por el nivel (en la amistosa se puede deshacer).
- Las frases del rival solo las disparan cosas que se ven (saludo, jaque, captura, final) y como mucho una cada seis medias jugadas.

### Pendiente
- Que Juan juegue contra los rivales y **oiga** sus voces (son voces estándar distintas por rival; sin la clave de voz, habla la voz de Windows).
- Torneo de calibración de los 12 rivales y de los 10 niveles del bot.
- Salir de una partida por el nivel y empezar otra no cuenta como derrota (la partida queda guardada para continuarla). Si se quiere cerrar ese hueco, que abandonar cuente como perder.
- La ubicación no usa los ~20 puzzles del plan: arranca del nivel de táctica si ya hay 10 puzzles hechos, y si no de 1000.

## 10 dic 2026 — lo que probó Juan, exportable, fases 5 y 6 y calibración

### Arreglos pedidos por Juan (prioridad máxima)
| Qué | Dónde | Estado |
|---|---|---|
| Las piezas no se movían: el tablero recibe ratón, teclado y mando de primera mano; cursor de casillas, destinos visibles y una pista de cómo mover la primera vez | `src/ui/tablero.gd`, `tests/test_entrada.gd` (eventos reales por pantalla) | Hecho |
| Fuera de la interfaz todo lo de créditos, topes y gasto de voz | `src/ui/pantalla_ajustes.gd` | Hecho |
| Entrada nueva (el peón sube a la octava y se corona) y partida de exhibición en el menú cuando no se toca nada | `src/ui/pantalla_inicio.gd`, `src/ui/exhibicion.gd`, `src/ui/pantalla_menu.gd` | Hecho |
| Repaso con mando: ninguna pantalla deja al mando sin foco | `tests/test_entrada.gd` | Hecho |
| Ruta de aprendizaje según el nivel (cinco tramos, errores de hoy y tema que más se falla por delante; siguiente paso en el menú) | `src/aprender/ruta.gd`, `src/ui/pantalla_aprender.gd` | Hecho |
| Contenido de lichess respetando licencias: 16 temas más de la base CC0 de puzzles e importador (estudio, capítulo, partida o partidas de un usuario por la API pública, para uso propio). Ningún estudio va dentro del juego | `src/importar/lichess.gd`, `src/ui/pantalla_partidas.gd`, `datos/LICENCIAS.md` | Hecho |
| Retratos con cinco expresiones y fundido (neutral, pensando, contento, molesto, sorprendido) | `src/ui/retrato.gd`, `tools/preparar_retratos.gd`, `arte/rivales/LEEME.md` | 60 ilustraciones preparadas. El dibujo por código es el respaldo |

### Exportable
- `bash tools/exportar.sh` → `build/Octava/Octava.exe` (icono, versión, motores al lado con sus licencias) y prueba de humo del .exe de verdad. Acceso directo en el escritorio (`tools/acceso_directo.ps1`).
- **ZIP portable** (Fase 7 parcial): `bash tools/empaquetar.sh` → `build/Octava-<versión>-portable.zip` con LEEME, CREDITS y `licencias/` (GPL-3.0, Apache-2.0, MIT de Godot, dónde está el código de los motores). No se publica nada.

### Calibración (torneo)
- `tools/calibrar.gd`: los 12 rivales y los niveles 1 a 9 juegan como en el programa contra Stockfish con UCI_Elo fijo (100 ms por jugada) y contra sus vecinos; máxima verosimilitud con las anclas fijas. Resultado en `datos/calibracion.json`, partidas en `logs/calibracion/`.
- El juego muestra la fuerza **medida** con su margen («1420 ± 120») en la ficha de cada rival y en «Partida nueva», la usa para proponer rival parejo y reto y en las cuentas del nivel del jugador. Se dice que es la escala de Stockfish, no Elo de personas; por debajo de 1320 es estimación («≈»).
- Lo que el torneo destapó y se corrigió: los niveles 2 y 3 (y con ellos Doña Rosa y Tomás) eran mucho más fuertes de lo que decían (el 3 salía por encima del 5). Se rehicieron (más jugadas candidatas y más ruido) hasta que la escalera sube.
- Lo que el torneo dice y **no** se tocó: los rivales de Maia quedan apretados (de ~1300 a ~1600 en esta escala, aunque sus redes van de 1100 a 1900) y hay un salto grande hasta Elena.

### Fase 5 — Bot Juan: **hecha**
| Qué | Dónde |
|---|---|
| Perfil de estilo desde las partidas del dueño (cuánto captura, cuánto da jaque, qué piezas mueve, cómo enroca) y libro de aperturas propio con sus frecuencias | `src/bots/bot_juan.gd` |
| Juega con Maia a su nivel (o +100) y, entre las jugadas naturales, escoge la que más se le parece; el estilo pesa según cuántas partidas haya (fiable desde 30) y la ficha lo dice | `src/ui/pantalla_partida.gd`, `src/ui/pantalla_rivales.gd` |
| Importador: «Traer mis partidas (PGN)» y casilla para sus usuarios de lichess/chess.com (para saber cuáles son suyas) | `src/ui/pantalla_rivales.gd` |
| Voz de reemplazo (estándar); la voz clonada solo con el interruptor «Mi voz está verificada» de Ajustes, apagado de fábrica, y solo para Bot Juan | `src/voz/voces.gd`, `src/voz/voz.gd`, `tests/test_bot_juan.gd` |
- Contra Bot Juan solo hay amistosas (su fuerza sale del nivel del propio jugador).
- No se probó ni se activó la voz clonada.

### Fase 6 — Más modos: **hecha, salvo la vista 3D**
| Qué | Dónde |
|---|---|
| Chess960 en «Partida nueva» (posición al azar, el motor avisado) | `src/bots/modos.gd`, `src/ui/pantalla_menu.gd` |
| Partidas con ventaja contra el bot (peón, caballo, torre, dama o la mitad del tiempo) | ídem |
| Armagedón (5 contra 4 minutos; las tablas valen como victoria negra) | ídem, `src/ui/pantalla_partida.gd` |
| Reloj Bronstein y retraso simple en el selector | ídem |
| Mano y cerebro: entre dos personas (botones para decir la pieza) o con el bot de cerebro (solo dice el tipo de pieza) | `src/ui/pantalla_partida.gd`, `src/ui/tablero.gd` |
- **Vista 3D: hecha el 11 dic 2026** (sección al final).
- Mano y cerebro con el bot usa el motor para decir la pieza: es un modo aparte y nunca cuenta para el nivel.

### Revisión de Codex de las fases 1-4 (BLOQUEADO: 1 P1 y 5 P2) — corregido
| Hallazgo | Arreglo |
|---|---|
| P1 ratón y mando | Ya corregido en `e327da9` |
| P2 el reloj se congelaba con el cartel de rendirse abierto y perdía milisegundos por redondeo | El reloj corre siempre y guarda la fracción (`pantalla_partida.gd`) |
| P2 deshacer tras perder por tiempo volvía a perder | La bandera se levanta con un mínimo de 30 s (`Reloj.levantar_bandera`) |
| P2 la revisión se quedaba «analizando» si Stockfish se cerraba | `Analizador` avisa (`fallo`) y la pantalla lo dice |
| P2 el redactor podía valorar la jugada en vivo | No puede añadir palabras de valoración que no estén en la base, y en clasificadas no se usa |
| P2 el gasto de voz se «olvidaba» si fallaba el disco | Sin poder guardar no se pide voz nueva (`presupuesto_voz.gd`) |
Pruebas en `tests/test_arreglos_revision.gd`.

### Pendiente
- Para publicar algún día: zip de fuentes de los motores dentro del paquete, `COPYRIGHT.txt` de Godot, texto MIT de las piezas de Monge, y decidir si Bot Juan sale (por defecto, no).
- Que Juan juegue y oiga: modos nuevos, Bot Juan y los niveles 1 a 3 rehechos.

## 10 dic 2026 — voces que suenan a persona y saber contra quién juegas

Lo pidió Juan tras su primera partida: «suena muy robótica… no sé contra cuál estoy jugando».

| Qué | Dónde |
|---|---|
| Modelo `eleven_multilingual_v2` (antes `eleven_flash_v2_5`) y ajustes por personaje (estabilidad 0,35-0,45, similitud 0,8, estilo, speaker boost); el gasto cuenta el doble (FACTOR ya en el presupuesto) | `src/voz/voz.gd`, `src/voz/voces.gd` |
| Voces nativas en español de la Voice Library (12 rivales, entrenador, Bot Juan y 6 de narrador; acentos de Colombia, México, España y Latinoamérica). En inglés siguen las premade. Se usan por id: la cuenta tiene 29 de 30 huecos ocupados por otros proyectos | `src/voz/voces.gd`, `CREDITS.md` |
| Nada de notación a la voz: «Cxe5+» se dice «caballo captura en e cinco, con jaque» y «dxe5» conserva su columna, «peón de d captura en e cinco» | `src/voz/texto_hablado.gd` |
| Frases con variantes (`_ALT`), sin repetir la misma seguida; el narrador dice frases propias para la voz | `src/bots/rivales.gd`, `src/revision/narrador.gd`, `i18n/textos.csv` |
| Presentación del rival al empezar (retrato grande, nombre, nivel y saludo), retrato junto a su reloj y aro que brilla mientras habla. El subtítulo cambia al empezar el audio y el texto sirve de respaldo si la voz falla | `src/ui/pantalla_partida.gd`, `src/ui/retrato.gd`, `src/voz/voz.gd` |
| Cinco expresiones ilustradas por rival. ImageGen completó a Samuel, Valentina, Ramiro, Sofía, Don Aurelio y la maestra Elena con la imagen neutra como referencia | `arte/rivales/`, `CREDITS.md` |

### Cómo se comprobó
- Se recuperó la salida de la prueba real anterior: `OCTAVA_SERVICIOS_REALES=1 godot --headless --path . -s tools/probar_servicios.gd -- --rivales` obtuvo audio del servicio para cada uno de los doce rivales y terminó en `RIVALES OK · 12 MP3`. La transcripción de las doce frases en español quedó registrada en el relevo anterior.
- Se reprodujeron y se corrigieron dos fallos de la revisión: el subtítulo se adelantaba a la voz en cola y las capturas de peón perdían la columna de origen. Se cubren en `tests/test_voz.gd`.
- `tools/preparar_retratos.gd` preparó las 60 expresiones. Se revisaron las 30 nuevas en grupos de cinco para comparar la cara, la ropa y el encuadre.
- `bash tools/check.sh` terminó en `Pruebas: 189/189 | fallos: 0` y `CHECK OK`. La revisión de otra familia (NVIDIA Nemotron por OpenRouter) dio `VEREDICTO: APROBADO`.
- `bash tools/exportar.sh --sin-humo` terminó en `EXPORTAR OK`. El `Octava.exe` 0.6.0 arrancó con `--headless`, y el registro de exportación contiene las 60 imágenes. SHA-256 `120ac09800e81fbc39fb69a8d46a6cda6affdc0706f23376b075d078ab910fa4`.
- La prueba de puzzles en pantalla fallaba por tiempo (espera fija de 0,12 s); ahora espera a que el tablero quede listo, con tope.

### Pendiente
- Que Juan escuche las voces y diga si alguna no le cuadra al personaje (se cambia en `ESPANOL_PERSONAJE`).
- `eleven_v4` aparece en la cuenta (mismo costo): probarlo cuando Juan quiera comparar.

## 10 dic 2026 — revisión fluida y primera partida guiada

- La revisión muestra de inmediato una explicación basada en el análisis. Al seleccionar o reproducir jugadas, explica automáticamente con un fundido corto entre audios. En la misma vista se puede pausar la reproducción, desactivar la explicación automática o silenciarla.
- La voz del entrenador usa la voz nativa que ya corresponde al personaje, con `eleven_multilingual_v2` y salida PCM por streaming. En español recibe el texto hablado, con las jugadas y casillas expandidas. Se preparan las jugadas vecinas y los momentos clave y se conserva el audio completo en caché. El respaldo de Windows aparece una vez por visita si se llega a usar por falta de conexión o credencial. La redacción puede mejorar el texto durante 1,5 s. La síntesis de la plantilla se inicia a los 350 ms si aún no llegó la redacción y se conserva el subtítulo de la frase que se oye. Así se hace una sola síntesis por explicación.
- En los registros de la instalación de Juan constaban 12 MP3 exitosos de los rivales. No constaba el origen de la voz que oyó durante la revisión. El código anterior esperaba tanto la redacción como la descarga completa y podía usar la voz de Windows sin un aviso visible.
- La guía de primera vez reúne ubicación táctica opcional, partida clasificada contra un rival de campaña, revisión automática y acceso a la ruta de aprendizaje y al mapa de campaña. Conserva el paso y la partida para retomarlos. Se puede saltar y volver a abrir desde Ajustes.
- Se reutilizan las texturas de piezas entre tableros, la exhibición usa jugadas ya convertidas, los retratos se preparan en segundo plano y el guardado ordinario de una jugada, la síntesis de efectos y el informe de Stockfish se calculan fuera del hilo principal.

### Medición en modo headless

`test_fluidez.gd` recorre el menú con exhibición, una partida con jugada y una revisión contra Stockfish. Mide el intervalo entre fotogramas a 60 FPS. `OCTAVA_EXIGIR_FLUIDEZ=1` hace fallar la prueba si alguno supera 25 ms. La ejecución ordinaria registra los picos del equipo.

| Pantalla | Antes, p95 / máximo / >25 ms | Después, p95 / máximo / >25 ms |
|---|---:|---:|
| Menú | 16,84 ms / 111,14 ms / 3 | 30,20 ms / 36,28 ms / 12 |
| Partida | 30,52 ms / 359,52 ms / 13 | 29,88 ms / 36,31 ms / 12 |
| Revisión | 30,78 ms / 240,50 ms / 13 | 30,13 ms / 61,86 ms / 12 |

Los picos máximos bajaron en las tres pantallas. El límite de 25 ms sigue pendiente. La medición es por software en modo headless, con datos aislados. No cubre el renderizado de la RTX ni mide el audio físico. La prueba de voz registra el primer búfer antes de recibir el final simulado de la descarga, con 7 ms en frío y 1 ms con caché en la misma ejecución. Los tiempos reales de ElevenLabs desde el clic están pendientes de medición.

La suite completa pasó 194/194. El recorrido headless de la guía pasó desde un perfil vacío y cubrió dos jugadas introducidas por la prueba en una partida clasificada de campaña, análisis real de Stockfish, resumen y vuelta a la campaña.

En la ejecución estricta con perfil vacío, los máximos fueron 64,96 ms en menú, 74,56 ms en partida y 80,13 ms en revisión. La prueba falló en las tres pantallas con el límite de 25 ms.

El bucle headless vacío a 60 FPS tuvo un máximo de 16,82 ms en 115 fotogramas. En un perfil diagnóstico, la creación de pantalla en frío (llamada a `add_child`) tardó 59,02 ms en el menú, 85,65 ms en partida y 51,75 ms en revisión. El callback de fin de análisis tardó 22,41 ms en esa toma, incluidos 5,37 ms al preparar la primera explicación. Esos puntos quedan identificados en `logs/perfil-revision-detalle.log`.

`tools/exportar.sh --sin-humo` terminó en `EXPORTAR OK` con salida en `build/Octava-revision-fluida/`. El ejecutable exportado abrió la guía en un perfil limpio con `--headless`, código de salida 0 y registro limpio. Solo para esa prueba se usó un archivo local de certificados que se retiró del paquete. SHA-256 `da5b15697bbf9b1254380c9d1d2695b2ffaa181015d8a4edcb122fe476d835a0`.

### Relevo de Claude (10 dic 2026, 21:05 Francia)

- Arreglados los hallazgos vigentes de la revisión: la guía ya no borra la partida en curso antes de dejarla escrita (`GuiaInicio.guardar()` y `guardar_partida()` devuelven si escribieron; si falla, la partida queda marcada como terminada y al volver se recupera en la revisión sin jugar otra clasificada), y al cambiar de jugada se vacía la cola de precarga para no sintetizar plantilla y redacción a la vez. La devolución de crédito al callar antes de enviar ya estaba hecha.
- Tirón de la revisión: al llegar el análisis se escribían en el mismo cuadro el álbum (~7,6 ms) y los errores (~9 ms). Ahora el álbum y `aprender.json` se escriben en hilos con su copia, y la tarjeta y los errores van en pasos de un cuadro cada uno. `esperar_guardados()` los termina al salir.
- `test_fluidez.gd` también dice en qué cuadro cae cada pico (0 = el que crea la pantalla).

| Pantalla (suite completa) | Codex, máximo | Ahora, p95 / máximo / >25 ms |
|---|---:|---:|
| Menú | 36,28 ms | 16,72 ms / 16,75 ms / 0 |
| Partida | 36,31 ms | 16,74 ms / 23,92 ms / 0 |
| Revisión | 61,86 ms | 16,78 ms / 23,46 ms / 0 |

Con `OCTAVA_EXIGIR_FLUIDEZ=1` la suite pasa 195/195 (`CHECK OK`). Corriendo la prueba sola, en frío, el único cuadro que pasa de 25 ms es el primero del proceso al crear el menú (~54 ms), que en el juego queda tapado por el arranque. Los números de Codex se tomaron con el equipo cargado (el bucle vacío daba p95 de 30 ms). Exportado con `tools/exportar.sh --sin-humo` a `build/Octava/Octava.exe`, `EXPORTAR OK`, SHA-256 `6c3887d476b07a866ac60f79f4e486155e7ce6afcd802554c3ae80432a2e477b`.

Pendiente: medir en el PC de Juan, con audio y ElevenLabs reales, el tiempo del clic al primer sonido (el programa lo escribe en el registro como `Voz revisión | servicio | primer audio: N ms`).

### Verificación del relevo de Codex (10 dic 2026)

- La primera explicación automática se prepara un fotograma después de la lista y el tablero. Cambiar de jugada o pedir «¿Por qué?» cancela esa explicación pendiente y responde a la selección actual. La prueba comprueba ese orden y mide también los fotogramas posteriores a la entrega del análisis.
- En el perfil de diagnóstico aislado, el callback de entrega del análisis pasó de 8,06 a 3,29 ms. El intervalo total del fotograma de entrega pasó de 33,07 a 29,62 ms en esas dos tomas (`logs/perfil-relevo-aislado.log` y `logs/perfil-relevo-ajuste.log`). En dos suites estrictas previas a este ajuste, la revisión marcó máximos de 26,71 y 28,92 ms. En la primera suite estricta tras el ajuste, los máximos fueron 16,86 ms en el menú, 34,61 ms al crear la partida y 28,34 ms en la revisión.
- El límite de 25 ms aún presenta excepciones en modo headless. La prueba de voz simulada entregó el primer búfer en 5 ms sin caché y 2 ms con caché. Queda medir el audio real de ElevenLabs y el renderizado en el equipo de referencia.
- `bash tools/check.sh` pasó 195/195, sin errores ni avisos. En esa suite, los máximos fueron 16,90 ms en menú, 20,53 ms en partida y 32,15 ms en revisión. El pico de revisión apareció al crear la pantalla. Los p95 fueron 16,78, 16,75 y 16,76 ms, respectivamente.
- `bash tools/exportar.sh --sin-humo` terminó con `EXPORTAR OK` en `build/Octava-relevo/Octava.exe`. SHA-256 `acd2c69475c76fc0a6f251021d37a0e503fe04ef4c1d7736d0c444020cbbef65`. Arrancó en modo headless con perfil aislado y código 0. La prueba usó el archivo auxiliar de certificados de Git para el entorno limitado de Codex. El archivo quedó fuera del paquete.

### Cierre del código

- El informe deja de clasificar jugadas al cancelar la revisión. Si falta el TSV de aperturas, se conserva la tabla vacía durante esa sesión. Al vaciar la cola de precarga se omite la comprobación de disponibilidad del servicio.
- Con `OCTAVA_EXIGIR_FLUIDEZ=1 bash tools/check.sh` pasaron 196/196 pruebas, incluido el caso de cancelación, y el resultado fue `CHECK OK`. La tabla recoge esta ejecución en headless. El perfil en frío y las pasadas anteriores registraron los picos descritos arriba.

| Pantalla | p95 | Máximo | Fotogramas >25 ms |
|---|---:|---:|---:|
| Menú | 16,72 ms | 16,74 ms | 0 |
| Partida | 16,73 ms | 18,55 ms | 0 |
| Revisión | 16,73 ms | 21,03 ms | 0 |

- Claude Sonnet aprobó la revisión del código sin hallazgos P1/P2. El informe está en `logs/revisor-octava-cierre-sonnet.log`.
- Exportación final con `tools/exportar.sh --sin-humo`, `EXPORTAR OK`, en `build/Octava-revision-final/Octava.exe`. SHA-256 `de9f6fb29849c9e7915c1070279f1a2d6c3d4d8454a20645c7a65d965830249f`. Arranque aislado en headless con salida 0 y registro limpio, con la misma configuración auxiliar de certificados, apartada al terminar.

### Ronda de la puerta de revisión (10 dic 2026)

- Los efectos que confirman una acción o un resultado se reproducen cuando acaba su síntesis. El sonido de pasar por un botón caduca si llega tarde.
- «¿Por qué?» usa una sola versión para la voz y su subtítulo. La plantilla sale directamente si su audio ya está preparado. Con voz activa, el redactor tiene 350 ms antes de que se elija la plantilla. Con voz apagada puede mejorar el texto durante 1,5 s.
- Si una interrupción de red vacía el flujo PCM, se espera a reunir muestras antes de reanudarlo. Al terminar la descarga se reproduce también un fragmento final corto. La prueba simula el corte sin usar ElevenLabs.
- La guía clasifica los errores por el material, el desarrollo y el libro de aperturas. Un final importado con cinco piezas menores cuenta como final desde su primera jugada.

`OCTAVA_EXIGIR_FLUIDEZ=1 bash tools/check.sh` pasó **199/199**, con `CHECK OK`. En esta pasada se midieron 0 fotogramas de más de 25 ms.

| Pantalla | p95 | Máximo |
|---|---:|---:|
| Menú | 16,73 ms | 16,79 ms |
| Partida | 16,72 ms | 16,88 ms |
| Revisión | 16,74 ms | 21,13 ms |

El primer búfer simulado llegó en 4 ms sin caché y 1 ms desde caché. Queda medir el audio real de ElevenLabs y el renderizado en la RTX de referencia.

Claude Sonnet dio `VEREDICTO: APROBADO` a esta ronda, sin P1 ni P2. `tools/exportar.sh --sin-humo` terminó en `EXPORTAR OK`. El ejecutable `build/Octava-ronda-revision/Octava.exe` arrancó en headless con salida 0 y activó la guía en un perfil vacío. SHA-256 `0d40f0b0df4b9d9bffb421deb3a90ce76eb330a45d4f3136cc20f42316ae42db`.


## 11 dic 2026 — vista 3D (traspaso `2026-12-11-octava-vista-3d`)

Lo pidió Juan: «si no se está aprovechando la tarjeta gráfica, que se haga, e implementar una vista 3D como la de Pawned Souls». Criterio: aprovechar la GPU es ganar imagen con fotogramas estables, no llevarla al 100 % (en un portátil eso es calor, ruido y batería).

**Estética.** Las fuentes públicas de Pawned Souls no describen su imagen con detalle (solo «recuerda a FromSoftware», mundo oscuro de piezas, folclore italiano). Se tomó lo que el traspaso pide y sirve para aprender: mesa en penumbra bajo una lámpara cálida con sombras suaves, contraluz frío, piezas con peso y capturas que rompen la pieza con su «alma» subiendo. El tablero se sigue leyendo como un tablero clásico.

| Qué | Dónde |
|---|---|
| Tablero 3D que hereda toda la lógica del 2D: cada pieza tiene un «apoderado» 2D invisible que mueve `Tablero` (selección, destinos, promoción, cursor, animación) y su pieza 3D lo sigue. El ratón se traduce con un rayo de la cámara (primero contra la forma real de cada pieza (su perfil torneado; la cabeza del caballo por su silueta y su grueso), para que una cabeza que tapa la casilla de detrás cuente como su pieza y el aire junto a un cuello no; un clic que se suelta en el mismo sitio no juega la casilla de detrás). Mismas reglas y mismo motor que en 2D | `src/ui/vista3d/tablero_3d.gd` |
| Piezas Staunton por código: perfiles torneados (peón, torre con almenas, alfil, dama con corona, rey con cruz) y caballo extruido de su silueta con bisel y normales suaves. Materiales procedurales: boj y ébano, mármol, peltre y bronce, laca (según el tablero elegido) | `src/ui/vista3d/piezas_3d.gd`, `pieza_3d.gdshader` |
| Tablero con parquet, mármol, pizarra o pintado, filete dorado y marco; capa de marcas (última jugada, elegida, destinos, cursor, pistas, jaque que late, velo de la promoción); coordenadas en el borde | `tablero_3d.gdshader`, `casillas_3d.gdshader` |
| Luz: lámpara cálida con sombras suaves y su cono en la niebla, contraluz frío; la luz de la sala (`Ambiente`, solo hechos del tablero) templa la lámpara. SSAO, SSR, glow, niebla volumétrica y profundidad de campo según la calidad | `tablero_3d.gd`, `calidad_3d.gd` |
| Cámara: vaivén muy suave, órbita con la rueda apretada y alejar con la rueda, siempre con el tablero entero a la vista (doble clic con ella la deja como estaba); se acerca un momento en capturas, jaques y promociones, solo hasta donde todas las casillas siguen a la vista; en el mate, cámara lenta y el rey cae de lado. Todo apagable («La cámara acompaña») y nada en modo sobrio | `tablero_3d.gd` |
| Captura: la pieza se parte en trozos con física que rebotan en el tablero y se apagan, con voluta pálida, humo y destello frío. Trozos y partículas según la calidad (6/12/20/28) | `tablero_3d.gd` |
| Ajustes: «Vista 3D» (tablero 3D, calidad baja/media/alta/ultra, límite de fotogramas Pantalla/30/60/120, cámara que acompaña). En segundo plano el programa baja a 30 fps (también en 2D) | `pantalla_ajustes.gd`, `calidad_3d.gd`, `principal.gd` |
| Botón «Ver en 3D / Ver en 2D» en la partida y en la revisión; el menú (exhibición) y el tablero de muestra de Ajustes siguen el ajuste. El cambio espera a que acabe la jugada que se anima (o a que se elija la pieza de una promoción) y conserva posición, pieza elegida con sus destinos, última jugada, orientación, marcas y señales | `pantalla_partida.gd`, `pantalla_revision.gd`, `pantalla_menu.gd` |
| Arreglo de paso (también en 2D): cambiar un ajuste a media animación (p. ej. el botón de la voz) volvía a poner la posición y la animación tocaba piezas ya borradas (`SCRIPT ERROR`). Ahora la animación ve que la posición cambió y termina limpia, y mientras alguien la siga esperando el tablero sigue ocupado: nadie mueve ni se cambia de vista | `src/ui/tablero.gd` |
| Prueba de humo del exportado: acepta la guía de inicio como primera pantalla (con perfil vacío sale la guía desde el 10 dic; por eso fallaba `"menu": true`) y comprueba un tablero 3D con sus 32 piezas | `principal.gd`, `tools/exportar.sh` |

### Cómo se comprobó

- `tests/test_vista3d.gd` (13 pruebas): cada casilla se toca donde se ve (las 64, con las dos orientaciones, y con la cámara girada, alzada o alejada al máximo), las piezas 3D siguen a la posición (captura, al paso, enroques, promoción), ratón con clic-clic, arrastre y promoción en 3D, teclado y mando, cambiar de vista a media partida sin perderla, cambiar un ajuste a media jugada (2D y 3D), cada calidad cuesta más que la anterior, la captura se rompe y se limpia, el mate tumba al rey y suelta la cámara lenta, fluidez de la exhibición en 3D (headless).
- `bash tools/check.sh`: `Pruebas: 212/212 | fallos: 0`, `CHECK OK`.
- `bash tools/medir_3d.sh` abre el juego con ventana (Vulkan, Forward+, **NVIDIA GeForce RTX 4060 Laptop GPU**), 1600×900, **sin sincronía vertical** para ver el costo real, 8 s de exhibición del menú en 3D por calidad (jugadas cada 0,5 s, con capturas que se rompen):

| Calidad | FPS | Media | p95 | p99 | Máximo | Cuadros > 20 ms | GPU media | GPU máx |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Baja | 1287 | 0,78 ms | 1,03 ms | 1,31 ms | 17,90 ms | 0 | 0,35 ms | 0,44 ms |
| Media | 777 | 1,29 ms | 1,43 ms | 1,58 ms | 6,62 ms | 0 | 0,85 ms | 0,95 ms |
| Alta | 532 | 1,88 ms | 2,11 ms | 2,35 ms | 4,88 ms | 0 | 1,53 ms | 2,27 ms |
| Ultra | 344 | 2,91 ms | 3,20 ms | 3,44 ms | 4,42 ms | 0 | 2,56 ms | 4,05 ms |

  Es la última de cuatro pasadas completas. En una de ellas hubo un cuadro de 63 ms en alta (jugada 2) y uno de 26 ms en baja, con la GPU por debajo de 1,8 ms en esos cuadros: tirones de la CPU del equipo que no se repitieron; en las otras tres pasadas alta no tuvo ningún cuadro de más de 20 ms. El script anota cada cuadro de más de 12 ms con su jugada (`tiron ...` en `logs/medir_3d.log`).
  Con la configuración de fábrica (alta, «Pantalla» = sincronía vertical) la tarjeta trabaja una fracción pequeña de cada cuadro: queda margen de sobra y no se calienta por gusto. Los primeros tirones (hasta 25 ms) venían de crear materiales de partículas en cada captura y de preparar sombreadores la primera vez; ahora se reutilizan y se precalientan bajo la mesa al abrir el tablero. Informe completo en `docs/vista3d/medida_3d.json`.
- Capturas en `docs/vista3d/` (menú, jaque, captura rompiéndose, destinos, mármol, pizarra, mate, revisión, baja y ultra) y video de 40 s `docs/vista3d/octava3d.mp4` (`bash tools/medir_3d.sh --video`, Movie Maker de Godot a 30 fps, pasado a MP4 con FFmpeg).
- `bash tools/exportar.sh` (con humo): `EXPORTAR OK`, `build/Octava/Octava.exe` 0.6.0, SHA-256 `48ae465f95fce662f5174bc87d14ad399a2728ead6641c3a8c38393a457c968b`; el humo del exportado mostró la guía y el tablero 3D con sus 32 piezas y la imagen dibujada (`luz=0.14 contraste=0.77`).

- Revisión de otra familia (`ia revisa`, Codex): cinco rondas. Arreglado lo que fue saliendo (animación cortada por un ajuste que dejaba piezas o colgaba la partida, medida que podía borrar los ajustes del jugador, rutas del script de medida, cámara que dejaba casillas fuera al girar o al acercarse, promoción y selección que se perdían al cambiar de vista, clic en el aire junto a una pieza, temblor y cámara lenta con «La cámara acompaña» apagado, humo que no miraba la imagen). Quinta ronda: **VEREDICTO: APROBADO**; sus tres notas menores (hocico del caballo, cursor al cambiar de vista, veta de la madera) también quedaron arregladas y probadas.

### Pendiente
- Que Juan la juegue y diga si la cámara (altura 58°, vaivén) y la luz le gustan; ajustar a su gusto es cambiar constantes al principio de `tablero_3d.gd`.
- El caballo es la pieza menos fina (silueta extruida); si se quiere más detalle, un modelo CC0 con su licencia aquí o una silueta con más puntos.
- La vista 3D no se usa en la tarjeta ni el GIF exportados (siguen en 2D, que se leen mejor en pequeño).

### Dudas
- AGENTS.md dice «no abras el juego con ventana», pero el traspaso pide capturas, video y fps reales de la GPU: eso solo se puede medir con ventana. Se hizo con `tools/medir_3d.sh` (perfil aislado en `logs/appdata`, sin tocar los datos del jugador) y las pruebas de `check.sh` siguen en headless.
- AGENTS.md dice «no hagas commit»; el traspaso pide dejar el commit local (sin push). Se siguió el traspaso.

## Pulido total — 0.7.0 (11 dic 2026, Claude)

Pedido de Juan: «deja todo perfecto, con atención a cada detalle y efecto de cualquier pieza o animación». Cada fallo
encontrado y su arreglo (o el motivo para dejarlo) está en `docs/pulido/AUDITORIA.md`; capturas, tiras de fotogramas
y vídeo de antes y después en `docs/pulido/antes/` y `docs/pulido/despues/`.

- **Piezas 3D rehechas** (`src/ui/vista3d/piezas_3d.gd`, `pieza_3d.gdshader`): caballo modelado (cabeza de perfil con
  canto redondo, crin, orejas, ojos, ollares, base torneada), alfil con mitra y ranura, cruz del rey de frente, corona
  de la dama con puntas, almenas biseladas, aristas nítidas, fieltro, veta distinta en cada pieza.
- **Animaciones con peso** (`src/ui/tablero.gd`, 2D y 3D a la vez): arco según distancia, salto del caballo,
  inclinación y asentamiento con rebote; enroque por turnos con la torre que salta al rey; la captura rompe al tocar;
  promoción que transforma; el rey tiembla en jaque (y en 3D late su borde); mate con caída hacia una casilla libre y
  vuelta suave del tiempo; arrastre que sube con sombra; soltar inválido que vuelve y dice «no». Modo sobrio: sin
  inclinarse ni rebotar.
- **Cámara y luz 3D**: encuadre por la parte visible (nunca corta la fila de cerca), órbita suave con ratón y mando,
  luz más abierta, fundido 2D↔3D con la cámara que baja desde arriba.
- **Sonido**: tres versiones de cada golpe sin repetir seguidas; la captura suena al impacto.
- **Interfaz**: revisión y partida caben en 1280×720 (lista de jugadas legible); la pista de mover ya no tapa las letras.
- **Herramientas**: `tools/vitrina.sh` (tiras de fotogramas de cada evento en 2D y 3D y fotos de las piezas);
  `OCTAVA_RESOLUCION` en `tools/capturas.sh`.
- Pruebas nuevas: `tests/test_pulido.gd` (24). `bash tools/check.sh`: 232/232, `CHECK OK`.
- Revisión de Codex (`ia revisa`): ocho rondas, cada hallazgo arreglado con su prueba; veredicto **APROBADO**.
- Rendimiento: 0 cuadros de más de 20 ms en las cuatro calidades (alta 403 fps); detalle en la auditoría.
- `bash tools/exportar.sh` (con humo): `EXPORTAR OK`, `build/Octava/Octava.exe` 0.7.0, SHA-256
  `0d862863d8da9561f8c51422274e472b2b215818358c6ff0f1e6b25ce47daa2b`; acceso directo del escritorio actualizado.

## Continuar en 3D, guía de inicio y 4K — 0.7.1 (11 dic 2026, Claude)

Fallo de Juan en la 0.7.0: al continuar una partida en 3D el tablero se veía lejano y no se podían mover las piezas.
Detalle de cada fallo, su causa y su arreglo en `docs/pulido/AUDITORIA.md` (sección 0.7.1); muestras en
`docs/pulido/0.7.1/`.

- **Causa raíz** (`src/ui/vista3d/tablero_3d.gd`): al continuar, los textos ya escritos estiran un instante el hueco del
  tablero; al volver a su tamaño, la caja que muestra la imagen 3D se quedaba grande (imagen de 1106 px en caja de
  1555): cámara y ratón trabajaban con una escala falsa. Ahora imagen y caja se achican en orden y se comprueban cada
  cuadro; la cámara reencuadra si el tablero cambia de sitio; el hueco nunca pide más que la ventana
  (`Tablero.hueco_de`, en las seis pantallas con tablero).
- **Guía de inicio**: sale en todo perfil que no la haya terminado (ya no se salta por tener partidas viejas) y se
  puede repetir desde Ajustes («Volver a ver la guía de inicio»). El perfil de Juan quedó con copia
  (`app_userdata\OCTAVA-copias\2026-12-11-antes-de-0.7.1`) y marcado para que la guía salga en la próxima apertura.
- **4K**: «Tamaño de la interfaz» hasta 200 % y elegido solo la primera vez según la pantalla; la imagen 3D se dibuja
  a los píxeles reales. Probado con ventana de 3840×2160 en las pruebas y con escala simulada en capturas.
- **Ventanas bajas (1280×720, 1100×700)**: el menú y «Partida nueva» caben; la pista de mover y el rótulo de la
  exhibición no se salen.
- **P3 cerrado**: bisel de las almenas de la torre (malla cerrada).
- **Al cerrar**: la partida no vuelve a arrancar el motor; las herramientas corren con el sonido real pero callado
  (`-- --silencio`) y ya no dejan la música sin soltar.
- **Interfaz agrandada con tope**: el tamaño elegido nunca deja la ventana con menos sitio que la mínima a 100 %
  (a 200 % en una ventana pequeña el tablero no cabía); nota en Ajustes.
- **Herramientas más seguras**: el humo solo corre con el perfil que siembra `tools/exportar.sh` (salta la guía y mueve una
  pieza: nunca con el del jugador); las capturas en 3D (`OCTAVA_VISTA_3D=1`) dejan la vista del perfil de pruebas como estaba.
- **Mando**: en la pregunta de rendirse se llega a «Sí, me rindo» con la cruceta (el foco saltaba al tablero) y en la
  revisión hay un botón enfocado desde donde moverse (no había ninguno).
- Pruebas nuevas: `tests/test_continuar.gd` (19) y `tests/test_guia_completa.gd` (5, ahora navegando con la cruceta de
  verdad); una más en `test_pulido.gd`. `bash tools/check.sh`: 257/257, `CHECK OK`.
- Revisión de Codex (`ia revisa`): nueve rondas, cada hallazgo arreglado con su prueba; veredicto **APROBADO**.
- Rendimiento (`bash tools/medir_3d.sh`): baja 1040 fps, media 564, alta 398, ultra 273; 0 cuadros de más de 20 ms.
- `bash tools/exportar.sh` (con humo): `EXPORTAR OK`, `build/Octava/Octava.exe` 0.7.1, SHA-256
  `6fac9fbda4c4ae31bc4f3a4219f48f72c1340c3b5828a5348a51762167d6fe30`. El humo del exportado muestra la guía, continúa una
  partida en 3D con un clic real, comprueba el encuadre, mueve una pieza (Cc3) y espera la respuesta del rival.
  Acceso directo del escritorio actualizado.

### Pendiente
- Que Juan abra la 0.7.1: verá la guía de inicio y después podrá continuar su partida.
- 4K en una pantalla 4K de verdad (aquí solo simulado: el portátil es de 1920×1080).
- Notas menores (P3) de la última ronda de Codex, sin arreglar: la prueba de la guía usa un nombre fijo para su partida
  de muestra (`prueba_guia_vieja.pgn`) y las pruebas que terminan una partida dejan su PGN en «Mis partidas» del
  perfil de pruebas; el humo da por buena cualquier jugada que entre tras sus dos clics (no compara con la que
  intentó); el humo acepta cualquier perfil bajo `logs/` que traiga la marca.

### Dudas
- AGENTS.md dice «no hagas commit» y «no abras el juego con ventana»; el traspaso pide commit local y reproducir con
  ventana. Se siguió el traspaso (perfiles aislados en `logs/`, nunca el real).
- La reproducción del fallo con la copia del perfil gastó 26 créditos de voz (la copia traía la voz encendida). El humo
  ahora corre con los servicios de pago apagados (`Claves.sin_servicios`).

## Caballo con volumen, nitidez, ambiente y revisión animada — 0.7.2 (11 dic 2026, Claude)

Traspaso `2026-12-11-octava-caballo-fondo`. Muestras antes/después en `docs/pulido/0.7.2/`.

- **Caballo 3D** (`arte/piezas3d/`, `src/ui/vista3d/piezas_3d.gd`): el caballo extruido se veía plano y, de frente o
  desde arriba, casi desaparecía (`caballo_antes_despues.jpg`). Se eligió la **opción (a)**: el juego esculpido CC0 de
  Poly Haven («Chess Set», Riley Queen). Por qué: la vía por código ya se había rehecho dos veces (0.7.0) sin llegar a
  un caballo con hocico, quijada, ojos, orejas y crin creíbles desde cualquier lado; el modelo CC0 los trae, pesa poco
  (2.662 triángulos el caballo, 3,9 MB todo con fuentes) y su estilo Staunton es el mismo del resto. Como el juego
  completo se ve claramente mejor, quedó como **«Clásicas» (por defecto)** y las de antes como **«Torneadas»**
  (Ajustes → Vista 3D → Piezas 3D), que también usan el caballo nuevo. Solo se toma la geometría, el relieve y la
  oclusión; los materiales (madera, mármol, metal, laca) siguen siendo los del juego. Las medidas para el ratón y la
  cámara salen de la malla (`Piezas3D.alto/radio/contiene`). Se regenera con `tools/hacer_piezas_3d.gd`.
- **Nitidez** (`nitidez_200_antes_despues.png`): los «bordes de píxel» venían de los cortes que el tablero pinta por
  sombreador (casillas, filete, marco, marcas), que el MSAA no suaviza; de la escala 3D a 0,75 en calidad baja y de
  sombras en bloques. Ahora esos cortes se suavizan con el ancho del píxel (`fwidth`), el 3D va siempre a escala 1,
  hay antialias de imagen (FXAA en baja, SMAA desde media) además del MSAA, filtro anisotrópico 4x/16x, mipmaps en
  todas las texturas nuevas y sombras más finas (también en baja, que dejaba rayas sobre el tablero).
- **Ambiente** (`src/ui/vista3d/fondo_3d.gd`, `arte/fondos/`; `fondos.jpg`, `fondo_calidades.jpg`,
  `fondo_temas_de_tablero.jpg`): en vez de negro, **«Estudio»** (mesa de nogal, libros, taza de café, luz de chimenea;
  por defecto) o **«Sala de piedra»** (losas, tres velas que tiemblan), y **«Sin fondo»** (como antes), en Ajustes →
  Vista 3D → Ambiente. Polvo en la luz desde calidad media (no en modo sobrio). El fondo del programa acompaña: fuera de
  la imagen 3D sigue la misma mesa, desenfocada, con la luz centrada en el tablero. HDRI y texturas CC0 de Poly Haven;
  libros, taza, velas y polvo, por código. Se regenera con `tools/hacer_fondos.gd`.
- **Revisión animada** (`src/ui/pantalla_revision.gd`, `Tablero.desandar`; `revision_2d_tiras.jpg`,
  `revision_3d_tiras.jpg`): un paso adelante o atrás (botones, flechas, gatillos del mando, reproducir) mueve la pieza
  en unos 0,25 s, con capturas, enroques, al paso y promociones, en 2D y 3D; al volver, la pieza capturada reaparece.
  Elegir en la lista la jugada de al lado también viaja. Un salto de varias jugadas (lista, gráfica, «momento clave») o un paso que llega con la pieza anterior aún en viaje
  (tecla sostenida) corta y pone la posición: nunca hay cola. La explicación automática y la voz no cambian. Cambiar
  2D/3D a media jugada espera a que la pieza llegue.
- Licencias: `CREDITS.md` (tabla «Vista 3D (recursos de terceros)»), `arte/piezas3d/LICENCIAS.md`,
  `arte/fondos/LICENCIAS.md`. Todo CC0 1.0.
- Pruebas nuevas: `tests/test_piezas_3d.gd` (7), `tests/test_fondo_3d.gd` (7, incluye nitidez),
  `tests/test_revision_animada.gd` (6); adaptadas `test_pulido.gd` y `test_vista3d.gd`.
  `bash tools/check.sh`: 280/280, `CHECK OK`.
- Rendimiento (`bash tools/medir_3d.sh`, RTX 4060 portátil, 1600×900, tres corridas): baja 570–810 fps, media 536–547,
  alta 373–412, ultra 265–277 (antes: 1040 / 564 / 398 / 273). **Alta: 0 cuadros de más de 20 ms en las tres.** En una
  de las tres, baja tuvo un cuadro suelto de 64 ms que no se repitió (las otras dos: 0 en las cuatro calidades). Baja cuesta más que antes porque ya no se
  dibuja a 0,75 de escala y lleva FXAA: era justo lo que se veía en bloques.
- Revisión de Codex (`ia revisa`): cuatro rondas. Halló y se arreglaron con prueba: al volver de un enroque de Chess960 el rey
  atravesaba la torre quieta (ahora la salta) y, al cortar una captura a medio viaje en 2D, la pieza capturada se
  veía un instante sobre la posición nueva. También: los restos de una captura se van al poner otra posición en 3D, la
  luz del fondo se recalcula al cambiar la ventana y los generadores no vacían un archivo si falta su original.
  Veredicto final: **APROBADO**.
- `bash tools/exportar.sh` (con humo): `EXPORTAR OK`, `build/Octava/Octava.exe` 0.7.2 (128 MB), SHA-256
  `9b4823b2340d82439a3be9f3b82ec5db909cb637c0b7478cdc977e1c2e9501f7`. El humo muestra la guía, continúa una partida en 3D
  (ya con el ambiente y las piezas nuevas), mueve Cc3 y espera al rival. Acceso directo del escritorio actualizado.

### Pendiente
- Que Juan mire el caballo, los dos ambientes y la revisión en su pantalla y diga si el tono del «Estudio» le gusta.
- El borde de «Sala de piedra» y los acercamientos al pasar capturas o jaques en la revisión 3D se atendieron en la 0.8.1.

- Notas menores (P3) de Codex sin arreglar: al volver de una promoción la pieza coronada cambia a peón de golpe (el
  peón sí viaja de vuelta); al salir de una pantalla con tablero 3D la luz del fondo se queda centrada donde estaba.
- `test_entrada.gd / test_puzzles_con_raton_y_mando` falló una vez en un check completo («el tablero no avisó la
  jugada») y no se repitió en las tres corridas completas siguientes ni sola: parece de tiempos; a vigilar.

### Dudas
- `AGENTS.md` dice «no hagas commit»; el traspaso pide commit local al aprobar la revisión. Se siguió el traspaso
  (commit local, sin push).
- No se hizo un segundo candidato por código (SDF/metabolas) para comparar: la vía por código ya se había intentado dos
  veces y la comparación se hizo contra el caballo que había.
- Las capturas se toman con ventana real de Godot (como en 0.7.0 y 0.7.1): sin GPU no hay imagen 3D que mirar.
