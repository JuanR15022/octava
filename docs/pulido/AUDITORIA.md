# Auditoría visual de OCTAVA — pulido total (11 dic 2026)

Pedido de Juan (traspaso `2026-12-11-octava-pulido-total`): «deja todo perfecto, con atención a cada detalle y efecto de
cualquier pieza o animación». Se miró cada pantalla y cada evento en 2D y en 3D, fotograma a fotograma.

## Cómo se miró

- **Tiras de fotogramas** de cada evento, en 2D y en 3D: `bash tools/vitrina.sh [carpeta] [todo|piezas|eventos]` (nueva).
  Abre una ventana (GPU real), juega el evento en un tablero suelto y arma una hoja con 8 fotogramas repartidos en el
  tiempo: mover peón, mover caballo, dama de lejos, captura de peón, de dama y de caballo, enroque corto y largo, al
  paso, promoción, jaque, mate con el rey que cae, y arrastre con soltar en casilla inválida. También fotografía las
  doce piezas 3D de lado, desde arriba y el caballo de cerca, en los cuatro materiales (madera, mármol, metal, laca).
- **Pantallas** con `bash tools/capturas.sh` a 1600×900 y a 1280×720 (`OCTAVA_RESOLUCION=1280x720`): guía de inicio, menú
  con exhibición, partida, jaque, captura, destinos, oferta de tablas, mate, revisión y «¿por qué?», mis partidas,
  ajustes (tres alturas e inglés al 115 %), los cinco tableros, aprender, puzzles, puzzle del día, tus errores,
  aperturas, lección, final, tarjeta y álbum, rivales, Bot Juan, Chess960, Armagedón, mano y cerebro.
- **3D completo** con `bash tools/medir_3d.sh` (capturas de menú, jaque, captura, destinos, tableros, mate, revisión y
  las cuatro calidades) y `--video` (recorrido de 40 s).
- Nota: con «Explicar automáticamente» encendido (así viene), el «¿por qué?» se despliega solo al abrir la revisión, así
  que `07_revision` y `07_revision_por_que` salen iguales: las dos muestran el panel desplegado (jugada, probabilidad,
  la mejor y la explicación).
- Antes: `docs/pulido/antes/` (pantallas 2D, 3D y `tiras/`). Después: `docs/pulido/despues/`.

Estado: **Arreglado**, **Justificado** (se deja así, con el motivo) o **Pendiente**.

## Piezas 3D

| # | Fallo | Estado |
|---|---|---|
| P1 | El caballo era una silueta plana extruida: de frente (como lo ve la cámara) parecía una lápida; sin crin, hocico ni ojos. | **Arreglado.** Cabeza nueva: silueta de perfil «inflada» (canto redondo, alisada para que no queden pliegues), más gruesa en las quijadas y el pecho, fina en la crin y el hocico; dos orejas, ojos oscuros con brillo hundidos en la cara, cejas y ollares; base torneada con cordón. Mira de lado (hacia el centro, girada 24° hacia la cámara) y gira despacio al cambiar de lado. |
| P2 | Biseles «derretidos»: las normales del torno se promediaban también en las aristas (peana, corona, almenas). | **Arreglado.** Las aristas (más de 38°) llevan su normal por tramo; las curvas siguen suaves. Perfiles nuevos con curvas Catmull-Rom, cordones redondos y peana con canto, bisel, cavidad y cordón. |
| P3 | Sin fieltro debajo. | **Arreglado.** Fieltro verde mate (1,3 mm), se ve como un filo oscuro al ras del tablero. |
| P4 | El alfil se confundía con un peón grande: sin corte en la mitra. | **Arreglado.** Mitra más alta y apuntada, con la ranura diagonal (pintada por el sombreador) del lado de la cámara. |
| P5 | La cruz del rey quedaba de canto a la cámara: se leía como una «F» o una «t». | **Arreglado.** Cruz patada con canto redondo, siempre de frente a la cámara. Desde arriba: rey = cruz, dama = anillo de puntas con perla. |
| P6 | La corona de la dama eran bolas sueltas flotando sobre el borde. | **Arreglado.** Ocho puntas que nacen del borde, cada una con su perla, y botón arriba. |
| P7 | Las almenas de la torre eran cajas. | **Arreglado.** Cuatro trozos del mismo anillo con bisel arriba. |
| P8 | Materiales de plástico: boj muy barnizado y saturado, todas las piezas con la misma veta, reflejo blanco fuerte. | **Arreglado.** Boj satinado y menos naranja, veta a lo largo de la pieza y anillos en lo que mira arriba, poro que varía el brillo, «semilla» por pieza (ninguna veta igual, tono ±3 %); ébano pulido; borde (rim) más suave en las blancas. Mármol, metal y laca con micro-variación. |

