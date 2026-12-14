# Retratos de los rivales

Los doce rivales son **personajes inventados**: ninguno debe parecerse a una persona real.

El juego busca una ilustración por rival y por expresión en `arte/rivales/<id>/<expresion>.png`
(expresiones: `neutral`, `pensando`, `contento`, `molesto`, `sorprendido`). Si un rival no tiene ilustraciones,
se ve el retrato dibujado por el programa; si le falta una expresión, se usa la neutral.

## Cómo añadirlas

1. Genera las imágenes (cuadradas, 1024 px o más) y déjalas en `arte/rivales/crudo/<id>/<expresion>.png`.
2. `tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tools/preparar_retratos.gd`
   (las recorta y las deja a 384 px en `arte/rivales/<id>/`; dice cuáles faltan).
3. `bash tools/check.sh` y `bash tools/exportar.sh`.
4. Anota en `CREDITS.md` con qué herramienta se generaron y la fecha.

## Estilo común (va igual en todos los pedidos)

> Retrato de busto (cabeza y hombros) de un personaje inventado para un juego de ajedrez, ilustración digital
> pintada, rica y detallada, estilo retrato de personaje de videojuego semirrealista con pincelada visible, luz
> cálida de lámpara desde arriba a la izquierda, fondo liso oscuro tostado con viñeta suave (sin objetos, sin
> texto, sin marco, sin logotipos, sin piezas de ajedrez), mirando a cámara de tres cuartos, encuadre cuadrado
> con la cara centrada y aire sobre la cabeza, sin manos en el cuadro. Paleta cálida (marrones, dorado viejo,
> toques del color de su ropa). No debe parecerse a ninguna persona real ni famosa.

## Personajes

| id | Descripción |
|---|---|
| `nico` | Nico, niño de 9 años, piel clara, pelo castano revuelto, camiseta naranja, mirada inquieta y traviesa |
| `rosa` | Doña Rosa, abuela de 72 años, piel trigueña, pelo blanco recogido en moño, gafas redondas, chal color vino, gesto cariñoso y pícaro |
| `tomas` | Tomás, joven de 19 años, piel morena clara, pelo negro corto, sudadera roja, gesto impaciente y decidido |
| `lucia` | Lucía, estudiante de 16 años, piel clara, pelo castano en coleta, suéter azul verdoso, aplicada y serena |
| `beto` | Beto, hombre de 45 años, piel morena, pelo oscuro rizado, bigote, camisa amarilla mostaza y gorra plana, bromista de café |
| `irene` | Irene, ingeniera de 34 años, piel oscura, pelo negro recogido, gafas de pasta, blusa verde salvia, tranquila y metódica |
| `samuel` | Samuel, taxista de 52 años, piel clara tostada, pelo gris corto, barba de dos días, chaqueta azul, hablador y rápido |
| `valentina` | Valentina, mujer de 24 años, piel trigueña, pelo rojo cobrizo largo, chaqueta negra, mirada competitiva y afilada |
| `ramiro` | Ramiro, profesor de 58 años, piel trigueña, pelo castano con canas, gafas finas, chaqueta de pana marrón, paciente y amable |
| `sofia` | Sofía, mujer de 29 años, piel muy clara, pelo rubio recogido, jersey azul pizarra de cuello alto, fría y concentrada |
| `aurelio` | Don Aurelio, hombre de 76 años, piel trigueña, pelo y barba blancos bien cuidados, chaleco marrón oscuro y corbata, veterano de club con dignidad |
| `elena` | La maestra Elena, mujer de 41 años, piel clara, pelo negro liso en melena corta, vestido granate elegante y un broche dorado pequeño, exigente y elegante | 

## Expresiones

- `neutral`: tranquilo, atento.
- `pensando`: cejas levemente fruncidas, mirada hacia abajo, al tablero.
- `contento`: sonrisa franca.
- `molesto`: fastidiado, labios apretados, sin exagerar.
- `sorprendido`: cejas arriba, ojos abiertos, boca apenas abierta.

Para que sea **la misma persona** en las cinco: genera primero la neutral y úsala como imagen de referencia para
las otras cuatro (misma ropa, mismo peinado, mismo encuadre y fondo; solo cambia la cara).

## Revisión de cada imagen

Ojos simétricos y bien formados, sin manos ni dedos, sin texto, sin artefactos, y la misma persona en las cinco.
La que falle se repite.
