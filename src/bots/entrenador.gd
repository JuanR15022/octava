class_name Entrenador
extends RefCounted
## El entrenador de la partida de practica: despues de cada jugada de la persona dice que tan buena fue ("buena
## jugada", "imprecision", "error"). ES AYUDA, y por eso solo existe cuando el jugador la enciende en Ajustes y la
## partida no cuenta para su nivel; la pantalla lo deja escrito mientras esta activo. Nunca dice cual era la mejor.
## Usa su propio Stockfish a toda su fuerza (otro proceso), aparte del que hace de rival.

## media_jugada: indice (desde 0) de la jugada juzgada. clase: Medida.Clase.
signal juicio(media_jugada: int, clase: int)

const NODOS: int = 150000

var motor: MotorUci
var _fen: String = Posicion.FEN_INICIAL
## Evaluacion de la posicion tras n medias jugadas, vista por quien mueve: {"cp"} o {"mate"}, y "mejor" (uci).
var _evals: Dictionary = {}
var _cola: Array[Dictionary] = []
var _en_curso: Dictionary = {}
var _ultima: Dictionary = {}


func iniciar(ruta: String) -> bool:
	motor = MotorUci.new()
	if not motor.iniciar(ruta):
		motor = null
		return false
	motor.opcion("Threads", 1)
	motor.opcion("Hash", 32)
	motor.info.connect(_al_info)
	motor.mejor_jugada.connect(_al_mejor)
	return true


func cerrar() -> void:
	if motor != null:
		motor.cerrar()
		motor = null


## "es_960": la partida es de Chess960 y el enroque le llega al motor como "rey a la torre" (siempre se dice, para
## que tras una partida de Chess960 vuelva a las reglas clasicas).
func nueva(fen_inicial: String, es_960: bool = false) -> void:
	_fen = fen_inicial
	rebobinar(-1)
	if motor != null:
		motor.opcion("UCI_Chess960", es_960)
		motor.nueva_partida()


## Olvida lo que sabia de las posiciones posteriores a la media jugada n (al deshacer).
func rebobinar(n: int) -> void:
	for clave: Variant in _evals.keys():
		if int(clave) > n:
			_evals.erase(clave)
	_cola.clear()
	if not _en_curso.is_empty():
		_en_curso["descartar"] = true


## Mira la posicion a la que se llego tras esas jugadas. "juzgar": la ultima la hizo la persona y hay que decir que
## tan buena fue. "fin": "" si la partida sigue, "mate" si esa jugada dio mate, "tablas" si la dejo en tablas.
func mirar(ucis: PackedStringArray, juzgar: bool, fin: String = "") -> void:
	var n: int = ucis.size()
	if fin == "mate":
		_guardar(n, {"mate": 0, "mejor": ""}, juzgar, ucis)
		return
	if fin == "tablas":
		_guardar(n, {"cp": 0, "mejor": ""}, juzgar, ucis)
		return
	_cola.append({"n": n, "ucis": ucis, "juzgar": juzgar})
	_seguir()


func procesar() -> void:
	if motor != null:
		motor.procesar()


func _seguir() -> void:
	if motor == null or not _en_curso.is_empty() or _cola.is_empty():
		return
	_en_curso = _cola.pop_front()
	_ultima = {}
	motor.buscar(_fen, _en_curso["ucis"], "nodes %d" % NODOS)


func _al_info(datos: Dictionary) -> void:
	if int(datos.get("multipv", 1)) == 1 and str(datos.get("cota", "")).is_empty():
		_ultima = datos


func _al_mejor(uci: String) -> void:
	var pedido: Dictionary = _en_curso
	_en_curso = {}
	if not pedido.is_empty() and not bool(pedido.get("descartar", false)) and not _ultima.is_empty():
		var nota: Dictionary = {"mejor": uci}
		if _ultima.has("mate"):
			nota["mate"] = int(_ultima["mate"])
		else:
			nota["cp"] = int(_ultima.get("cp", 0))
		_guardar(int(pedido["n"]), nota, bool(pedido["juzgar"]), pedido["ucis"])
	_seguir()


func _guardar(n: int, nota: Dictionary, juzgar: bool, ucis: PackedStringArray) -> void:
	_evals[n] = nota
	if not juzgar or n < 1 or not _evals.has(n - 1):
		return
	var previa: Dictionary = _evals[n - 1]
	juicio.emit(n - 1, clase_de(previa, nota, ucis[n - 1]))


## La clase de una jugada a partir de la evaluacion de antes (de quien la hizo) y la de despues (del rival).
static func clase_de(antes: Dictionary, despues: Dictionary, jugada_uci: String) -> int:
	var ganar_antes: float = Medida.ganar(antes)
	var ganar_despues: float = 100.0 - Medida.ganar(despues)
	var perdida: float = maxf(0.0, ganar_antes - ganar_despues) / 100.0
	return Medida.clase_por_perdida(perdida, jugada_uci == str(antes.get("mejor", "")))


## Lo que el entrenador dice de esa jugada. Solo nombra la jugada hecha; nunca la que habia que hacer.
static func frase(clase: int, san: String) -> String:
	var clave: String = "CAL_BUENA"
	if clase == Medida.Clase.MEJOR:
		clave = "CAL_MEJOR"
	elif clase == Medida.Clase.IMPRECISION:
		clave = "CAL_IMPRECISION"
	elif clase == Medida.Clase.ERROR:
		clave = "CAL_ERROR"
	elif clase == Medida.Clase.ERROR_GRAVE:
		clave = "CAL_ERROR_GRAVE"
	return str(TranslationServer.translate(clave)) % san


static func color(clase: int) -> Color:
	return Estilo.COLOR_CLASE[clampi(clase, 0, Estilo.COLOR_CLASE.size() - 1)]