## Animaciones (2D y 3D comparten la lógica)

| # | Fallo | Estado |
|---|---|---|
| A1 | Cada jugada: 0,2 s en línea recta con frenado brusco y un saltito fijo; robótico, sin peso. | **Arreglado.** Avance con curva de peso (arranca y frena suave), duración según distancia (0,22 s una casilla, 0,32 s siete), arco que crece con la distancia, inclinación hacia donde va y asentamiento: se aplasta un poco, rebota y se balancea (las ligeras más que las pesadas). En 2D la pieza sube, crece y su sombra se separa. |
| A2 | El caballo se deslizaba como las demás. | **Arreglado.** Salta (arco alto, 0,62 casillas). |
| A3 | Enroque: rey y torre salían a la vez y se atravesaban. | **Arreglado.** El rey va primero y suena al llegar; la torre sube casi recta, pasa por encima del rey (arco de techo plano) y se posa con el sonido del enroque. Probado: nunca se cruzan a la misma altura. |
| A4 | Captura: la atacante entraba en la capturada y después esta se rompía. | **Arreglado.** La capturada se rompe al recibir el golpe (82 % del recorrido), suena en ese instante y sus trozos salen empujados hacia donde iba la atacante, que cae sobre los restos con un asentamiento más fuerte. |
| A5 | Promoción: el peón se cambiaba de golpe por la dama. | **Arreglado.** El peón sube girando y se encoge; la pieza nueva aparece girando, crece de más y se asienta; chispas doradas y, en 3D, un fogonazo de luz dorada. |
| A6 | Jaque: en 3D el rey no reaccionaba. | **Arreglado.** El rey tiembla al recibirlo (2D y 3D) y en 3D su borde late en rojo mientras dura el jaque (además de la casilla). |
| A7 | Mate en 3D: el rey caía siempre hacia el mismo lado, atravesando a las piezas vecinas. | **Arreglado.** Cae hacia una casilla libre (primero de lado, para que se vea), mirando también la de más allá; si no hay sitio se queda recostado. La caída duda, acelera como algo que vuelca y rebota dos veces (también en 2D). |
| A8 | La cámara lenta del mate terminaba con un corte seco. | **Arreglado.** El tiempo vuelve a su paso en 0,35 s. |
| A9 | Arrastre en 3D: la pieza saltaba de golpe a su altura y su sombra no cambiaba. | **Arreglado.** Sube en 0,12 s; sombra de contacto suave bajo toda pieza en el aire, más grande y más clara cuanto más sube. Al soltar en su destino cae desde la mano y se asienta. |
| A10 | Soltar en una casilla inválida: volvía en línea recta sin más. | **Arreglado.** Vuelve por el aire, se posa y hace un «no» (sacudida corta), con el sonido de jugada inválida. |
| A11 | Trozos de la captura: cubos iguales, grandes, que quedaban rodando mucho rato. | **Arreglado.** Astillas (cuñas y lajas) de tamaños distintos, rebote amortiguado, giran menos al tocar el tablero y se apagan antes. |

## Cámara y luz (3D)

