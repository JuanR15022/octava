class_name Puzzles
extends RefCounted
## Los puzzles de tactica. Son un subconjunto de la base de lichess (dominio publico, CC0; ver datos/LICENCIAS.md):
## 1.000 por cada tramo de 100 puntos, de 400 a 2.700. Cada fila: id, FEN, jugadas en UCI, nivel y temas.
## Como en lichess, la primera jugada de la lista la hace el rival y a partir de ahi resuelve el jugador.

const CARPETA: String = "res://datos/puzzles"
const TRAMO_MINIMO: int = 400
const TRAMO_MAXIMO: int = 2700
## Temas que se ofrecen para practicar (nombre en la base -> clave del texto TEMA_<...>).
const TEMAS: Array[String] = ["", "mateIn1", "mateIn2", "mateIn3", "fork", "pin", "skewer", "discoveredAttack",
	"hangingPiece", "sacrifice", "deflection", "attraction", "backRankMate", "smotheredMate", "trappedPiece",
	"promotion", "defensiveMove", "quietMove", "zugzwang", "endgame", "rookEndgame", "pawnEndgame", "opening",
	# Mas temas de la misma base (los que tienen bastantes ejercicios).
	"kingsideAttack", "queensideAttack", "exposedKing", "attackingF2F7", "advancedPawn", "discoveredCheck", "doubleCheck",
	"clearance", "intermezzo", "capturingDefender", "interference", "xRayAttack", "mateIn4", "bishopEndgame",
	"knightEndgame", "queenEndgame"]

static var _tramos: Dictionary = {}


static func clave_de_tema(tema: String) -> String:
	return "TEMA_TODOS" if tema.is_empty() else "TEMA_" + tema.to_upper()


static func tramo_de(nivel: int) -> int:
	@warning_ignore("integer_division")
	return clampi(nivel / 100 * 100, TRAMO_MINIMO, TRAMO_MAXIMO)


static func _tramo(tramo: int) -> Array:
	if not _tramos.has(tramo):
		var filas: Array = []
		var archivo: FileAccess = FileAccess.open("%s/%04d.tsv" % [CARPETA, tramo], FileAccess.READ)
		while archivo != null and not archivo.eof_reached():
			var campos: PackedStringArray = archivo.get_line().split("\t")
			if campos.size() >= 5:
				filas.append(campos)
		_tramos[tramo] = filas
	return _tramos[tramo]


static func _de_fila(campos: PackedStringArray) -> Dictionary:
	return {"id": campos[0], "fen": campos[1], "ucis": campos[2].split(" ", false), "nivel": int(campos[3]),
		"temas": campos[4].split(" ", false)}


static func cuantos() -> int:
	var total: int = 0
	for tramo: int in range(TRAMO_MINIMO, TRAMO_MAXIMO + 100, 100):
		total += _tramo(tramo).size()
	return total


## Un puzzle cercano al nivel del jugador, del tema pedido ("" = cualquiera) y que no haya resuelto ya.
## Si no queda ninguno cerca, abre el abanico de niveles; si los resolvio todos, repite. {} si no hay datos.
static func elegir(nivel: int, tema: String, hechos: Dictionary, azar: RandomNumberGenerator) -> Dictionary:
	var centro: int = tramo_de(nivel)
	for repetir: bool in [false, true]:
		for ancho: int in [100, 300, 600, 2400]:
			var candidatos: Array = []
			for tramo: int in range(maxi(TRAMO_MINIMO, centro - ancho + 100), mini(TRAMO_MAXIMO, centro + ancho - 100) + 100, 100):
				for campos: PackedStringArray in _tramo(tramo):
					if not repetir and hechos.has(campos[0]):
						continue
					if not tema.is_empty() and not (" " + campos[4] + " ").contains(" " + tema + " "):
						continue
					candidatos.append(campos)
			if not candidatos.is_empty():
				return _de_fila(candidatos[azar.randi_range(0, candidatos.size() - 1)])
	return {}


## El puzzle del dia: el mismo para todos ese dia, de dificultad media, y distinto cada dia.
static func del_dia(dia: int) -> Dictionary:
	var tramo: int = 1000 + posmod(dia, 8) * 100
	var filas: Array = _tramo(tramo)
	if filas.is_empty():
		return {}
	@warning_ignore("integer_division")
	return _de_fila(filas[posmod(dia / 8 * 37 + 11, filas.size())])


## "" si todas las jugadas del puzzle son legales; si no, el motivo.
static func validar(puzzle: Dictionary) -> String:
	var p: Posicion = Posicion.desde_fen(str(puzzle["fen"]))
	if p == null:
		return "FEN no valido en " + str(puzzle["id"])
	var ucis: PackedStringArray = puzzle["ucis"]
	if ucis.size() < 2 or ucis.size() % 2 != 0:
		return "numero de jugadas raro en " + str(puzzle["id"])
	for uci: String in ucis:
		var j: int = Notacion.de_uci(p, uci)
		if j == Posicion.JUGADA_NULA:
			return "jugada ilegal %s en %s" % [uci, str(puzzle["id"])]
		p.hacer(j)
	return ""
