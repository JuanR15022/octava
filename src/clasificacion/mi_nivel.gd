class_name MiNivel
extends RefCounted
## El nivel del jugador (Glicko-2), uno por ritmo de juego, guardado en user://nivel.json.
## Empieza con 5 partidas de ubicacion; mientras duren, o mientras la duda sea grande, el numero es provisional.
## Solo lo mueven las partidas con clasificacion contra los rivales de la escalera. Los puzzles NO entran: como
## mucho sirven para elegir el primer rival (el nivel de tactica y el de partida son cosas distintas).

const UBICACION: int = 5
const RITMOS: Array[String] = ["bala", "relampago", "rapida", "clasica"]
const HISTORIAL_MAXIMO: int = 300
## Lo que se resta al nivel de puzzles para estimar el de partida (los puzzles puntuan mas alto).
const PUZZLES_A_PARTIDA: int = 250

static var ruta: String = "user://nivel.json"
static var _datos: Dictionary = {}
static var _cargado: bool = false


static func datos() -> Dictionary:
	if not _cargado:
		_cargado = true
		_datos = {"version": 1, "ritmos": {}, "historial": [], "contra": {}}
		var leido: Variant = Guardado.leer_json(ruta, null)
		if leido is Dictionary:
			if (leido as Dictionary).get("ritmos") is Dictionary:
				_datos["ritmos"] = (leido as Dictionary)["ritmos"]
			if (leido as Dictionary).get("historial") is Array:
				_datos["historial"] = (leido as Dictionary)["historial"]
			if (leido as Dictionary).get("contra") is Dictionary:
				_datos["contra"] = (leido as Dictionary)["contra"]
	return _datos


static func guardar() -> bool:
	return Guardado.escribir_json(ruta, datos())


## Solo para pruebas y capturas: otro archivo, empezando de cero.
static func reiniciar(nueva_ruta: String = "") -> void:
	if not nueva_ruta.is_empty():
		ruta = nueva_ruta
	_cargado = false
	_datos = {}


## El ritmo de juego ("bala", "relampago", "rapida" o "clasica") de un control de tiempo como "10+5".
## Sin reloj cuenta como clasica. Mismo criterio que el menu: minutos + 40 jugadas de incremento.
static func ritmo_de(control: String) -> String:
	if not "+" in control:
		return "clasica"
	var partes: PackedStringArray = control.split("+")
	var segundos: int = partes[0].to_int() * 60 + 40 * partes[1].to_int()
	if segundos < 180:
		return "bala"
	if segundos < 480:
		return "relampago"
	if segundos < 1500:
		return "rapida"
	return "clasica"


## De donde arranca quien nunca ha jugado con clasificacion: de su nivel de tactica si ya resolvio puzzles.
static func semilla() -> float:
	if Progreso.numero("resueltos") + Progreso.numero("fallados") >= 10:
		return clampf(float(Progreso.numero("nivel") - PUZZLES_A_PARTIDA), 600.0, 1800.0)
	return 1000.0


static func _ficha(ritmo: String) -> Dictionary:
	var ritmos: Dictionary = datos()["ritmos"]
	if ritmos.get(ritmo) is Dictionary:
		return ritmos[ritmo]
	var nueva: Dictionary = Glicko.nuevo(semilla())
	nueva["partidas"] = 0
	nueva["dia"] = 0
	return nueva


## El nivel en ese ritmo tal como esta HOY (la duda crece con los dias sin jugar): puntos, desviacion, volatilidad, partidas.
static func nivel(ritmo: String, hoy: int) -> Dictionary:
	var ficha: Dictionary = _ficha(ritmo)
	var dia: int = int(ficha.get("dia", 0))
	var viejo: Dictionary = Glicko.envejecer(ficha, float(maxi(0, hoy - dia)) if dia > 0 else 0.0)
	viejo["partidas"] = int(ficha.get("partidas", 0))
	return viejo


static func partidas(ritmo: String) -> int:
	return int(_ficha(ritmo).get("partidas", 0))


static func en_ubicacion(ritmo: String) -> bool:
	return partidas(ritmo) < UBICACION