| # | Fallo | Estado |
|---|---|---|
| C1 | En el mate y en capturas cerca del borde, el acercamiento cortaba la fila de cerca: la imagen 3D lleva un margen que en la partida queda fuera de la ventana. | **Arreglado.** El encuadre y los acercamientos usan solo la parte visible de la imagen y respetan las esquinas del tablero y la copa de las piezas de las filas de los extremos. |
| C2 | El fundido de los bordes de la imagen 3D (14 %) oscurecía las columnas a y h y la fila 8. | **Arreglado.** 6 %, con el tablero a 6,5 % del borde. |
| C3 | La fila del fondo (negras) quedaba casi negra en la penumbra. | **Arreglado.** Cono de la lámpara algo más abierto y suave, más luz ambiente y contraluz frío más fuerte: se lee en los cuatro materiales. |
| C4 | La órbita con la rueda apretada iba a saltos; el mando no podía girar la cámara. | **Arreglado.** Órbita suave (ratón y palanca derecha del mando, con zona muerta); doble clic con la rueda vuelve suave a su sitio. |
| C6 | El rey en jaque se teñía entero de rosa. | **Arreglado.** Solo el borde late en rojo. |
| C7 | En el mate el rey caía hacia la cámara y se veía sobre todo su base como un disco negro. | **Arreglado.** Prefiere caer de lado o hacia el fondo; hacia la cámara es lo último. |
| C8 | Primer cuadro de la vista 3D con un fogonazo de luz en el centro del tablero (el precalentado de efectos). | **Arreglado.** Todo lo del precalentado, también la luz, se dibuja bajo la mesa. |
| C5 | Cambiar 2D↔3D era un corte. | **Arreglado.** Fundido de 0,4 s; al pasar a 3D la cámara empieza desde arriba (como el 2D) y baja a su sitio. Sin fundido en modo sobrio o sin animaciones. |

## Interfaz

| # | Fallo | Estado |
|---|---|---|
| U1 | Revisión en 1280×720: la lista de jugadas quedaba en un renglón cortado (la gráfica y el detalle se comían el alto). | **Arreglado.** Gráfica que cede alto en ventanas bajas, lista con mínimo de tres renglones y detalle que se desplaza si no cabe; nada empuja el tablero fuera. |
| U2 | Partida en 1280×720: la lista de jugadas en un solo renglón. | **Arreglado.** Mínimo dos renglones. |
| U3 | La pista «Arrastra la pieza…» tapaba las letras de las columnas. | **Arreglado.** Va debajo del marco. |

## Sonido

| # | Fallo | Estado |
|---|---|---|
| S1 | Un solo golpe por pieza y material (solo cambiaba el tono ±3 %): en una partida larga sonaba a máquina. | **Arreglado.** Tres versiones de cada golpe (mover, capturar, enroque) con otros modos y otro chasquido; nunca la misma dos veces seguidas; tono ±4 % y volumen −1,5…+0,5 dB. |
| S2 | La captura sonaba al final del recorrido, después del contacto. | **Arreglado.** Suena en el impacto, con la rotura. |
| S3 | Enroque: el golpe sonaba antes de que se movieran las piezas. | **Arreglado.** El sonido del enroque (dos golpes) suena al posarse la torre. |

## Pantallas grandes

| # | Fallo | Estado |
|---|---|---|
| G1 | 4K: no se pudo probar en una pantalla 4K real (la ventana se recorta al monitor del portátil, 1920×1080). | **Cerrado en la 0.7.1** (ver abajo): probado con ventana de 3840×2160 simulada en las pruebas y con escala simulada en capturas. |

## Rendimiento (RTX 4060 portátil, 1600×900, `bash tools/medir_3d.sh`)

