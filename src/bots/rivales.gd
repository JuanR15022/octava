class_name Rivales
extends RefCounted
## La escalera: doce rivales inventados, del que apenas aprende a la maestra. Ninguno imita a una persona real.
## Cada uno tiene su fuerza, sus aperturas de cabecera, su manera de usar el tiempo, su voz (siempre de las
## estandar) y sus frases (i18n: RIV_<ID>_<MOMENTO>). Los de 1100 a 1900 juegan con Maia sobre Lc0, que elige
## como elegiria una persona de ese nivel; sin Maia instalado juegan con Stockfish limitado ("nivel").
## Los niveles son orientativos hasta que se calibren con torneos (docs/PLAN.md, seccion 14-B).

## La duda sobre el nivel de un rival al contar una partida (Glicko): son fijos, asi que es pequena.
const DESVIACION: float = 60.0
const MOMENTOS: Array[String] = ["DESC", "SALUDO", "OTRA_VEZ", "JAQUE", "CAPTURA", "GANA", "PIERDE", "TABLAS"]

const ITALIANA: String = "e2e4 e7e5 g1f3 b8c6 f1c4 f8c5"
const ESPANOLA: String = "e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6"
const ESCOCESA: String = "e2e4 e7e5 g1f3 b8c6 d2d4 e5d4 f3d4"
const GAMBITO_REY: String = "e2e4 e7e5 f2f4"
const SICILIANA: String = "e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6"
const FRANCESA: String = "e2e4 e7e6 d2d4 d7d5"
const CARO_KANN: String = "e2e4 c7c6 d2d4 d7d5"
const ESCANDINAVA: String = "e2e4 d7d5 e4d5 d8d5 b1c3 d5a5"
const GAMBITO_DAMA: String = "d2d4 d7d5 c2c4 e7e6 b1c3 g8f6"
const ESLAVA: String = "d2d4 d7d5 c2c4 c7c6"
const INDIA_REY: String = "d2d4 g8f6 c2c4 g7g6 b1c3 f8g7 e2e4 d7d6"
const LONDRES: String = "d2d4 d7d5 c1f4 g8f6 e2e3"
const LONDRES_INDIA: String = "d2d4 g8f6 c1f4"
const HOLANDESA: String = "d2d4 f7f5"
const INGLESA: String = "c2c4 e7e5 b1c3 g8f6"