static func provisional(ritmo: String, hoy: int) -> bool:
	return en_ubicacion(ritmo) or float(nivel(ritmo, hoy)["desviacion"]) > Glicko.PROVISIONAL


## Como se muestra: "1450 ± 120" (el margen es la desviacion redondeada a la decena).
static func texto(ritmo: String, hoy: int) -> String:
	var n: Dictionary = nivel(ritmo, hoy)
	return "%d ± %d" % [roundi(float(n["puntos"])), roundi(float(n["desviacion"]) / 10.0) * 10]


## Anota una partida con clasificacion. "resultado": 1 gano el jugador, 0,5 tablas, 0 perdio.
## Devuelve {"antes", "despues", "desviacion"} para mostrar el cambio.
static func anotar(ritmo: String, rival: String, puntos_rival: float, desviacion_rival: float, resultado: float, hoy: int) -> Dictionary:
	var antes: Dictionary = nivel(ritmo, hoy)
	var partidas_rival: Array[Dictionary] = [{"puntos": puntos_rival, "desviacion": desviacion_rival, "resultado": resultado}]
	var despues: Dictionary = Glicko.actualizar(antes, partidas_rival)
	despues["partidas"] = int(antes["partidas"]) + 1
	despues["dia"] = hoy
	(datos()["ritmos"] as Dictionary)[ritmo] = despues
	var historial: Array = datos()["historial"]
	historial.append({"dia": hoy, "ritmo": ritmo, "rival": rival, "resultado": resultado,
		"antes": roundi(float(antes["puntos"])), "despues": roundi(float(despues["puntos"]))})
	while historial.size() > HISTORIAL_MAXIMO:
		historial.pop_front()
	guardar()
	return {"antes": roundi(float(antes["puntos"])), "despues": roundi(float(despues["puntos"])),
		"desviacion": roundi(float(despues["desviacion"]))}


## El rival de la ultima partida con clasificacion en ese ritmo ("" si no hay).
static func ultimo_rival(ritmo: String) -> String:
	var historial: Array = datos()["historial"]
	for i: int in range(historial.size() - 1, -1, -1):
		if str((historial[i] as Dictionary).get("ritmo", "")) == ritmo:
			return str((historial[i] as Dictionary).get("rival", ""))
	return ""


## La memoria de cada rival: cuantas veces se han visto y como quedo. Cuentan todas las partidas; las victorias
## con clasificacion se apuntan aparte porque son las que dan el sello y el premio.
static func anotar_encuentro(rival: String, resultado: float, clasificada: bool) -> void:
	var ficha: Dictionary = encuentros(rival)
	var clave: String = "ganadas" if resultado >= 1.0 else ("perdidas" if resultado <= 0.0 else "tablas")
	ficha[clave] = int(ficha[clave]) + 1
	if clasificada and resultado >= 1.0:
		ficha["vencido"] = int(ficha["vencido"]) + 1
	(datos()["contra"] as Dictionary)[rival] = ficha
	guardar()


## {"ganadas", "perdidas", "tablas", "vencido"} del jugador contra ese rival.
static func encuentros(rival: String) -> Dictionary:
	var ficha: Dictionary = {"ganadas": 0, "perdidas": 0, "tablas": 0, "vencido": 0}
	var guardada: Variant = (datos()["contra"] as Dictionary).get(rival)
	if guardada is Dictionary:
		for clave: String in ficha.keys():
			ficha[clave] = int((guardada as Dictionary).get(clave, 0))
	return ficha


static func se_conocen(rival: String) -> bool:
	var ficha: Dictionary = encuentros(rival)
	return int(ficha["ganadas"]) + int(ficha["perdidas"]) + int(ficha["tablas"]) > 0


## Si ya le gano una partida con clasificacion (el sello del mapa y, si tiene, su premio).
static func vencido(rival: String) -> bool:
	return int(encuentros(rival)["vencido"]) > 0


## Si ese tablero se puede usar: los de fabrica siempre; los de premio, al vencer a su rival.
static func tablero_disponible(tablero: String) -> bool:
	var rival: String = Rivales.rival_del_premio(tablero)
	return rival.is_empty() or vencido(rival)