| Calidad | Antes (fps · peor cuadro) | Después (fps · peor cuadro) | Cuadros de más de 20 ms |
|---|---|---|---|
| Baja | 1287 · 17,9 ms | 1061 · 15,2 ms | 0 |
| Media | 777 · 6,6 ms | 569 · 2,9 ms | 0 |
| Alta | 532 · 4,9 ms | 403 · 3,7 ms | 0 |
| Ultra | 344 · 4,4 ms | 272 · 5,8 ms | 0 |

**Justificado:** bajan los fps medios (piezas con más detalle, sombras de contacto, sombreador de veta), pero ningún
cuadro pasa de 20 ms y en alta sobra para 144 Hz. El peor cuadro de baja (la jugada 6 de la exhibición) ya estaba y
es menor. El 2D no usa la GPU de más: sin 3D no se crea nada 3D (el mismo camino de antes).

Vídeo después: `docs/pulido/despues/3d/octava3d.mp4`. Antes: `docs/pulido/antes/3d/octava3d.mp4`.

## Revisión de Codex

Ocho rondas de `ia revisa` (Codex gpt-6.2-sol): cada hallazgo P2/P3 se arregló con su prueba en `tests/test_pulido.gd`
(animaciones que se pisaban al volver a agarrar una pieza, enroques de Chess960, promoción cortada, cámara lenta que
quedaba puesta, fundido que dejaba pasar clics, duración de las jugadas con el reloj corriendo, orejas y hocico del
caballo al hacer clic, variantes de sonido). Veredicto final: **APROBADO**.

Quedó anotado (P3): las tapas laterales de las almenas de la torre conservaban la esquina del bisel de arriba y la malla
quedaba abierta en ese borde. **Arreglado en la 0.7.1** (ver abajo).

## 0.7.1 — continuar en 3D, guía de inicio y pantallas que llevan al tablero (11 dic 2026)

Fallo que encontró Juan en la 0.7.0: al **continuar una partida en 3D** el tablero se veía lejano y corrido y las piezas
no se podían mover. Se reprodujo con una copia de su perfil (nunca sobre el real) y ventana de verdad.

