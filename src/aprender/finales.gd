class_name Finales
extends RefCounted
## Finales para practicar contra un rival que no falla (el motor a toda su fuerza; con las tablas Syzygy
## instaladas juega perfecto de verdad). El jugador lleva el bando al que le toca mover.
## "meta": "ganar" (hay que dar mate) o "tablas" (hay que aguantar). "aguante": jugadas que hay que resistir sin
## quedar perdido para dar por logradas las tablas. Textos: FIN_<CLAVE>_T (titulo) y FIN_<CLAVE>_I (idea).

const LISTA: Array[Dictionary] = [
	{"clave": "dama", "fen": "8/8/8/4k3/8/8/8/3QK3 w - - 0 1", "meta": "ganar"},
	{"clave": "dos_torres", "fen": "8/8/8/4k3/8/8/8/R3K2R w - - 0 1", "meta": "ganar"},
	{"clave": "torre", "fen": "8/8/8/4k3/8/8/8/R3K3 w - - 0 1", "meta": "ganar"},
	{"clave": "peon", "fen": "8/8/4k3/8/4K3/8/4P3/8 w - - 0 1", "meta": "ganar"},
	{"clave": "peon_defensa", "fen": "8/4k3/8/3KP3/8/8/8/8 b - - 0 1", "meta": "tablas", "aguante": 10},
	{"clave": "ruptura", "fen": "8/ppp5/8/PPP5/8/6k1/8/6K1 w - - 0 1", "meta": "ganar"},
	{"clave": "lucena", "fen": "6K1/4k1P1/8/8/8/8/7r/5R2 w - - 0 1", "meta": "ganar"},
	{"clave": "philidor", "fen": "4k3/7R/r7/3KP3/8/8/8/8 b - - 0 1", "meta": "tablas", "aguante": 14},
	{"clave": "dama_peon", "fen": "7K/8/8/8/8/8/3pk3/1Q6 w - - 0 1", "meta": "ganar"},
	{"clave": "dos_alfiles", "fen": "8/8/8/4k3/8/8/8/2B1KB2 w - - 0 1", "meta": "ganar"},
]
## Si el motor ve al menos esta ventaja para si mismo, el jugador ya dejo escapar las tablas.
const PERDIDO_CP: int = 350


static func por_clave(clave: String) -> Dictionary:
	for final: Dictionary in LISTA:
		if str(final["clave"]) == clave:
			return final
	return {}


static func texto_titulo(final: Dictionary) -> String:
	return TranslationServer.translate("FIN_%s_T" % str(final["clave"]).to_upper())


static func texto_idea(final: Dictionary) -> String:
	return TranslationServer.translate("FIN_%s_I" % str(final["clave"]).to_upper())


static func pasos(final: Dictionary) -> PackedStringArray:
	var textos: PackedStringArray = []
	for i: int in range(1, 4):
		textos.append(TranslationServer.translate("FIN_%s_P%d" % [str(final["clave"]).to_upper(), i]))
	return textos


## Carpeta de las tablas Syzygy si el jugador las instalo (tools/bajar_syzygy.py), o "" si no estan.
static func carpeta_syzygy() -> String:
	for base: String in [ProjectSettings.globalize_path("res://motores/syzygy"),
			OS.get_executable_path().get_base_dir().path_join("motores/syzygy")]:
		if DirAccess.dir_exists_absolute(base) and not DirAccess.get_files_at(base).is_empty():
			return base
	return ""


## Juicio de una partida de final en curso. "evaluacion" es la ultima del motor, vista desde el motor (el rival).
## Devuelve "" (sigue), "logrado" o "fallado".
static func juicio(final: Dictionary, partida: Partida, color_jugador: int, jugadas_del_jugador: int,
		evaluacion: Dictionary) -> String:
	var gana: bool = str(final["meta"]) == "ganar"
	if partida.terminada():
		var ganador: int = partida.ganador()
		if gana:
			return "logrado" if ganador == color_jugador else "fallado"
		return "fallado" if ganador == 1 - color_jugador else "logrado"
	# Con derecho a reclamar tablas (repeticion o 50 jugadas) la partida ya no se gana: cuenta como tablas.
	if partida.puede_reclamar_tablas():
		return "fallado" if gana else "logrado"
	if gana:
		return ""
	if evaluacion.has("mate") and int(evaluacion["mate"]) > 0:
		return "fallado"
	if evaluacion.has("cp") and int(evaluacion["cp"]) >= PERDIDO_CP:
		return "fallado"
	if jugadas_del_jugador >= int(final.get("aguante", 12)) and not evaluacion.is_empty():
		return "logrado"
	return ""
