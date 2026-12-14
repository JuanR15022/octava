# Licencias de los ambientes de la vista 3D

Todo lo de esta carpeta sale de recursos de **Poly Haven** (https://polyhaven.com), publicados bajo **CC0 1.0 Universal**
(dominio público: https://creativecommons.org/publicdomain/zero/1.0/). Se pueden usar, modificar y redistribuir, también
con fines comerciales, sin condiciones. La atribución es cortesía y está también en `CREDITS.md`.

| Archivo | Origen | Autor | Qué se hizo |
|---|---|---|---|
| `estudio_cielo.exr` | «Fireplace» (HDRI, 1k) — https://polyhaven.com/a/fireplace | Greg Zaal | Reducido a 256×128, desenfocado y con la luz recortada (`tools/hacer_fondos.gd`). |
| `sala_cielo.exr` | «Castle Zavelstein Cellar» (HDRI, 1k) — https://polyhaven.com/a/castle_zavelstein_cellar | Andreas Mischok | Igual. |
| `estudio_mesa_color.jpg`, `_relieve.jpg`, `_rugosidad.jpg` | «Smoked Walnut Veneer» (1k) — https://polyhaven.com/a/smoked_walnut_veneer | Jenelle van Heerden | Copia de color, normales y rugosidad. |
| `sala_mesa_color.jpg`, `_relieve.jpg`, `_rugosidad.jpg` | «Mixed Rock Tiles» (1k) — https://polyhaven.com/a/mixed_rock_tiles | Dimitrios Savva | Copia de color, normales y rugosidad. |

Los libros, la taza, las velas y el polvo se hacen por código en `src/ui/vista3d/fondo_3d.gd` (propios).
`fuente/` guarda lo bajado; Godot no lo importa ni lo exporta (`.gdignore`). Para rehacer:
`Godot --headless --path . --script tools/hacer_fondos.gd`.
