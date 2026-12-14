class_name Aperturas
extends RefCounted
## Las aperturas con nombre. La tabla (datos/aperturas.tsv) sale de la base de lichess, que es de dominio publico
## (CC0); ver datos/LICENCIAS.md. Se reconoce por POSICION, no por orden de jugadas: asi vale tambien al trasponer.

const RUTA: String = "res://datos/aperturas.tsv"
## Para leer los nombres en espanol sin traducir 3.800 lineas a mano: las palabras que se repiten.
const PALABRAS: Dictionary = {
	"Variation": "Variante", "Defense": "Defensa", "Attack": "Ataque", "Gambit": "Gambito", "System": "Sistema",
	"Opening": "Apertura", "Countergambit": "Contragambito", "Game": "Apertura", "Line": "Línea",
}
## Palabras que van en masculino: los adjetivos que las acompanan cambian la "a" final por "o".
const MASCULINAS: Array[String] = ["Ataque", "Gambito", "Sistema", "Contragambito"]
const ADJETIVOS: Dictionary = {
	"Classical": "Clásica", "Modern": "Moderna", "Closed": "Cerrada", "Open": "Abierta", "Exchange": "del Cambio",
	"Advance": "del Avance", "Main": "Principal", "Accepted": "Aceptada", "Declined": "Rehusada", "Old": "Antigua",
	"Accelerated": "Acelerada", "Delayed": "Demorada", "Symmetrical": "Simétrica", "Normal": "Normal",
	"Traditional": "Tradicional", "Positional": "Posicional", "Quiet": "Tranquila", "Orthodox": "Ortodoxa",
	"Fianchetto": "del Fianchetto", "Hungarian": "Húngara", "Polish": "Polaca", "Russian": "Rusa", "Dutch": "Holandesa",
	"French": "Francesa", "English": "Inglesa", "Italian": "Italiana", "Spanish": "Española", "Central": "Central",
	"Anglo-Indian": "Angloindia", "Neo-Classical": "Neoclásica", "Semi-Classical": "Semiclásica",
}
## Familias frecuentes que no estan entre las aperturas con idea propia.
const FAMILIAS: Dictionary = {
	"King's Pawn Game": "Apertura de Peón de Rey", "Queen's Pawn Game": "Apertura de Peón de Dama",
	"King's Pawn": "Apertura de Peón de Rey", "Queen's Pawn": "Apertura de Peón de Dama",
	"King's Indian Defense": "Defensa India de Rey", "Queen's Gambit Declined": "Gambito de Dama Rehusado",
	"Scandinavian Defense": "Defensa Escandinava", "Benoni Defense": "Defensa Benoni", "Indian Defense": "Defensa India",
	"Old Indian Defense": "Defensa India Antigua", "Bishop's Opening": "Apertura de Alfil",
	"Center Game": "Apertura del Centro", "Three Knights Opening": "Apertura de los tres caballos",
	"King's Knight Opening": "Apertura de Caballo de Rey", "Queen's Gambit": "Gambito de Dama",
	"King's Gambit Accepted": "Gambito de Rey Aceptado", "King's Gambit Declined": "Gambito de Rey Rehusado",
	"Two Knights Defense": "Defensa de los dos caballos", "Giuoco Piano": "Giuoco Piano",
	"Zukertort Opening": "Apertura Zukertort", "Main Line": "Línea Principal",
}

static var _filas: Array[PackedStringArray] = []
static var _por_huella: Dictionary = {}
static var _cargado: bool = false
static var _candado: Mutex = Mutex.new()


## Lo que identifica una posicion para la tabla: piezas, turno, enroques y al paso (los 4 primeros campos del FEN).
static func huella(p: Posicion) -> String:
	var campos: PackedStringArray = p.fen().split(" ")
	return " ".join(campos.slice(0, 4))


