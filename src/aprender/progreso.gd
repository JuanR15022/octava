class_name Progreso
extends RefCounted
## Lo que el jugador lleva aprendido: nivel de puzzles, rachas, cartas de repaso, sus errores, logros.
## Vive en un solo archivo (user://aprender.json), escrito de forma atomica por Guardado. El "hoy" llega de fuera
## (Repaso.hoy()) para que las rachas y los repasos se puedan probar sin esperar dias.

const NIVEL_INICIAL: int = 1000
const NIVEL_MINIMO: int = 400
const NIVEL_MAXIMO: int = 2790
const MAXIMO_ERRORES: int = 200

static var ruta: String = "user://aprender.json"
static var _datos: Dictionary = {}
static var _cargado: bool = false


static func _base() -> Dictionary:
	return {
		"version": 1, "nivel": NIVEL_INICIAL, "resueltos": 0, "fallados": 0, "seguidos": 0, "mejor_seguidos": 0,
		"racha": 0, "mejor_racha": 0, "ultimo_dia": 0, "hechos": {}, "diario_dia": 0, "diario_hecho": false,
		"diarios": 0, "cartas": {}, "errores": [], "corregidos": 0, "logros": {}, "lecciones": {}, "finales": {},
		"temas": {},
	}


## Los datos, leidos del disco la primera vez. Lo que falte (archivo viejo o danado) toma su valor inicial.
static func datos() -> Dictionary:
	if not _cargado:
		_cargado = true
		_datos = _base()
		var leido: Variant = Guardado.leer_json(ruta, null)
		if leido is Dictionary:
			var base: Dictionary = _base()
			for clave: Variant in leido:
				if base.has(clave) and typeof(base[clave]) == typeof(_normal((leido as Dictionary)[clave], base[clave])):
					_datos[clave] = _normal((leido as Dictionary)[clave], base[clave])
	return _datos


## JSON devuelve todos los numeros con decimales: los que son enteros vuelven a serlo.
static func _normal(valor: Variant, modelo: Variant) -> Variant:
	if modelo is int and valor is float:
		return int(valor)
	return valor


static func guardar() -> bool:
	return Guardado.escribir_json(ruta, datos())


## Olvida lo cargado (para las pruebas, o tras cambiar la ruta).
static func reiniciar(nueva_ruta: String = "") -> void:
	if not nueva_ruta.is_empty():
		ruta = nueva_ruta
	_cargado = false
	_datos = {}


static func numero(clave: String) -> int:
	return int(datos().get(clave, 0))


## Cuantos dias seguidos lleva, vista desde hoy: si ayer no hizo nada, la racha ya se rompio.
static func racha_viva(hoy: int) -> int:
	return numero("racha") if numero("ultimo_dia") >= hoy - 1 else 0


## Cualquier ejercicio hecho hoy cuenta para la racha de dias.
static func tocar_racha(hoy: int) -> void:
	var d: Dictionary = datos()
	var ultimo: int = numero("ultimo_dia")
	if ultimo == hoy:
		return
	d["racha"] = numero("racha") + 1 if ultimo == hoy - 1 else 1
	d["ultimo_dia"] = hoy
	d["mejor_racha"] = maxi(numero("mejor_racha"), numero("racha"))


## Lo que cambia el nivel al resolver o fallar un puzzle de cierto nivel (formula Elo; al principio se mueve mas
## para encontrar pronto el nivel del jugador).
static func cambio_de_nivel(nivel: int, nivel_puzzle: int, acierto: bool, jugados: int) -> int:
	var esperado: float = 1.0 / (1.0 + pow(10.0, float(nivel_puzzle - nivel) / 400.0))
	var k: float = 48.0 if jugados < 20 else 24.0
	return roundi(k * ((1.0 if acierto else 0.0) - esperado))


## Anota un puzzle terminado. Solo el primer intento cuenta para el nivel ("con_nivel").
static func anotar_puzzle(id: String, nivel_puzzle: int, acierto: bool, hoy: int, con_nivel: bool = true) -> int:
	var d: Dictionary = datos()
	var cambio: int = 0
	if con_nivel:
		cambio = cambio_de_nivel(numero("nivel"), nivel_puzzle, acierto, numero("resueltos") + numero("fallados"))
		d["nivel"] = clampi(numero("nivel") + cambio, NIVEL_MINIMO, NIVEL_MAXIMO)
	if acierto:
		d["resueltos"] = numero("resueltos") + 1
		d["seguidos"] = numero("seguidos") + 1
		d["mejor_seguidos"] = maxi(numero("mejor_seguidos"), numero("seguidos"))
		(d["hechos"] as Dictionary)[id] = 1
	else:
		d["fallados"] = numero("fallados") + 1
		d["seguidos"] = 0
		# Tambien queda anotado como visto (con 0): asi no vuelve a salir enseguida ni se cuenta dos veces.
		if not (d["hechos"] as Dictionary).has(id):
			(d["hechos"] as Dictionary)[id] = 0
	tocar_racha(hoy)
	return cambio