## "blancas" y "negras": sus aperturas de cabecera segun el color que lleve. "nivel": el de src/bots/nivel.gd con Stockfish (el unico motor de los tres primeros y de la ultima, y el
## respaldo de los demas). "maia": la red. "ritmo": cuanto tarda en mover respecto a lo normal. "capricho":
## cada cuanto se sale de su jugada mas natural. Retrato: piel, pelo, ropa, fondo, peinado y accesorio.
const LISTA: Array[Dictionary] = [
	{"id": "nico", "nombre": "Nico", "elo": 600, "nivel": 1, "voz": "charlie", "ritmo": 0.5, "blancas": [GAMBITO_REY], "negras": [ITALIANA],
		"piel": "e8b796", "pelo": "5a3a22", "ropa": "d9793b", "fondo": "3f5d4a", "peinado": 4, "accesorio": 2},
	{"id": "rosa", "nombre": "Doña Rosa", "elo": 800, "nivel": 2, "voz": "lily", "ritmo": 1.3, "blancas": [ITALIANA], "negras": [ITALIANA],
		"piel": "d9a47e", "pelo": "d8d4cc", "ropa": "8c4a63", "fondo": "5a4a3a", "peinado": 3, "accesorio": 1},
	{"id": "tomas", "nombre": "Tomás", "elo": 1000, "nivel": 3, "voz": "liam", "ritmo": 0.6, "premio": "ebano",
		"blancas": [ESCOCESA], "negras": [ESCANDINAVA],
		"piel": "c68e63", "pelo": "1f1a17", "ropa": "b33a3a", "fondo": "3a3f55", "peinado": 0, "accesorio": 0},
	{"id": "lucia", "nombre": "Lucía", "elo": 1100, "nivel": 3, "maia": 1100, "voz": "sarah", "ritmo": 1.0, "capricho": 0.05,
		"blancas": [ITALIANA], "negras": [CARO_KANN],
		"piel": "f0c8a4", "pelo": "7a4a2a", "ropa": "4a7a8c", "fondo": "4f4a5f", "peinado": 1, "accesorio": 0},
	{"id": "beto", "nombre": "Beto", "elo": 1200, "nivel": 3, "maia": 1200, "voz": "roger", "ritmo": 0.7, "capricho": 0.12,
		"blancas": [GAMBITO_REY], "negras": [ESCANDINAVA, HOLANDESA],
		"piel": "b87f55", "pelo": "2b201a", "ropa": "c9a24a", "fondo": "5a3a3a", "peinado": 0, "accesorio": 4},
	{"id": "irene", "nombre": "Irene", "elo": 1300, "nivel": 4, "maia": 1300, "voz": "laura", "ritmo": 1.1, "capricho": 0.03,
		"premio": "coral", "blancas": [LONDRES, LONDRES_INDIA], "negras": [FRANCESA, ESLAVA],
		"piel": "8c5a3c", "pelo": "17120f", "ropa": "5f8c6a", "fondo": "3f4f5a", "peinado": 3, "accesorio": 1},
	{"id": "samuel", "nombre": "Samuel", "elo": 1400, "nivel": 4, "maia": 1400, "voz": "eric", "ritmo": 0.55, "capricho": 0.08,
		"blancas": [ESCOCESA], "negras": [SICILIANA],
		"piel": "e0ac84", "pelo": "8a8580", "ropa": "3d5a80", "fondo": "5a4f3a", "peinado": 2, "accesorio": 3},
	{"id": "valentina", "nombre": "Valentina", "elo": 1500, "nivel": 5, "maia": 1500, "voz": "jessica", "ritmo": 0.9, "capricho": 0.06,
		"blancas": [ESCOCESA, ITALIANA], "negras": [SICILIANA, INDIA_REY],
		"piel": "d6a077", "pelo": "a3341f", "ropa": "2f2a33", "fondo": "6a3f4a", "peinado": 1, "accesorio": 0},
	{"id": "ramiro", "nombre": "Ramiro", "elo": 1600, "nivel": 5, "maia": 1600, "voz": "chris", "ritmo": 1.4, "capricho": 0.02,
		"premio": "jade", "blancas": [GAMBITO_DAMA], "negras": [CARO_KANN, ESLAVA],
		"piel": "c99a72", "pelo": "4a3a2e", "ropa": "6a5a3f", "fondo": "3f5a55", "peinado": 0, "accesorio": 1},
	{"id": "sofia", "nombre": "Sofía", "elo": 1700, "nivel": 6, "maia": 1700, "voz": "alice", "ritmo": 1.2, "capricho": 0.02,
		"blancas": [INGLESA], "negras": [FRANCESA, ESLAVA],
		"piel": "f2d2b6", "pelo": "e0c070", "ropa": "33475a", "fondo": "4a5a6a", "peinado": 3, "accesorio": 0},
	{"id": "aurelio", "nombre": "Don Aurelio", "elo": 1900, "nivel": 7, "maia": 1900, "voz": "bill", "ritmo": 1.5, "capricho": 0.01,
		"blancas": [ESPANOLA, GAMBITO_DAMA], "negras": [ESPANOLA, GAMBITO_DAMA],
		"piel": "d2a57f", "pelo": "e8e4dc", "ropa": "4a2e1e", "fondo": "5f5a3f", "peinado": 0, "accesorio": 3},
	{"id": "elena", "nombre": "La maestra Elena", "elo": 2200, "nivel": 8, "voz": "matilda", "ritmo": 1.2, "premio": "medianoche",
		"blancas": [ESPANOLA, GAMBITO_DAMA], "negras": [SICILIANA, INDIA_REY],
		"piel": "e6bd9a", "pelo": "2a2422", "ropa": "7a1f2e", "fondo": "2f2a3f", "peinado": 1, "accesorio": 5},
]


static func cuantos() -> int:
	return LISTA.size()


static func por_id(id: String) -> Dictionary:
	for rival: Dictionary in LISTA:
		if str(rival["id"]) == id:
			return rival
	return {}


static func indice(id: String) -> int:
	for i: int in LISTA.size():
		if str(LISTA[i]["id"]) == id:
			return i
	return -1


## Si ese rival juega con Maia (le toca y esta instalado). Si no, juega con Stockfish en su "nivel".
static func usa_maia(rival: Dictionary) -> bool:
	return rival.has("maia") and Motores.hay_maia()


## El tablero que se gana al vencerlo en una partida con clasificacion ("" si no tiene premio).
static func premio_de(id: String) -> String:
	return str(por_id(id).get("premio", ""))


## El rival que regala ese tablero ("" si el tablero es de los que vienen de fabrica).
static func rival_del_premio(tablero: String) -> String:
	for rival: Dictionary in LISTA:
		if str(rival.get("premio", "")) == tablero:
			return str(rival["id"])
	return ""


## La fuerza de ese rival: la medida en el torneo de calibracion si la hay; si no, la que trae de fabrica.
static func elo_de(rival: Dictionary) -> int:
	var medida: Dictionary = Calibracion.de_rival(str(rival.get("id", "")))
	return int(medida["elo"]) if not medida.is_empty() else int(rival.get("elo", 1000))