| # | Fallo | Causa | Estado |
|---|---|---|---|
| C1 | Continuar en 3D: tablero lejano, corrido y borroso; los clics no caen en las piezas. | Al continuar, los textos ya escritos (aviso y lista de jugadas) estiran un instante la fila: el hueco del tablero mide más que la ventana (lado 1304), luego vuelve a 928. Al achicar, la caja que muestra la imagen 3D se quedaba con el tamaño grande (un `SubViewportContainer` nunca mide menos que su imagen): imagen de 1106 px en una caja de 1555, o sea escala falsa para la cámara y para el ratón. | **Arreglado** (`tablero_3d.gd`): primero se achica la imagen, luego la caja, y cada cuadro se comprueba que caja e imagen coinciden. |
| C2 | La cámara no volvía a encuadrar si el tablero cambiaba de sitio sin cambiar de tamaño. | Solo se reencuadraba al cambiar el lado. | **Arreglado**: se reencuadra cuando cambia la zona visible. |
| C3 | El hueco del tablero podía pedir más que la ventana (todas las pantallas con tablero). | Se usaba el tamaño del marco tal cual, también en el instante en que está estirado. | **Arreglado**: `Tablero.hueco_de` lo limita a la pantalla (partida, menú, ajustes, estudio, mis partidas, revisión). |
| C4 | Al cerrar el programa la partida daba por caído al motor y lo volvía a arrancar (objetos sin soltar al salir). | La raíz cierra el motor y la partida lo veía «muerto». | **Arreglado**: bandera `cerrando`. |
| C5 | La guía de inicio no salía en un perfil con partidas guardadas de versiones viejas. | `mostrar_al_abrir` la daba por vista si había partidas. | **Arreglado**: sale siempre que el perfil no la haya terminado; «Volver a ver la guía de inicio» en Ajustes. |
| C6 | 1280×720 (y la ventana mínima, 1100×700): en «Partida nueva» el botón «Empezar» quedaba cortado y «Volver» fuera de la ventana; con una partida a medias el menú tampoco cabía. | El menú no se adaptaba a ventanas bajas. | **Arreglado** (`pantalla_menu.gd`): márgenes y cabecera se achican (o la cabecera se quita) antes que las opciones, y si aun así no caben, se deslizan. |
| C7 | 1280×720: la pista «Arrastra la pieza…» quedaba cortada por abajo. | Se ponía siempre debajo del marco. | **Arreglado**: sube lo justo para verse entera. |
| C8 | 1280×720: el rótulo de la exhibición del menú se salía por la derecha («…París 1858»). | Letra fija. | **Arreglado**: la letra baja hasta que cabe. |
| C9 | Las herramientas (capturas, humo, medida) dejaban la música sin soltar al cerrar la mitad de las veces (`ObjectDB instances leaked`). Ya pasaba en la 0.7.0. | El controlador de sonido de mentira (`--audio-driver Dummy`) no llega a soltar las pistas. | **Arreglado**: las herramientas usan el sonido real pero callado (`-- --silencio`); 0 avisos en 9 corridas seguidas. |
| P3 | Bisel de las almenas de la torre (malla abierta). | La tapa lateral tenía cuatro puntos y el anillo, cinco. | **Arreglado**: la tapa sigue el perfil con su bisel; prueba que cuenta que cada arista la comparten dos caras. |
| G1 | 4K sin probar. | — | **Arreglado y probado**: pruebas con ventana de 3840×2160: a 100 %, menú, ajustes, revisión y partida continuada en 2D y 3D; a 130 % y 200 %, la partida continuada en 3D (encuadre, nitidez y mover con ratón); la imagen 3D se dibuja a los píxeles reales (nítida con la interfaz agrandada). «Tamaño de la interfaz» llega ahora a 150, 175 y 200 %, y la primera vez se elige solo según el alto de la pantalla (4K → 200 %). Capturas con escala simulada: a 100 % en 4K todo cabe y encuadra, pero la letra queda pequeña; por eso el arranque a 200 %. |
| T1 | La prueba «la captura rompe al tocar» fallaba a ratos sin cambios (también en la 0.7.0 limpia). | Su tope (0,6 casillas) era menor que lo que da el propio diseño en un viaje de cuatro casillas (0,65–0,76 según el cuadro). | **Arreglado**: tope 0,8 (las piezas ya se tocan), explicado en la prueba. |
| T2 | `test_entrada` (arrastre en la partida) fallaba en la tanda de pruebas que seguía a unas capturas en 3D. | Las capturas y las pruebas comparten perfil (`logs/appdata`); la opción nueva `OCTAVA_VISTA_3D=1` dejaba el 3D puesto y esa prueba apunta con las cuentas del tablero plano. | **Arreglado**: las capturas devuelven la vista a como estaba y la prueba fija el 2D ella misma. Comprobado con el perfil en 3D: 253/253. |
| R1 | (Codex) El humo, corrido a mano con el perfil real, saltaría la guía y movería una pieza en la partida del jugador. | No comprobaba la carpeta de datos. | **Arreglado**: se aborta si la carpeta de datos no es el perfil que siembra `tools/exportar.sh` (bajo `logs/` y con su marca `perfil_de_humo.txt`). |
| R2 | (Codex) A 200 % en la ventana mínima (1100×700) quedan 550 puntos de ancho y el tablero del menú no cabe. | La escala se aplicaba tal cual. | **Arreglado**: el tamaño aplicado es el elegido sin pasar de lo que la ventana aguanta (nunca menos sitio que 1100×700 a 100 %); se recalcula al cambiar la ventana. |
| R3 | (Codex) El humo daba por buena la respuesta del rival si la partida terminaba; la guía completa «pasaba» sin Stockfish. | Comprobaciones blandas. | **Arreglado**: el rival tiene que haber jugado; sin motor la prueba falla. Las pruebas nuevas, que escriben y borran partidas y la guía, se niegan a correr fuera del perfil de pruebas. |
| M1 | Con mando (o flechas), en la pregunta «¿Rendirte?» no se llegaba de «Seguir jugando» a «Sí, me rindo»: el foco saltaba al tablero. Ya pasaba en versiones anteriores; lo destapó la prueba de la guía al navegar con la cruceta de verdad (pedido de Codex) en vez de tomar el foco a la fuerza. | El tablero, que también recibe el foco, envuelve los botones del cartel y el motor lo elegía como «vecino de la izquierda». | **Arreglado** (`pantalla_partida.gd`): los botones de la pregunta y del cartel del final dicen a mano quién está junto a quién; en la pregunta el foco no sale de ella. |
| M2 | Con mando, en la revisión no había ningún botón enfocado: la cruceta no llegaba a «¿Por qué?», «Reproducir» ni a salir (en la guía, «Mi ruta»). | Nadie tomaba el foco al abrir. | **Arreglado** (`pantalla_revision.gd`): con mando se enfoca el botón de avanzar (el de salir en la guía); si se venía con ratón, el primer toque de cruceta pone el foco. Con teclado no se enfoca nada: las flechas siguen pasando jugadas. |

