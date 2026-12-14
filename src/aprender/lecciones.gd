class_name Lecciones
extends RefCounted
## Lecciones cortas, escritas para OCTAVA. Cada paso muestra una posicion y un texto; si trae "jugadas", el
## jugador tiene que encontrar una de ellas en el tablero para seguir. La posicion se da con "fen" o con "linea"
## (jugadas desde la posicion inicial). Textos: LEC_<CLAVE>_T (titulo), LEC_<CLAVE>_R (resumen) y LEC_<CLAVE>_<n>.
## Los textos explican ideas y no nombran casillas: lo concreto se ve en el tablero.

const LISTA: Array[Dictionary] = [
	{"clave": "valor", "pasos": [
		{"linea": ""},
		{"fen": "4k3/8/8/3q1r2/4P3/8/8/R3K3 w - - 0 1", "jugadas": ["exd5"]},
	]},
	{"clave": "apertura", "pasos": [
		{"linea": "", "jugadas": ["e4", "d4"]},
		{"linea": "e4 e5", "jugadas": ["Nf3", "Nc3"]},
		{"linea": "e4 e5 Nf3 Nc6 Bc4 Bc5", "jugadas": ["O-O"]},
	]},
	{"clave": "mates", "pasos": [
		{"fen": "7k/8/5K2/8/8/8/8/6Q1 w - - 0 1", "jugadas": ["Qg7#"]},
		{"fen": "7k/8/6K1/8/8/8/8/R7 w - - 0 1", "jugadas": ["Ra8#"]},
	]},
	{"clave": "pasillo", "pasos": [
		{"fen": "6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1", "jugadas": ["Ra8#"]},
		{"fen": "3r2k1/5ppp/8/8/8/R7/5PPP/6K1 w - - 0 1", "jugadas": ["h3", "g3", "h4", "g4", "Kf1", "Ra1", "f3", "f4", "Re3"]},
	]},
	{"clave": "horquilla", "pasos": [
		{"fen": "r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1", "jugadas": ["Nc7+"]},
		{"fen": "4k3/8/8/2r1n3/8/3P4/8/R3K3 w - - 0 1", "jugadas": ["d4"]},
	]},
	{"clave": "clavada", "pasos": [
		{"fen": "4k3/8/2r5/8/8/8/PP6/4KB2 w - - 0 1", "jugadas": ["Bb5"]},
	]},
	{"clave": "enfilada", "pasos": [
		{"fen": "4q3/8/8/4k3/8/8/6K1/7R w - - 0 1", "jugadas": ["Re1+"]},
	]},
	{"clave": "oposicion", "pasos": [
		{"fen": "8/8/4k3/8/4K3/8/4P3/8 w - - 0 1"},
		{"fen": "8/4k3/8/3KP3/8/8/8/8 b - - 0 1", "jugadas": ["Kd7"]},
	]},
]

## Una continuación para ver después del acierto, y un intento natural para comparar desde el inicio.
## Las listas se interpretan desde la posición de cada ejercicio, paso por paso.
const DEMOSTRACIONES: Dictionary = {
	"valor_2": ["exd5 Rxd5", "exf5 Qxf5"],
	"apertura_1": ["e4 e5 Nf3 Nc6", "a3 d5"],
	"apertura_2": ["Nf3 Nc6 Bb5", "h3 Nc6"],
	"apertura_3": ["O-O Nf6 Re1", "d3 Nf6 O-O"],
	"mates_1": ["Qg7#", "Qh2+ Kg8"],
	"mates_2": ["Ra8#", "Ra7 Kg8"],
	"pasillo_1": ["Ra8#", "Ra7 h6"],
	"pasillo_2": ["h3 h6", "Ra8 Rxa8"],
	"horquilla_1": ["Nc7+ Kd7 Nxa8", "Nd6+ Kd7"],
	"horquilla_2": ["d4 Rc4 dxe5", "Rb1 Nd3+"],
	"clavada_1": ["Bb5 Kd8 Bxc6", "Bc4 Rxc4"],
	"enfilada_1": ["Re1+ Kd4 Rxe8", "Rh4 Qg6+"],
	"oposicion_2": ["Kd7 e6+ Ke7", "Kf7 Kd6"],
}


static func por_clave(clave: String) -> Dictionary:
	for leccion: Dictionary in LISTA:
		if str(leccion["clave"]) == clave:
			return leccion
	return {}


## La posicion de un paso, o null si esta mal escrito.
static func posicion_de(paso: Dictionary) -> Posicion:
	if paso.has("fen"):
		return Posicion.desde_fen(str(paso["fen"]))
	var p: Posicion = Posicion.inicial()
	for san: String in str(paso.get("linea", "")).split(" ", false):
		var j: int = Notacion.de_san(p, san)
		if j == Posicion.JUGADA_NULA:
			return null
		p.hacer(j)
	return p


## Las jugadas que valen en ese paso (vacio si el paso solo se lee).
static func jugadas_de(paso: Dictionary) -> PackedInt32Array:
	var lista: PackedInt32Array = PackedInt32Array()
	var p: Posicion = posicion_de(paso)
	if p == null:
		return lista
	for san: Variant in paso.get("jugadas", []):
		lista.append(Notacion.de_san(p, str(san)))
	return lista


static func texto_titulo(leccion: Dictionary) -> String:
	return TranslationServer.translate("LEC_%s_T" % str(leccion["clave"]).to_upper())


static func texto_resumen(leccion: Dictionary) -> String:
	return TranslationServer.translate("LEC_%s_R" % str(leccion["clave"]).to_upper())


static func texto_paso(leccion: Dictionary, numero: int) -> String:
	return TranslationServer.translate("LEC_%s_%d" % [str(leccion["clave"]).to_upper(), numero + 1])


static func clave_paso(leccion: Dictionary, indice: int) -> String:
	return "%s_%d" % [str(leccion["clave"]), indice + 1]


static func explicacion(leccion: Dictionary, indice: int, alternativa: bool) -> String:
	return TranslationServer.translate("LEC_%s_%s" % [clave_paso(leccion, indice).to_upper(), "OTRA" if alternativa else "PORQUE"])