## La duda sobre esa fuerza para las cuentas del nivel del jugador: la del margen medido (95 % = 1.96 desviaciones).
static func desviacion_de(rival: Dictionary) -> float:
	var medida: Dictionary = Calibracion.de_rival(str(rival.get("id", "")))
	return maxf(DESVIACION, float(medida["margen"]) / 1.96) if not medida.is_empty() else DESVIACION


## Los dos rivales que se proponen para ese nivel: "igual" (el mas parejo, cerca del 50 %) y "reto" (el mas
## cercano a 100-150 puntos por encima). "reto" queda vacio si no hay nadie mas fuerte que el parejo.
static func recomendados(puntos: float) -> Dictionary:
	var igual: Dictionary = LISTA[0]
	for rival: Dictionary in LISTA:
		if absf(float(elo_de(rival)) - puntos) < absf(float(elo_de(igual)) - puntos):
			igual = rival
	var reto: Dictionary = {}
	for rival: Dictionary in LISTA:
		if elo_de(rival) <= elo_de(igual):
			continue
		if reto.is_empty() or absf(float(elo_de(rival)) - puntos - 125.0) < absf(float(elo_de(reto)) - puntos - 125.0):
			reto = rival
	return {"igual": str(igual["id"]), "reto": str(reto.get("id", ""))}


## La jugada de sus aperturas de cabecera para lo que va de partida ("" si ya se salio de ellas).
static func de_libro(rival: Dictionary, ucis: PackedStringArray, azar: RandomNumberGenerator) -> String:
	var hechas: String = " ".join(ucis)
	var opciones: PackedStringArray = PackedStringArray()
	# Unas lineas son para cuando lleva las blancas y otras para las negras.
	for linea: String in rival.get("blancas" if ucis.size() % 2 == 0 else "negras", []):
		var partes: PackedStringArray = linea.split(" ")
		if partes.size() <= ucis.size():
			continue
		if ucis.is_empty() or linea.begins_with(hechas + " "):
			opciones.append(partes[ucis.size()])
	if opciones.is_empty():
		return ""
	return opciones[azar.randi_range(0, opciones.size() - 1)]


## Lee un renglon de Lc0 con lo que la red opina de una jugada ("e2e4  (322 ) N: 0 ... (P: 50.22%) ...").
## Devuelve {"uci", "p"} con p de 0 a 1, o {} si el renglon no es de una jugada.
static func leer_politica(renglon: String) -> Dictionary:
	var uci: String = renglon.strip_edges().get_slice(" ", 0)
	var en: int = renglon.find("(P:")
	if en < 0 or uci.length() < 4 or uci.length() > 5 or uci == "node":
		return {}
	var numero: String = renglon.substr(en + 3).get_slice("%", 0).strip_edges()
	if not numero.is_valid_float():
		return {}
	return {"uci": uci, "p": numero.to_float() / 100.0}


## La jugada de Maia. "politica": uci -> cuanto la jugaria una persona de ese nivel (0 a 1). En la apertura
## reparte entre las jugadas habituales para que no salga siempre la misma partida; despues juega la mas natural
## y, segun su "capricho", de vez en cuando la segunda si era casi igual de natural.
static func elegir_maia(politica: Dictionary, preferida: String, medias_jugadas: int, rival: Dictionary,
		azar: RandomNumberGenerator) -> String:
	if politica.size() < 2:
		return preferida
	var orden: Array = politica.keys()
	orden.sort_custom(func(a: Variant, b: Variant) -> bool: return float(politica[a]) > float(politica[b]))
	var primera: String = str(orden[0])
	var segunda: String = str(orden[1])
	if medias_jugadas < 10:
		var total: float = 0.0
		for uci: Variant in orden:
			if float(politica[uci]) >= 0.1:
				total += float(politica[uci])
		var tiro: float = azar.randf() * total
		for uci: Variant in orden:
			if float(politica[uci]) >= 0.1:
				tiro -= float(politica[uci])
				if tiro <= 0.0:
					return str(uci)
		return primera
	if float(politica[segunda]) >= 0.7 * float(politica[primera]) and azar.randf() < float(rival.get("capricho", 0.0)):
		return segunda
	return primera


## Una frase del rival para ese momento ("" si no tiene). Solo las disparan cosas que se ven en el tablero.
static func frase(rival: Dictionary, momento: String, anterior: String = "") -> String:
	var clave: String = "RIV_%s_%s" % [str(rival.get("id", "")).to_upper(), momento]
	var texto: String = TranslationServer.translate(clave)
	if texto == anterior:
		var alternativa: String = clave + "_ALT"
		var otra: String = TranslationServer.translate(alternativa)
		if otra != alternativa:
			return otra
	return "" if texto == clave else texto
