# Auditoría de audio — 0.8.1 (12 dic 2026)

En el relevo de Codex volví a grabar y escuchar la revisión, la lección y el final con la mezcla corregida. Los audios de Windows siguen pendientes. Los tiempos se cuentan desde el principio de cada archivo y están redondeados a centésimas.

## Escucha de las muestras finales

| Muestra | e4 | Ac5 | Lección | Final | Volumen integrado del WAV |
|---|---|---|---|---|---|
| [0,8×](audio/comp80.mp3) | 0,12–4,18 s | 4,87–8,42 s | 9,33–14,75 s | 15,73–24,37 s | −19,3 LUFS |
| [1×](audio/v100.mp3) | 0,27–3,51 s | 4,09–6,92 s | 7,70–12,04 s | 12,91–19,81 s | −18,4 LUFS |
| [1,25×](audio/comp125.mp3) | 0,18–2,77 s | 3,25–5,53 s | 6,22–9,69 s | 10,49–16,02 s | −17,7 LUFS |

Se oye «e cuatro» y después «alfil a ce cinco». Las dos peticiones intermedias no interrumpen la primera frase. Se entiende «captura la que vale más» y se oye completa «la sexta fila de las blancas» en las tres tomas. A 0,8× se percibe algo de resonancia en la voz. A 1,25× se acortan las pausas, sin solapes audibles. En el audio aislado de O-O se oye «enroque corto» desde el inicio. Esa frase se descarta al pasar rápido de jugada.

## Cómo se grabó

Se usaron los MP3 locales de enseñanza y el audio de revisión que ya estaba en el perfil de pruebas. Sin peticiones a ElevenLabs ni voz clonada. El guion local `logs/av081/final_astro.gd` grabó el bus maestro en modo headless con `AudioEffectRecord`. En este modo, tras comprobar el acierto de caché de `decir_fija`, el guion arranca el reproductor del juego con `Voz.ajustar_ritmo`. Pide cuatro jugadas separadas por 0,23 s y luego reproduce una lección y un final. Los WAV, el registro y `enroque.wav` quedan en `logs/av081/control_astro/`. Los intervalos se midieron sobre el audio y el volumen con EBU R128. Los tiempos del registro de peticiones pueden diferir de los del archivo.

## Lo encontrado

| # | Archivo y segundo | Qué pasa | Estado |
|---|---|---|---|
| A1 | `v80.wav` desde 0,0 s y `v125.wav` desde 0,26 s | La velocidad se cambiaba con `pitch_scale`, así que cambiaba también el tono: a 0,8× la voz salía grave y a 1,25× aguda (escuchado por Astra). | **Arreglado.** `Voz.ajustar_ritmo()` (`src/voz/voz.gd`) manda las voces aceleradas o lentas a un bus `VozEstudio` con `AudioEffectPitchShift` a 1/ritmo, que va al bus `Voz`, así que el volumen de voz sigue mandando. A 1× no pasa por el efecto. Astra notó un ligero timbre metálico en los extremos. Prueba: `test_voz.gd / test_ritmos_de_voz_conservan_los_indices_guardados`. |
| A2 | — | El ajuste llegaba hasta 1,12× y el traspaso pide escuchar a 1,25×. | **Agregado.** Opción «1,25×» en Ajustes (`AJ_VOZ_125`, es y en). Los índices guardados de antes (0 a 3) conservan su velocidad. |
| A3 | `v100.wav` 0,18–3,43 s y 4,00 s | Al pasar rápido por cuatro jugadas no hay voces encimadas: termina la frase de e4 y sigue la última pedida, Ac5. Las dos intermedias se descartan, como se diseñó en la 0.8.0. A 0,8× la segunda frase entra a los 5,24 s (`comp.log`). | Correcto, sin cambios. |
| A4 | Tres WAV finales | La diferencia entre los extremos es 1,6 LU. En la prueba anterior, −19,7 y −18,0 LUFS diferían en 1,7 LU. El informe anterior indicaba 1,2 LU al comparar solo con 1×. | Corregida la comparación. |
| A5 | Los 443 MP3 de `sonido/ensenanza/` | Volumen de las frases fijas entre −22,2 y −17,6 LUFS, con mediana de −19,6 y entre −20,7 y −18,3 del 5 al 95 %. Ninguna se aparta más de 3 LU de la mediana. | Correcto. |
| A6 | Cortes | En las cinco grabaciones, los silencios de más de 0,25 s duran entre 0,25 y 0,98 s y caen entre frases o en comas. No apareció ninguno más largo dentro de una frase. Por medición no se puede descartar un corte más breve, pero Astra no marcó cortes al escuchar. El final de cada pista de la revisión se funde (`_suavizar_final`). | Correcto. |
| A7 | Tres tomas y `enroque.wav` desde 0 s | Se entienden las casillas y el enroque en las frases escuchadas. | Correcto en estas muestras. |
| A8 | `helena.wav` y `sapi32-*.wav`, 0 s útiles | Windows enumera Helena y Sabina, pero ambas fallaron también al sintetizar en memoria con SAPI (0x80045040). WinRT devolvió `Internal Speech Error`. El juego omite el respaldo del sistema en modo headless y con perfil aislado. | Pendiente de escucha en una sesión normal. El respaldo es automático. Codex corrigió por `ia avisa` su indicación anterior de buscar un selector. |
| A9 | Golpes de las piezas en los videos (ver VIDEO.md) | Enroque: el golpe del rey sonaba unos 110 ms después de que aterrizara la torre, porque el sonido de enroque traía los dos golpes juntos. | **Arreglado** (Codex): cada pieza suena al posarse, en 2D y 3D. Sin animación se conserva el doble golpe. Prueba: `test_pulido.gd / test_enroque_suena_al_posarse_cada_pieza`. |
| A10 | Captura de dama | El sonido de romper la dama se fabricaba otra vez cuando la atacante no era una dama, en el instante del impacto. | **Arreglado** (Codex): la clave de `capturar_dama` es siempre la de la dama, ya precargada. El primer «mover» de peón se precarga antes que las fanfarrias. Prueba: `test_pulido.gd / test_captura_de_dama_reutiliza_el_sonido_precargado`. |
| A11 | Al recrear Voz con el canal existente | Se duplicaba el canal y podía ajustarse un efecto distinto del que sonaba. | Corregido en `src/voz/voz.gd`. La prueba `test_ritmo_reutiliza_el_bus_y_el_efecto` falló antes y pasó después. |
