# Auditoría de video — 0.8.1 (12 dic 2026)

Codex revisó las grabaciones de la ronda de Claude, con 21 capturas por vista. Se decodificaron los cuatro MP4 completos y se revisaron las secuencias de los 4757 cuadros en mosaicos, con ampliaciones del enroque y de la transición a revisión. Se escucharon las pistas completas por separado. La herramienta de esta sesión no admite reproducción directa de MP4. El análisis se hizo sobre las grabaciones existentes, anteriores al arreglo V6. La cadencia fija de Movie Maker no mide el rendimiento en vivo.

Los archivos `logs/av081/control_astro/*.csv` registran tiempo, brillo y cambio entre cuadros. Los 1231 cuadros de Estudio, 1231 de Sala de piedra, 1152 de 2D y 1143 del recorrido se corresponden con pistas de 41,03 s, 41,03 s, 38,40 s y 38,10 s. En los tres videos de eventos, los picos del enroque corto aparecen a 18,88 y 18,94 s, los del largo a 20,41 y 20,47 s y los de la revisión a 37,28 y 37,38 s. Son picos de señal, con una resolución de 5 ms. La prueba del juego verifica la altura al sonar cada pieza con clic y arrastre, y el golpe doble con la animación apagada.

## Cómo se grabó

- RTX 4060 con ventana propia y perfil aislado (`logs/appdata`), Movie Maker a 30 fps y 1600×900, **con sonido** (el MP4
  ahora conserva la pista).
- `bash tools/medir_3d.sh --video <carpeta> estudio|sala|2d` (nuevo) recorre los eventos de `docs/pulido/AUDITORIA.md`:
  mover peón, caballo y dama de lejos; capturas de peón, dama, caballo, alfil, torre y con el rey; los dos enroques; al
  paso; promoción; jaque; mate con el rey que cae; arrastre a una casilla inválida y arrastre válido; revisión animada
  adelante y atrás con captura y enroque; y cambio 2D↔3D.
- `bash tools/medir_3d.sh --video <carpeta>` (sin ambiente) graba el recorrido habitual: menú, partida, tableros, mate y revisión.
- Grabaciones auditadas: `logs/av081/estudio4`, `sala4`, `plano4` (2D) y `recorrido_claude4`, cada uno con su `octava3d.mp4`.
  Los segundos de abajo son de esos videos. Los eventos empiezan en: mover peón 0,30 s · caballo 1,63 · dama 2,97 · captura
  de peón 4,70 · de dama 7,03 · de caballo 9,37 · de alfil 11,70 · de torre 14,03 · con el rey 16,37 · enroque corto 18,70 ·
  largo 20,23 · al paso 21,77 · promoción 24,10 · jaque 26,03 · mate 27,97 · arrastre inválido 31,80 · válido 33,73 ·
  revisión 35,37–38,90 · 3D→2D 39,17 · 2D→3D 39,97 (`EVENTO` y `VISTA` en cada `.log`).

## Lo encontrado

