class_name Momentos
extends RefCounted
## Momentos clave de una partida revisada: las medias jugadas donde mas cambio la probabilidad de ganar.
## Sale solo de los numeros del informe del analisis; no inventa nada.

## Cambio minimo (en puntos de probabilidad de ganar) para que una jugada cuente como momento clave.
const MINIMO: float = 12.0
const TOPE: int = 5


## Indices de las medias jugadas clave, en el orden en que pasaron. Se quedan las de mayor cambio.
static func de_informe(informe: Dictionary, tope: int = TOPE) -> PackedInt32Array:
	var candidatas: Array[Vector2] = []
	var jugadas: Array = informe.get("jugadas", [])
	for i: int in jugadas.size():
		var dato: Dictionary = jugadas[i]
		var cambio: float = absf(float(dato.get("ganar_despues", 0.0)) - float(dato.get("ganar_antes", 0.0)))
		if cambio >= MINIMO:
			candidatas.append(Vector2(cambio, i))
	# De mayor a menor cambio; si empatan, la que paso antes.
	candidatas.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x > b.x or (a.x == b.x and a.y < b.y))
	var elegidas: Array[int] = []
	for n: int in mini(tope, candidatas.size()):
		elegidas.append(int(candidatas[n].y))
	elegidas.sort()
	return PackedInt32Array(elegidas)


## El momento clave que sigue a la media jugada actual; al llegar al ultimo vuelve al primero. -1 si no hay.
static func siguiente(momentos: PackedInt32Array, actual: int) -> int:
	if momentos.is_empty():
		return -1
	for i: int in momentos:
		if i > actual:
			return i
	return momentos[0]
