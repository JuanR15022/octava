class_name AperturasIdeas
extends RefCounted
## Las aperturas principales con su idea, escrita para OCTAVA (no viene de la base de lichess).
## Cada una: clave, nombre exacto que le da la tabla a su linea, bando que la "juega" (0 blancas, 1 negras) y la
## linea de referencia, que es la que se entrena. Los textos (nombre e idea) estan en i18n/aprender.csv con las
## claves AP_<CLAVE>_N y AP_<CLAVE>_I. Las ideas hablan de planes, no de casillas sueltas.

const LISTA: Array[Dictionary] = [
	{"clave": "italiana", "nombre": "Italian Game", "bando": 0, "linea": "e4 e5 Nf3 Nc6 Bc4"},
	{"clave": "giuoco_piano", "nombre": "Italian Game: Classical Variation, Giuoco Pianissimo", "bando": 0, "linea": "e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d3"},
	{"clave": "dos_caballos", "nombre": "Italian Game: Two Knights Defense", "bando": 1, "linea": "e4 e5 Nf3 Nc6 Bc4 Nf6"},
	{"clave": "fegatello", "nombre": "Italian Game: Two Knights Defense, Fried Liver Attack", "bando": 0, "linea": "e4 e5 Nf3 Nc6 Bc4 Nf6 Ng5 d5 exd5 Nxd5 Nxf7"},
	{"clave": "evans", "nombre": "Italian Game: Evans Gambit", "bando": 0, "linea": "e4 e5 Nf3 Nc6 Bc4 Bc5 b4"},
	{"clave": "espanola", "nombre": "Ruy Lopez", "bando": 0, "linea": "e4 e5 Nf3 Nc6 Bb5"},
	{"clave": "espanola_cerrada", "nombre": "Ruy Lopez: Closed", "bando": 0, "linea": "e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5 Bb3 d6 c3 O-O"},
	{"clave": "berlinesa", "nombre": "Ruy Lopez: Berlin Defense", "bando": 1, "linea": "e4 e5 Nf3 Nc6 Bb5 Nf6"},
	{"clave": "espanola_cambio", "nombre": "Ruy Lopez: Exchange Variation", "bando": 0, "linea": "e4 e5 Nf3 Nc6 Bb5 a6 Bxc6 dxc6"},
	{"clave": "escocesa", "nombre": "Scotch Game", "bando": 0, "linea": "e4 e5 Nf3 Nc6 d4 exd4 Nxd4"},
	{"clave": "cuatro_caballos", "nombre": "Four Knights Game", "bando": 0, "linea": "e4 e5 Nf3 Nc6 Nc3 Nf6"},
	{"clave": "petrov", "nombre": "Petrov's Defense", "bando": 1, "linea": "e4 e5 Nf3 Nf6 Nxe5 d6 Nf3 Nxe4"},
	{"clave": "philidor", "nombre": "Philidor Defense", "bando": 1, "linea": "e4 e5 Nf3 d6 d4"},
	{"clave": "gambito_rey", "nombre": "King's Gambit", "bando": 0, "linea": "e4 e5 f4"},
	{"clave": "vienesa", "nombre": "Vienna Game", "bando": 0, "linea": "e4 e5 Nc3"},
	{"clave": "siciliana", "nombre": "Sicilian Defense", "bando": 1, "linea": "e4 c5"},
	{"clave": "siciliana_abierta", "nombre": "Sicilian Defense: Modern Variations, Main Line", "bando": 0, "linea": "e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3"},
	{"clave": "najdorf", "nombre": "Sicilian Defense: Najdorf Variation", "bando": 1, "linea": "e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6"},
	{"clave": "dragon", "nombre": "Sicilian Defense: Dragon Variation", "bando": 1, "linea": "e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 g6"},
	{"clave": "scheveningen", "nombre": "Sicilian Defense: Scheveningen Variation", "bando": 1, "linea": "e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 e6"},
	{"clave": "sveshnikov", "nombre": "Sicilian Defense: Lasker-Pelikan Variation", "bando": 1, "linea": "e4 c5 Nf3 Nc6 d4 cxd4 Nxd4 Nf6 Nc3 e5"},
	{"clave": "taimanov", "nombre": "Sicilian Defense: Taimanov Variation", "bando": 1, "linea": "e4 c5 Nf3 e6 d4 cxd4 Nxd4 Nc6"},
	{"clave": "alapin", "nombre": "Sicilian Defense: Alapin Variation", "bando": 0, "linea": "e4 c5 c3"},
	{"clave": "siciliana_cerrada", "nombre": "Sicilian Defense: Closed, Fianchetto Variation", "bando": 0, "linea": "e4 c5 Nc3 Nc6 g3"},
	{"clave": "smith_morra", "nombre": "Sicilian Defense: Smith-Morra Gambit", "bando": 0, "linea": "e4 c5 d4 cxd4 c3"},
	{"clave": "francesa", "nombre": "French Defense", "bando": 1, "linea": "e4 e6 d4 d5"},
	{"clave": "francesa_avance", "nombre": "French Defense: Advance Variation", "bando": 0, "linea": "e4 e6 d4 d5 e5 c5 c3"},
	{"clave": "winawer", "nombre": "French Defense: Winawer Variation", "bando": 1, "linea": "e4 e6 d4 d5 Nc3 Bb4"},
	{"clave": "tarrasch_francesa", "nombre": "French Defense: Tarrasch Variation", "bando": 0, "linea": "e4 e6 d4 d5 Nd2"},
	{"clave": "francesa_cambio", "nombre": "French Defense: Exchange Variation", "bando": 0, "linea": "e4 e6 d4 d5 exd5 exd5"},
	{"clave": "caro_kann", "nombre": "Caro-Kann Defense", "bando": 1, "linea": "e4 c6 d4 d5"},
	{"clave": "caro_avance", "nombre": "Caro-Kann Defense: Advance Variation", "bando": 0, "linea": "e4 c6 d4 d5 e5 Bf5"},
	{"clave": "caro_clasica", "nombre": "Caro-Kann Defense: Classical Variation", "bando": 1, "linea": "e4 c6 d4 d5 Nc3 dxe4 Nxe4 Bf5"},
	{"clave": "escandinava", "nombre": "Scandinavian Defense: Main Line", "bando": 1, "linea": "e4 d5 exd5 Qxd5 Nc3 Qa5"},
	{"clave": "alekhine", "nombre": "Alekhine Defense", "bando": 1, "linea": "e4 Nf6 e5 Nd5 d4 d6"},
	{"clave": "pirc", "nombre": "Pirc Defense", "bando": 1, "linea": "e4 d6 d4 Nf6 Nc3 g6"},
	{"clave": "moderna", "nombre": "Modern Defense", "bando": 1, "linea": "e4 g6 d4 Bg7"},
	{"clave": "gambito_dama", "nombre": "Queen's Gambit", "bando": 0, "linea": "d4 d5 c4"},
	{"clave": "gambito_dama_aceptado", "nombre": "Queen's Gambit Accepted", "bando": 1, "linea": "d4 d5 c4 dxc4"},
	{"clave": "gambito_dama_rehusado", "nombre": "Queen's Gambit Declined: Normal Defense", "bando": 1, "linea": "d4 d5 c4 e6 Nc3 Nf6"},
	{"clave": "eslava", "nombre": "Slav Defense", "bando": 1, "linea": "d4 d5 c4 c6"},
	{"clave": "semieslava", "nombre": "Semi-Slav Defense", "bando": 1, "linea": "d4 d5 c4 c6 Nf3 Nf6 Nc3 e6"},
	{"clave": "londres", "nombre": "Queen's Pawn Game: London System", "bando": 0, "linea": "d4 d5 Nf3 Nf6 Bf4"},
	{"clave": "colle", "nombre": "Queen's Pawn Game: Colle System", "bando": 0, "linea": "d4 d5 Nf3 Nf6 e3 e6 Bd3"},
	{"clave": "catalana", "nombre": "Catalan Opening", "bando": 0, "linea": "d4 Nf6 c4 e6 g3"},
	{"clave": "nimzoindia", "nombre": "Nimzo-Indian Defense", "bando": 1, "linea": "d4 Nf6 c4 e6 Nc3 Bb4"},
	{"clave": "india_dama", "nombre": "Queen's Indian Defense", "bando": 1, "linea": "d4 Nf6 c4 e6 Nf3 b6"},
	{"clave": "bogoindia", "nombre": "Bogo-Indian Defense", "bando": 1, "linea": "d4 Nf6 c4 e6 Nf3 Bb4+"},
	{"clave": "india_rey", "nombre": "King's Indian Defense: Normal Variation", "bando": 1, "linea": "d4 Nf6 c4 g6 Nc3 Bg7 e4 d6"},
	{"clave": "grunfeld", "nombre": "Grünfeld Defense", "bando": 1, "linea": "d4 Nf6 c4 g6 Nc3 d5"},
	{"clave": "benoni", "nombre": "Benoni Defense: Modern Variation", "bando": 1, "linea": "d4 Nf6 c4 c5 d5 e6"},
	{"clave": "benko", "nombre": "Benko Gambit", "bando": 1, "linea": "d4 Nf6 c4 c5 d5 b5"},
	{"clave": "holandesa", "nombre": "Dutch Defense", "bando": 1, "linea": "d4 f5"},
	{"clave": "trompowsky", "nombre": "Trompowsky Attack", "bando": 0, "linea": "d4 Nf6 Bg5"},
	{"clave": "budapest", "nombre": "Indian Defense: Budapest Gambit", "bando": 1, "linea": "d4 Nf6 c4 e5"},
	{"clave": "inglesa", "nombre": "English Opening", "bando": 0, "linea": "c4"},
	{"clave": "inglesa_simetrica", "nombre": "English Opening: Symmetrical Variation", "bando": 1, "linea": "c4 c5"},
	{"clave": "inglesa_siciliana_invertida", "nombre": "English Opening: King's English Variation", "bando": 1, "linea": "c4 e5"},
	{"clave": "reti", "nombre": "Réti Opening", "bando": 0, "linea": "Nf3 d5 c4"},
	{"clave": "ataque_indio_rey", "nombre": "King's Indian Attack", "bando": 0, "linea": "Nf3 d5 g3"},
	{"clave": "bird", "nombre": "Bird Opening", "bando": 0, "linea": "f4"},
	{"clave": "larsen", "nombre": "Nimzo-Larsen Attack", "bando": 0, "linea": "b3"},
]

