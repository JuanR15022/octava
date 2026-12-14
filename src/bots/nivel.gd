class_name Nivel
extends RefCounted
## Los niveles del bot del MVP, todos sobre Stockfish. Del 1 al 3 el programa elige a proposito entre varias jugadas
## (no siempre la mejor); del 4 en adelante Stockfish limita su propia fuerza (UCI_Elo).
## Los "Elo" son orientativos hasta que se calibren con torneos (docs/PLAN.md, seccion 14-B).

const NIVELES: Array[Dictionary] = [
	{"clave": "NIVEL_1", "candidatas": 8, "ruido_cp": 420, "nodos": 2000, "pensar_ms": [500, 1500]},
	{"clave": "NIVEL_2", "candidatas": 7, "ruido_cp": 370, "nodos": 3000, "pensar_ms": [600, 1800]},
	{"clave": "NIVEL_3", "candidatas": 6, "ruido_cp": 310, "nodos": 4000, "pensar_ms": [700, 2000]},
	{"clave": "NIVEL_4", "elo": 1350, "tiempo_ms": 400, "pensar_ms": [800, 2200]},
	{"clave": "NIVEL_5", "elo": 1550, "tiempo_ms": 500, "pensar_ms": [800, 2500]},
	{"clave": "NIVEL_6", "elo": 1750, "tiempo_ms": 600, "pensar_ms": [900, 2800]},
	{"clave": "NIVEL_7", "elo": 1950, "tiempo_ms": 800, "pensar_ms": [900, 3000]},
	{"clave": "NIVEL_8", "elo": 2200, "tiempo_ms": 1000, "pensar_ms": [1000, 3200]},
	{"clave": "NIVEL_9", "elo": 2600, "tiempo_ms": 1200, "pensar_ms": [1000, 3500]},
	{"clave": "NIVEL_10", "tiempo_ms": 1500, "pensar_ms": [1000, 3500]},
]


static func cuantos() -> int:
	return NIVELES.size()


static func datos(nivel: int) -> Dictionary:
	return NIVELES[clampi(nivel, 1, NIVELES.size()) - 1]


## Deja el motor listo para jugar en ese nivel.
static func configurar(motor: MotorUci, nivel: int) -> void:
	var d: Dictionary = datos(nivel)
	motor.opcion("MultiPV", int(d.get("candidatas", 1)))
	motor.opcion("UCI_LimitStrength", d.has("elo"))
	if d.has("elo"):
		motor.opcion("UCI_Elo", int(d["elo"]))


## Lo que va tras "go" para ese nivel.
static func limites(nivel: int) -> String:
	var d: Dictionary = datos(nivel)
	if d.has("nodos"):
		return "nodes %d" % int(d["nodos"])
	return "movetime %d" % int(d["tiempo_ms"])


## Elige entre las jugadas candidatas del motor (cada una: {"uci", "cp" o "mate"}).
## A cada una se le suma ruido al azar y gana la mejor "con ruido": con poco ruido casi siempre sale la mejor;
## con mucho, a veces una floja. Nunca deja pasar un mate propio y evita, si puede, meterse en uno.
static func elegir(candidatas: Array[Dictionary], ruido_cp: int, azar: RandomNumberGenerator) -> String:
	if candidatas.is_empty():
		return ""
	var elegida: String = ""
	var mejor_nota: float = -INF
	for candidata: Dictionary in candidatas:
		var nota: float
		if candidata.has("mate"):
			var mate: int = int(candidata["mate"])
			if mate > 0:
				return str(candidata["uci"])
			nota = -100000.0 + float(-mate)
		else:
			nota = clampf(float(candidata.get("cp", 0)), -1500.0, 1500.0) + azar.randfn(0.0, float(ruido_cp))
		if nota > mejor_nota:
			mejor_nota = nota
			elegida = str(candidata["uci"])
	return elegida
