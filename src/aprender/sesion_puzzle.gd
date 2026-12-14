class_name SesionPuzzle
extends RefCounted
## Un puzzle mientras se resuelve: lleva la posicion, que jugada toca y cuantas veces se fallo. Reglas puras.
## Un puzzle normal empieza con la jugada del rival; uno "directo" (los errores propios) empieza ya en la
## posicion a resolver.

enum Intento { MAL, BIEN, RESUELTO }

var puzzle: Dictionary = {}
var posicion: Posicion
var color: int = 0
var paso: int = 0
var fallos: int = 0
var pistas: int = 0
var resuelto: bool = false
## La jugada con la que el rival abre el puzzle (0 si es directo): la pantalla la anima al empezar.
var previa: int = 0
var _ucis: PackedStringArray = PackedStringArray()


static func nueva(datos: Dictionary) -> SesionPuzzle:
	var sesion: SesionPuzzle = SesionPuzzle.new()
	sesion.puzzle = datos
	sesion._ucis = datos["ucis"]
	sesion.posicion = Posicion.desde_fen(str(datos["fen"]))
	if sesion.posicion == null or sesion._ucis.is_empty():
		return null
	if not bool(datos.get("directo", false)):
		sesion.previa = Notacion.de_uci(sesion.posicion, sesion._ucis[0])
		if sesion.previa == Posicion.JUGADA_NULA:
			return null
		sesion.paso = 1
	sesion.color = sesion.posicion.turno
	return sesion


## La posicion antes de la jugada del rival (para mostrarla y animar esa jugada).
func posicion_de_partida() -> Posicion:
	return Posicion.desde_fen(str(puzzle["fen"]))


## Hace la jugada previa del rival. Se llama una sola vez, al empezar.
func abrir() -> void:
	if previa != 0 and paso == 1 and posicion.fen() == str(puzzle["fen"]):
		posicion.hacer(previa)
		color = posicion.turno


func esperada() -> int:
	if resuelto or paso >= _ucis.size():
		return Posicion.JUGADA_NULA
	return Notacion.de_uci(posicion, _ucis[paso])


## Sin intentos fallidos ni pistas: cuenta como resuelto a la primera.
func limpio() -> bool:
	return fallos == 0 and pistas == 0


## Prueba la jugada del jugador. Si es la buena (o da mate, que siempre vale), queda hecha en la posicion.
func intentar(j: int) -> Intento:
	if resuelto or not posicion.es_legal(j):
		return Intento.MAL
	var buena: bool = j == esperada()
	posicion.hacer(j)
	var es_mate: bool = posicion.legales().is_empty() and posicion.en_jaque(posicion.turno)
	if not buena and not es_mate:
		posicion.deshacer()
		fallos += 1
		return Intento.MAL
	paso += 1
	if es_mate or paso >= _ucis.size():
		resuelto = true
		return Intento.RESUELTO
	return Intento.BIEN


## La respuesta del rival tras un acierto. Devuelve la jugada hecha (para animarla).
func responder() -> int:
	if resuelto or paso >= _ucis.size():
		return Posicion.JUGADA_NULA
	var j: int = Notacion.de_uci(posicion, _ucis[paso])
	if j == Posicion.JUGADA_NULA:
		resuelto = true
		return j
	posicion.hacer(j)
	paso += 1
	if paso >= _ucis.size():
		resuelto = true
	return j