## Extensiones de las líneas principales. Las ramas empiezan en la posición que deja el prefijo indicado.
const GUIADAS: Dictionary = {
	"gambito_dama": ["d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7", 3, "dxc4 Nf3 Nf6 e3"],
	"gambito_dama_aceptado": ["d4 d5 c4 dxc4 Nf3 Nf6 e3 e6 Bxc4 c5", 4, "e3 Nf6 Bxc4"],
	"gambito_dama_rehusado": ["d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7 e3 O-O", 6, "cxd5 exd5"],
	"espanola": ["e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7", 5, "Nf6 O-O Nxe4 d4"],
	"italiana": ["e4 e5 Nf3 Nc6 Bc4 Bc5 O-O Nf6 d3 d6", 5, "Nf6 d3 Bc5"],
	"najdorf": ["e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6 Be3 e5 Nb3 Be6", 10, "Bg5 e6 f4 Be7"],
	"alapin": ["e4 c5 c3 Nf6 e5 Nd5 d4 cxd4 Nf3", 3, "d5 exd5 Qxd5 d4"],
	"francesa": ["e4 e6 d4 d5 e5 c5 c3 Nc6 Nf3", 4, "Nc3 Nf6 e5 Nfd7"],
	"caro_kann": ["e4 c6 d4 d5 e5 Bf5 Nf3 e6 Be2 c5", 4, "Nc3 dxe4 Nxe4 Bf5"],
	"londres": ["d4 d5 Nf3 Nf6 Bf4 c5 e3 Nc6 Nbd2", 5, "e6 e3 c5 c3"],
	"catalana": ["d4 Nf6 c4 e6 g3 d5 Bg2 Be7 Nf3 O-O O-O", 7, "dxc4 Nf3 a6 O-O"],
	"eslava": ["d4 d5 c4 c6 Nf3 Nf6 Nc3 dxc4 a4 Bf5", 6, "e3 Bf5 Nc3 e6"],
	"india_rey": ["d4 Nf6 c4 g6 Nc3 Bg7 e4 d6 Nf3 O-O Be2 e5", 8, "f3 O-O Be3"],
	"nimzoindia": ["d4 Nf6 c4 e6 Nc3 Bb4 e3 O-O Bd3 d5", 6, "Qc2 O-O a3 Bxc3+ Qxc3"],
	"escocesa": ["e4 e5 Nf3 Nc6 d4 exd4 Nxd4 Nf6 Nxc6 bxc6 e5", 7, "Bc5 Be3 Qf6 c3"],
	"inglesa": ["c4 e5 Nc3 Nf6 g3 d5 cxd5 Nxd5 Bg2", 1, "c5 Nc3 Nc6 g3 g6"],
}
## Media jugada definitoria de cada ficha, dentro de su línea principal.
const MOMENTO_CLAVE: Dictionary = {
	"gambito_dama": 2, "gambito_dama_aceptado": 8, "gambito_dama_rehusado": 6,
	"espanola": 4, "italiana": 4, "najdorf": 9, "alapin": 2, "francesa": 5,
	"caro_kann": 5, "londres": 4, "catalana": 6, "eslava": 3,
	"india_rey": 11, "nimzoindia": 5, "escocesa": 4, "inglesa": 0,
}