static func cargar() -> void:
	_candado.lock()
	if _cargado:
		_candado.unlock()
		return
	## El TSV va dentro de la aplicación. Si falta, se usa una tabla vacía sin volver a abrirlo en cada jugada.
	_cargado = true
	var archivo: FileAccess = FileAccess.open(RUTA, FileAccess.READ)
	if archivo == null:
		_candado.unlock()
		return
	var texto: String = archivo.get_as_text()
	for linea: String in texto.split("\n", false):
		var campos: PackedStringArray = linea.trim_suffix("\r").split("\t")
		if campos.size() < 4:
			continue
		_por_huella[campos[3]] = _filas.size()
		_filas.append(campos)
	_candado.unlock()


static func cuantas() -> int:
	cargar()
	return _filas.size()


## {"eco", "nombre", "ucis"} de la apertura de esa posicion, o {} si la posicion no tiene nombre.
static func de_posicion(p: Posicion) -> Dictionary:
	cargar()
	var indice: int = int(_por_huella.get(huella(p), -1))
	if indice < 0:
		return {}
	var fila: PackedStringArray = _filas[indice]
	return {"eco": fila[0], "nombre": fila[1], "ucis": fila[2]}


## La apertura de una partida: el ultimo nombre por el que paso. "jugadas_de_libro" dice hasta que media jugada
## la partida siguio en posiciones conocidas.
static func de_partida(partida: Partida) -> Dictionary:
	cargar()
	var p: Posicion = partida.posicion_inicial()
	if p == null or partida.fen_inicial != Posicion.FEN_INICIAL:
		return {}
	var hallada: Dictionary = {}
	var tope: int = mini(partida.jugadas.size(), 40)
	for i: int in tope:
		p.hacer(partida.jugadas[i])
		var aqui: Dictionary = de_posicion(p)
		if not aqui.is_empty():
			hallada = aqui
			hallada["jugadas_de_libro"] = i + 1
	return hallada


## El nombre de familia: lo que va antes de los dos puntos ("Sicilian Defense: Najdorf Variation" -> "Sicilian Defense").
static func familia(nombre: String) -> String:
	return nombre.get_slice(":", 0).strip_edges()


## El nombre tal como se muestra. En ingles es el de la tabla; en espanol se ordena y traduce lo que se repite
## ("Najdorf Variation" -> "Variante Najdorf"); los apellidos y nombres propios quedan igual.
static func nombre_visible(nombre: String) -> String:
	if TranslationServer.get_locale().begins_with("en") or nombre.is_empty():
		return nombre
	var entera: String = AperturasIdeas.nombre_de_familia(nombre)
	if not entera.is_empty():
		return entera
	var partes: PackedStringArray = PackedStringArray()
	for trozo: String in nombre.split(":"):
		var comas: PackedStringArray = PackedStringArray()
		for parte: String in trozo.split(","):
			comas.append(_parte_visible(parte.strip_edges()))
		partes.append(", ".join(comas))
	return ": ".join(partes)


static func _parte_visible(parte: String) -> String:
	var curada: String = AperturasIdeas.nombre_de_familia(parte)
	if not curada.is_empty():
		return curada
	if FAMILIAS.has(parte):
		return str(FAMILIAS[parte])
	var palabras: PackedStringArray = parte.split(" ")
	if palabras.size() >= 2 and PALABRAS.has(palabras[palabras.size() - 1]):
		var cabeza: String = str(PALABRAS[palabras[palabras.size() - 1]])
		var resto: PackedStringArray = PackedStringArray()
		for palabra: String in palabras.slice(0, palabras.size() - 1):
			var traducida: String = str(ADJETIVOS.get(palabra, palabra))
			if MASCULINAS.has(cabeza) and ADJETIVOS.has(palabra) and traducida.ends_with("a") and not traducida.begins_with("del"):
				traducida = traducida.left(traducida.length() - 1) + "o"
			resto.append(traducida)
		return cabeza + " " + " ".join(resto)
	if ADJETIVOS.has(parte):
		return str(ADJETIVOS[parte])
	return parte