**Recorrido con capturas** (`bash tools/capturas.sh`, 53 pantallas cada vez): 2D a 1600×900, 3D a 1600×900, 3D a 1280×720 y
3D con escala 0,5 en 1920×1080 (así se acomoda una pantalla 4K a 100 %). Variables nuevas: `OCTAVA_VISTA_3D=1` y
`OCTAVA_ESCALA`. Miradas una a una: menú, partida nueva, partida, contra rival, Chess960, Armagedón, mano y cerebro,
revisión, mis partidas, ajustes, aprender, puzzles, aperturas, lecciones, finales y escalera. Salieron C6, C7 y C8; lo
demás cabe y encuadra. Muestras en `docs/pulido/0.7.1/`.

**Pruebas nuevas**: `tests/test_continuar.gd` (19: continuar en 2D y 3D con guardados de la 0.6.0 y la 0.7.0, con clic,
arrastre, teclado y mando; cambio de vista; animación a medias; cada camino a la partida; tres tamaños de ventana y
4K; menú en ventanas bajas) y `tests/test_guia_completa.gd` (5: la guía entera con motor real, 3D y 2D, ratón y mando).
Con el código de la 0.7.0, 6 de las primeras 9 fallan. El humo del exportado continúa una partida en 3D con un clic
real, comprueba el encuadre y mueve una pieza.

## 0.7.2 — caballo con volumen, nitidez, ambiente y revisión animada (11 dic 2026)

| # | Qué se veía | Qué se hizo |
|---|---|---|
| H1 | El caballo 3D era plano: de frente o desde arriba casi desaparecía. | Piezas esculpidas CC0 (Poly Haven) como «Clásicas»; las torneadas quedan como alternativa con el caballo nuevo. `0.7.2/caballo_antes_despues.jpg` |
| H2 | Bordes de píxel en el tablero 3D (casillas, filete, marcas) y bloques en calidad baja. | Cortes suavizados en el sombreador, escala 1 siempre, FXAA/SMAA + MSAA, anisotrópico, mipmaps, sombras más finas. `0.7.2/nitidez_200_antes_despues.png` |
| H3 | Fondo negro alrededor del tablero 3D. | Ambientes «Estudio» y «Sala de piedra» (y «Sin fondo»), con polvo en la luz y el fondo del programa a juego. `0.7.2/fondos.jpg`, `fondo_calidades.jpg`, `fondo_temas_de_tablero.jpg` |
| H4 | En la revisión las piezas saltaban de una posición a otra. | La pieza viaja al pasar de jugada (adelante y atrás, 2D y 3D), sin cola. `0.7.2/revision_2d_tiras.jpg`, `revision_3d_tiras.jpg` |

Detalle en `docs/PROGRESO.md` (sección 0.7.2).