static func texto_nombre(apertura: Dictionary) -> String:
	return TranslationServer.translate("AP_%s_N" % str(apertura["clave"]).to_upper())


static func texto_idea(apertura: Dictionary) -> String:
	return TranslationServer.translate("AP_%s_I" % str(apertura["clave"]).to_upper())


static func linea_guiada(apertura: Dictionary) -> String:
	var guia: Array = GUIADAS.get(apertura["clave"], [])
	return str(apertura["linea"]) if guia.is_empty() else str(guia[0])


static func alternativa(apertura: Dictionary) -> Array:
	var guia: Array = GUIADAS.get(apertura["clave"], [])
	if not guia.is_empty():
		return [guia[1], guia[2]]
	return []


static func plan(apertura: Dictionary) -> String:
	var clave: String = str(apertura["clave"])
	return TranslationServer.translate("AP_%s_PLAN" % clave.to_upper()) if GUIADAS.has(clave) else ""


## La jugada, la respuesta y la idea siguiente se comprueban en el tablero antes de mostrarlas.
static func explicar_paso(p: Posicion, j: int, siguientes: PackedStringArray, letras: String,
		clave: String = "", indice: int = -1) -> String:
	var h: Dictionary = PorQue.hechos(p, j, siguientes, {}, letras)
	if MOMENTO_CLAVE.has(clave) and indice == int(MOMENTO_CLAVE[clave]) and bool(h["valido"]):
		var texto: String = TranslationServer.translate("AP_%s_CLAVE" % clave.to_upper()) % str(h["san"])
		return texto if PorQue.validar(texto, h) else PorQue.explicar_buena(h)
	return PorQue.explicar_buena(h)


static func por_clave(clave: String) -> Dictionary:
	for apertura: Dictionary in LISTA:
		if str(apertura["clave"]) == clave:
			return apertura
	return {}


## La apertura curada que mejor corresponde a un nombre de la tabla: la de nombre mas largo que sea su comienzo.
## "Sicilian Defense: Najdorf Variation, English Attack" -> la Najdorf; "Sicilian Defense: Kan Variation" -> la Siciliana.
static func para(nombre_tabla: String) -> Dictionary:
	var mejor: Dictionary = {}
	var largo: int = -1
	for apertura: Dictionary in LISTA:
		var nombre: String = apertura["nombre"]
		if (nombre_tabla == nombre or nombre_tabla.begins_with(nombre + ":") or nombre_tabla.begins_with(nombre + ",")) \
				and nombre.length() > largo:
			mejor = apertura
			largo = nombre.length()
	return mejor


## Nombre en el idioma del jugador de un trozo de nombre de la tabla ("Sicilian Defense"), si esta entre las curadas.
static func nombre_de_familia(trozo: String) -> String:
	for apertura: Dictionary in LISTA:
		if str(apertura["nombre"]) == trozo:
			return texto_nombre(apertura)
	return ""