## Suma el resultado de un puzzle a la cuenta de cada uno de sus temas (la ruta de aprendizaje la usa para medir
## el avance por tema y encontrar el que mas se falla).
static func anotar_temas(temas: Array, acierto: bool) -> void:
	var cuentas: Dictionary = datos()["temas"]
	for tema: Variant in temas:
		var nombre: String = str(tema)
		var cuenta: Dictionary = cuentas[nombre] if cuentas.get(nombre) is Dictionary else {"a": 0, "f": 0}
		var campo: String = "a" if acierto else "f"
		cuenta[campo] = int(cuenta.get(campo, 0)) + 1
		cuentas[nombre] = cuenta


## Aciertos (x) y fallos (y) a la primera en ese tema.
static func tema(nombre: String) -> Vector2i:
	var cuenta: Variant = (datos()["temas"] as Dictionary).get(nombre)
	if cuenta is Dictionary:
		return Vector2i(int((cuenta as Dictionary).get("a", 0)), int((cuenta as Dictionary).get("f", 0)))
	return Vector2i.ZERO


## Verdadero si ese puzzle se resolvio a la primera alguna vez.
static func hecho(id: String) -> bool:
	return int((datos()["hechos"] as Dictionary).get(id, 0)) == 1


## Verdadero si ese puzzle ya salio, se resolviera o no.
static func visto(id: String) -> bool:
	return (datos()["hechos"] as Dictionary).has(id)


static func diario_hecho(hoy: int) -> bool:
	return numero("diario_dia") == hoy and bool(datos()["diario_hecho"])


static func anotar_diario(hoy: int) -> void:
	if diario_hecho(hoy):
		return
	var d: Dictionary = datos()
	d["diario_dia"] = hoy
	d["diario_hecho"] = true
	d["diarios"] = numero("diarios") + 1
	tocar_racha(hoy)


# --- Cartas de repaso (lineas de apertura y errores propios) ---

static func carta(clave: String) -> Dictionary:
	var cartas: Dictionary = datos()["cartas"]
	return cartas[clave] if cartas.has(clave) and cartas[clave] is Dictionary else {}


static func calificar(clave: String, acierto: bool, hoy: int) -> Dictionary:
	var anterior: Dictionary = carta(clave)
	if anterior.is_empty():
		anterior = Repaso.nueva(hoy)
	var nueva: Dictionary = Repaso.calificar(anterior, acierto, hoy)
	(datos()["cartas"] as Dictionary)[clave] = nueva
	tocar_racha(hoy)
	return nueva


## Claves de las cartas que tocan hoy y empiezan por ese prefijo ("ap:" aperturas, "er:" errores).
static func vencidas(prefijo: String, hoy: int) -> Array[String]:
	var lista: Array[String] = []
	var cartas: Dictionary = datos()["cartas"]
	for clave: Variant in cartas:
		if str(clave).begins_with(prefijo) and cartas[clave] is Dictionary and Repaso.vence(cartas[clave], hoy):
			lista.append(str(clave))
	lista.sort()
	return lista


## Cuantas cartas con ese prefijo se han acertado al menos una vez.
static func aprendidas(prefijo: String) -> int:
	var cuantas: int = 0
	var cartas: Dictionary = datos()["cartas"]
	for clave: Variant in cartas:
		if str(clave).begins_with(prefijo) and cartas[clave] is Dictionary and int((cartas[clave] as Dictionary).get("n", 0)) >= 1:
			cuantas += 1
	return cuantas


# --- Tus errores ---

## Guarda un error de una partida revisada: la posicion, lo que se jugo y lo que era mejor. No repite posiciones.
static func agregar_error(error: Dictionary, hoy: int) -> bool:
	var errores: Array = datos()["errores"]
	var fen: String = str(error.get("fen", ""))
	if fen.is_empty() or str(error.get("mejor", "")).is_empty():
		return false
	for otro: Variant in errores:
		if otro is Dictionary and str((otro as Dictionary).get("fen", "")) == fen:
			return false
	errores.append(error)
	while errores.size() > MAXIMO_ERRORES:
		var viejo: Variant = errores.pop_front()
		if viejo is Dictionary:
			(datos()["cartas"] as Dictionary).erase("er:" + str((viejo as Dictionary).get("fen", "")))
	(datos()["cartas"] as Dictionary)["er:" + fen] = Repaso.nueva(hoy)
	return true


static func errores() -> Array:
	return datos()["errores"]


## Los errores que toca repasar hoy, del mas antiguo al mas nuevo.
static func errores_de_hoy(hoy: int) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for error: Variant in errores():
		if error is Dictionary and Repaso.vence(carta("er:" + str((error as Dictionary).get("fen", ""))), hoy):
			lista.append(error)
	return lista


static func anotar_error(fen: String, acierto: bool, hoy: int) -> void:
	var antes: int = int(carta("er:" + fen).get("n", 0))
	calificar("er:" + fen, acierto, hoy)
	if acierto and antes == 0:
		datos()["corregidos"] = numero("corregidos") + 1


# --- Lecciones, finales y logros ---

static func marcar(grupo: String, clave: String) -> void:
	(datos()[grupo] as Dictionary)[clave] = 1


static func marcado(grupo: String, clave: String) -> bool:
	return (datos()[grupo] as Dictionary).has(clave)


static func cuantos(grupo: String) -> int:
	return (datos()[grupo] as Dictionary).size()
