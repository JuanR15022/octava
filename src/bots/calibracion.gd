class_name Calibracion
extends RefCounted
## La fuerza MEDIDA de los rivales y de los niveles del bot: sale del torneo de calibracion (tools/calibrar.gd), que
## los pone a jugar contra Stockfish con UCI_Elo fijo. Se lee de datos/calibracion.json.
## Ojo con lo que significa: la escala es la de Stockfish (UCI_Elo), no el Elo de personas de ninguna federacion ni
## sitio; y cada numero trae su margen de error (95 %). Por debajo de 1320 (lo mas flojo que Stockfish sabe fingir)
## los numeros son una estimacion por cadena, y se dice asi.

const RUTA: String = "res://datos/calibracion.json"
const PISO_ESCALA: int = 1320
static var _datos: Dictionary = {}
static var _leido: bool = false


static func datos() -> Dictionary:
	if not _leido:
		_leido = true
		if FileAccess.file_exists(RUTA):
			var leido: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA))
			if leido is Dictionary:
				_datos = leido
	return _datos


## Para las pruebas: usar estos datos en vez del archivo ({} vuelve a leerlo).
static func poner(nuevos: Dictionary) -> void:
	_datos = nuevos
	_leido = not nuevos.is_empty()


## {"elo", "margen", "partidas", "nominal"} de ese rival, o {} si no se midio.
static func de_rival(id: String) -> Dictionary:
	return (datos().get("rivales", {}) as Dictionary).get(id, {})


static func de_nivel(nivel: int) -> Dictionary:
	return (datos().get("niveles", {}) as Dictionary).get(str(nivel), {})


static func hay() -> bool:
	return not (datos().get("rivales", {}) as Dictionary).is_empty()


## "1450 ± 190" (o "≈ 900" si cae por debajo de lo que la escala mide de verdad); "" si no hay medida.
static func texto(medida: Dictionary) -> String:
	if medida.is_empty():
		return ""
	if int(medida["elo"]) < PISO_ESCALA - int(medida["margen"]):
		return "≈ %d" % int(medida["elo"])
	return "%d ± %d" % [int(medida["elo"]), int(medida["margen"])]
