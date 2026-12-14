# Licencias de las piezas 3D

Todo lo de esta carpeta sale de recursos de **Poly Haven** (https://polyhaven.com), publicados bajo **CC0 1.0 Universal**
(dominio público: https://creativecommons.org/publicdomain/zero/1.0/). Se pueden usar, modificar y redistribuir, también
con fines comerciales, sin condiciones. La atribución es cortesía y está también en `CREDITS.md`.

| Archivo | Origen | Autor | Qué se hizo |
|---|---|---|---|
| `peon.res`, `caballo.res`, `alfil.res`, `torre.res`, `dama.res`, `rey.res` | «Chess Set» — https://polyhaven.com/a/chess_set | Riley Queen | Solo la geometría de cada pieza, escalada a las medidas del juego y girada (`tools/hacer_piezas_3d.gd`). Los materiales (madera, mármol, metal, laca) son los del juego. |
| `relieve.jpg` | mapa de normales de las piezas del mismo juego (1k) | Riley Queen | Copia. |
| `ao.jpg` | canal de oclusión del mapa ARM del mismo juego (1k) | Riley Queen | Canal rojo, en grises. |

`fuente/` guarda lo bajado (glTF recortado a la geometría, `.bin` y los dos mapas); Godot no lo importa ni lo exporta
(`.gdignore`). Para rehacer: `Godot --headless --path . --script tools/hacer_piezas_3d.gd`.
