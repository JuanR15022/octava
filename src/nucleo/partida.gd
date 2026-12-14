class_name Partida
extends RefCounted
## Una partida: posicion actual, historial, y cuando y por que termina.

enum Fin {
	EN_JUEGO,
	MATE,
	AHOGADO,
	MATERIAL_INSUFICIENTE,
	REPETICION_QUINTUPLE,  ## automatica
	SETENTA_Y_CINCO,       ## automatica
	REPETICION_TRIPLE,     ## reclamada
	CINCUENTA,             ## reclamada
	ACUERDO,
	RENDICION,
	TIEMPO,
	TIEMPO_SIN_MATERIAL,   ## se cayo la bandera pero al rival solo le queda el rey: tablas
}

var fen_inicial: String = Posicion.FEN_INICIAL
var posicion: Posicion
var jugadas: PackedInt32Array = PackedInt32Array()
## SAN de cada jugada, con letras de PGN.
var sans: PackedStringArray = PackedStringArray()
## Comentario despues de la media jugada N (0 = primera). Aqui viajan [%clk] y [%eval].
var comentarios: Dictionary = {}
var etiquetas: Dictionary = {}
var fin: Fin = Fin.EN_JUEGO
## "*", "1-0", "0-1" o "1/2-1/2".
var resultado: String = "*"
var _claves: PackedStringArray = PackedStringArray()
var _veces: Dictionary = {}


## Partida nueva desde un FEN (por defecto, la posicion inicial). Devuelve null si el FEN no sirve.
static func nueva(fen: String = Posicion.FEN_INICIAL, es_960: bool = false) -> Partida:
	var p: Posicion = Posicion.desde_fen(fen)
	if p == null:
		return null
	if es_960:
		p.ajedrez960 = true
	var partida: Partida = Partida.new()
	partida.posicion = p
	partida.fen_inicial = p.fen()
	partida._anotar_clave()
	partida._evaluar_fin()
	return partida


func turno() -> int:
	return posicion.turno


func terminada() -> bool:
	return fin != Fin.EN_JUEGO


func medias_jugadas() -> int:
	return jugadas.size()


## Juega una jugada legal. Devuelve false (y no cambia nada) si no es legal o la partida ya termino.
func jugar(j: int) -> bool:
	if fin != Fin.EN_JUEGO or not posicion.es_legal(j):
		return false
	sans.append(Notacion.san(posicion, j))
	posicion.hacer(j)
	jugadas.append(j)
	_anotar_clave()
	_evaluar_fin()
	return true


func jugar_san(texto: String) -> bool:
	return jugar(Notacion.de_san(posicion, texto))


func jugar_uci(texto: String) -> bool:
	return jugar(Notacion.de_uci(posicion, texto))


## Retrocede una media jugada. Tambien reabre una partida terminada.
func deshacer() -> bool:
	if jugadas.is_empty():
		return false
	var clave: String = _claves[_claves.size() - 1]
	_veces[clave] = int(_veces[clave]) - 1
	_claves.resize(_claves.size() - 1)
	posicion.deshacer()
	comentarios.erase(jugadas.size() - 1)
	jugadas.resize(jugadas.size() - 1)
	sans.resize(sans.size() - 1)
	fin = Fin.EN_JUEGO
	resultado = "*"
	return true


## Veces que ha aparecido la posicion actual.
func repeticiones() -> int:
	return int(_veces.get(_claves[_claves.size() - 1], 0))


func puede_reclamar_tablas() -> bool:
	return fin == Fin.EN_JUEGO and (repeticiones() >= 3 or posicion.medio_reloj >= 100)


func reclamar_tablas() -> bool:
	if not puede_reclamar_tablas():
		return false
	_cerrar(Fin.REPETICION_TRIPLE if repeticiones() >= 3 else Fin.CINCUENTA, "1/2-1/2")
	return true


func acordar_tablas() -> void:
	if fin == Fin.EN_JUEGO:
		_cerrar(Fin.ACUERDO, "1/2-1/2")


func rendirse(color: int) -> void:
	if fin == Fin.EN_JUEGO:
		_cerrar(Fin.RENDICION, "0-1" if color == Posicion.BLANCO else "1-0")


## Al color indicado se le acabo el tiempo. Si al rival solo le queda el rey, son tablas.
func caer_bandera(color: int) -> void:
	if fin != Fin.EN_JUEGO:
		return
	if posicion.rey_solo(color ^ 1):
		_cerrar(Fin.TIEMPO_SIN_MATERIAL, "1/2-1/2")
	else:
		_cerrar(Fin.TIEMPO, "0-1" if color == Posicion.BLANCO else "1-0")


## La posicion de la que partio la partida, lista para volver a recorrerla. Lleva la marca de Chess960 de la
## partida: la posicion 518 es igual a la clasica y por su FEN sola no se distingue, pero el enroque se le dice
## distinto al motor.
func posicion_inicial() -> Posicion:
	var p: Posicion = Posicion.desde_fen(fen_inicial)
	if p != null:
		p.ajedrez960 = posicion.ajedrez960
	return p


## Color que gano, o -1 si no hay ganador.
func ganador() -> int:
	if resultado == "1-0":
		return Posicion.BLANCO
	if resultado == "0-1":
		return Posicion.NEGRO
	return -1


func _anotar_clave() -> void:
	var clave: String = posicion.clave()
	_claves.append(clave)
	_veces[clave] = int(_veces.get(clave, 0)) + 1


func _evaluar_fin() -> void:
	if posicion.legales().is_empty():
		if posicion.en_jaque(posicion.turno):
			_cerrar(Fin.MATE, "0-1" if posicion.turno == Posicion.BLANCO else "1-0")
		else:
			_cerrar(Fin.AHOGADO, "1/2-1/2")
	elif posicion.material_insuficiente():
		_cerrar(Fin.MATERIAL_INSUFICIENTE, "1/2-1/2")
	elif repeticiones() >= 5:
		_cerrar(Fin.REPETICION_QUINTUPLE, "1/2-1/2")
	elif posicion.medio_reloj >= 150:
		_cerrar(Fin.SETENTA_Y_CINCO, "1/2-1/2")


func _cerrar(motivo: Fin, marcador: String) -> void:
	fin = motivo
	resultado = marcador