| # | Video y segundo | Qué pasa | Estado |
|---|---|---|---|
| V1 | Recorrido, 30,90 s (un cuadro) | Destello blanco al pasar del mate a la revisión: el fondo leía durante un cuadro la imagen 3D de la pantalla ya liberada. | **Arreglado** (Codex, `src/principal.gd`): al cambiar de pantalla se suelta la imagen antes de quitar la vieja. En `recorrido_claude4` no hay saltos de brillo salvo los cambios de tablero pedidos (mármol en 18,37 s y vuelta en 19,63 s). |
| V2 | Recorrido, 30,90 s (`logs/av081/recorrido3`, cuadro 927) | Las 32 piezas de la revisión 3D nacían amontonadas en el centro durante el primer cuadro. | **Arreglado** (Codex, `tablero_3d.gd`): cada malla se coloca antes de entrar al árbol y fuerza su transformación. Prueba: `test_vista3d.gd / test_las_mallas_entran_en_su_casilla_desde_el_primer_cuadro`. |
| V3 | Recorrido, 30,90–31,03 s (`logs/av081/recorrido_claude`, cuadros 927–931) | Arreglado V2, en el primer cuadro de la revisión 3D seguía apareciendo un bloque de madera clara en el centro del tablero, y durante unos cuadros más un punto blanco. Venía del **precalentado**, que rompe un peón y lanza chispas bajo la mesa para preparar los sombreadores. Como se creaba desde una llamada diferida, sus trozos y partículas se dibujaban un cuadro sin la transformación al día, en el origen, que es el centro del tablero. Además, el suelo físico (un plano sin fin a ras del tablero) empujaba los trozos hacia arriba. [Antes y después](revision_3d_primer_cuadro.jpg). | **Arreglado** (Claude, `tablero_3d.gd`): `_fijar()` fuerza la transformación de todo lo que crean la rotura y el destello. Eso sirve también para las capturas de verdad, que se lanzan desde un Tween. El precalentado nace ya bajo la mesa, con los trozos quietos y sin colisión. Se comprobó quitando el precalentado: sin él, el bloque y el punto no salían. Prueba: `test_vista3d.gd / test_el_precalentamiento_no_asoma_sobre_el_tablero`, que falla sin el arreglo. En `recorrido_claude4`, los cuadros 926–931 salen limpios. |
| V4 | Estudio, Sala y 2D, 18,70–20,0 s | Enroque: el segundo golpe sonaba unos 110 ms tarde. Ver AUDIO.md, A9. | **Arreglado** (Codex). |
| V5 | Todos | Herramienta: la revisión pedía índices mayores que la última jugada del mate y repetía la misma posición. El fundido 3D→2D se cortaba al salir y el MP4 se quedaba sin sonido. | **Arreglado** (Codex, `principal.gd`, `medir_3d.sh`, `vitrina_obra.gd`). |
| V6 | Recorrido, 30,90 → 30,93 s | El primer cuadro de la revisión 3D usa un encuadre más abierto y al cuadro siguiente salta al normal. Dura un cuadro (33 ms). | **Corregido en el código.** En `pantalla_revision.gd` se centra el tablero antes de que el cambio de tamaño encuadre la cámara. A 1600 × 900 la zona calculada antes del primer proceso medía 721 × 721 en vez de 915 × 900. Con el cambio coincide desde el principio. Prueba headless `test_revision_encuadrada_antes_del_primer_cuadro`. Falta una nueva toma con GPU para confirmar el resultado visual. |
| V7 | Estudio y Sala, 31,47 s | Corte seco entre el tablero del mate y el del arrastre. | **Justificado.** La herramienta cambia de tablero de prueba; en el juego no ocurre. |

El cuadro oscuro de salida a 40,97 s en Estudio y Sala y a 38,37 s en 2D coincide con el desmontaje de la escena de prueba. El aumento de brillo a 21,87 s en ambos ambientes coincide con la captura al paso. En Sala también se detecta durante la captura del caballo a 9,47 s.

## Observaciones de las grabaciones

- **Mover** (0,30–4,6 s): arranque y frenado suaves, el caballo salta y hay asentamiento. No hay piezas que floten ni que atraviesen el tablero.
- **Capturas** (4,70–18,6 s): la víctima se rompe al contacto y los trozos salen hacia donde iba la atacante. El primer golpe suena entre 0,10 y 0,11 s después del inicio de cada captura, en los tres videos.
- **Enroques** (18,70–21,7 s): el rey llega primero y la torre pasa por encima sin cruzarse a la misma altura. Suena un golpe en cada aterrizaje.
- **Promoción** (24,10–25,9 s): el peón sube girando, sale la dama con chispas y fogonazo, y la cámara se acerca y vuelve.
- **Jaque y mate** (26,03–31,4 s): el rey tiembla y en el mate cae hacia una casilla libre, con cámara lenta y regreso suave.
- **Arrastre** (31,80–35,3 s): la pieza sube a la mano. Si se suelta en una casilla inválida vuelve por el aire y hace un «no» con su sonido; si la casilla es válida, se posa en f3.
- **Revisión animada** (35,37–38,9 s): la pieza viaja adelante y atrás en capturas y enroques, sin acercamientos de cámara.
- **2D↔3D** (39,17 y 39,97 s): fundido de unos 0,2 s, sin saltos de cámara.
- **Estudio y Sala de piedra** se comportan igual. En la Sala, el borde ya no se ve (0.8.1).
- El primer golpe de cada evento llega en el mismo instante en las tres grabaciones (2D, Estudio y Sala); el sonido no depende del ambiente.
