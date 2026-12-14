class_name Logros
extends RefCounted
## Los logros: metas pequenas que se ganan una sola vez. Cada uno mira un numero del progreso y un minimo.
## Textos: LOGRO_<CLAVE>_N (nombre) y LOGRO_<CLAVE>_D (como se gana) en i18n/aprender.csv.

const LISTA: Array[Dictionary] = [
	{"clave": "primer_puzzle", "mide": "resueltos", "minimo": 1},
	{"clave": "puzzles_10", "mide": "resueltos", "minimo": 10},
	{"clave": "puzzles_100", "mide": "resueltos", "minimo": 100},
	{"clave": "puzzles_500", "mide": "resueltos", "minimo": 500},
	{"clave": "seguidos_5", "mide": "mejor_seguidos", "minimo": 5},
	{"clave": "seguidos_15", "mide": "mejor_seguidos", "minimo": 15},
	{"clave": "racha_3", "mide": "mejor_racha", "minimo": 3},
	{"clave": "racha_7", "mide": "mejor_racha", "minimo": 7},
	{"clave": "racha_30", "mide": "mejor_racha", "minimo": 30},
	{"clave": "nivel_1200", "mide": "nivel", "minimo": 1200},
	{"clave": "nivel_1500", "mide": "nivel", "minimo": 1500},
	{"clave": "nivel_1800", "mide": "nivel", "minimo": 1800},
	{"clave": "diario_1", "mide": "diarios", "minimo": 1},
	{"clave": "diario_7", "mide": "diarios", "minimo": 7},
	{"clave": "apertura_1", "mide": "aperturas", "minimo": 1},
	{"clave": "aperturas_10", "mide": "aperturas", "minimo": 10},
	{"clave": "error_1", "mide": "corregidos", "minimo": 1},
	{"clave": "errores_10", "mide": "corregidos", "minimo": 10},
	{"clave": "leccion_1", "mide": "lecciones", "minimo": 1},
	{"clave": "lecciones_todas", "mide": "lecciones", "minimo": -1},
	{"clave": "final_1", "mide": "finales", "minimo": 1},
	{"clave": "finales_todos", "mide": "finales", "minimo": -2},
]


static func medida(que: String) -> int:
	match que:
		"aperturas":
			return Progreso.aprendidas("ap:")
		"lecciones", "finales":
			return Progreso.cuantos(que)
	return Progreso.numero(que)


static func minimo(logro: Dictionary) -> int:
	var valor: int = int(logro["minimo"])
	if valor == -1:
		return Lecciones.LISTA.size()
	if valor == -2:
		return Finales.LISTA.size()
	return valor


static func ganado(clave: String) -> bool:
	return Progreso.marcado("logros", clave)


## Revisa todos y devuelve las claves de los recien ganados (ya quedan anotados con su dia).
static func revisar(hoy: int) -> Array[String]:
	var nuevos: Array[String] = []
	for logro: Dictionary in LISTA:
		var clave: String = logro["clave"]
		if not ganado(clave) and medida(str(logro["mide"])) >= minimo(logro):
			(Progreso.datos()["logros"] as Dictionary)[clave] = hoy
			nuevos.append(clave)
	return nuevos


static func cuantos_ganados() -> int:
	return Progreso.cuantos("logros")
