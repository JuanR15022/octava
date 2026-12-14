class_name Medida
extends RefCounted
## Las cuentas de la revision de partida. Formulas publicas, reescritas desde su descripcion:
## - probabilidad de ganar y precision: las de lichess (https://lichess.org/page/accuracy).
## - cortes de clasificacion: la tabla de chess.com por "puntos esperados" perdidos.

enum Clase { LIBRO, FORZADA, BRILLANTE, GRAN_JUGADA, MEJOR, EXCELENTE, BUENA, IMPRECISION, ERROR, ERROR_GRAVE,
	OPORTUNIDAD_PERDIDA }

## Cortes de las clases especiales (en puntos de probabilidad de ganar, salvo la perdida, que va de 0 a 1).
const BRILLANTE_PERDIDA: float = 0.02
const YA_GANADO: float = 97.0
const UNICA_DIFERENCIA: float = 10.0

const CLAVES: Array[String] = ["LIBRO", "FORZADA", "BRILLANTE", "GRAN_JUGADA", "MEJOR", "EXCELENTE", "BUENA",
	"IMPRECISION", "ERROR", "ERROR_GRAVE", "OPORTUNIDAD_PERDIDA"]


## Probabilidad de ganar (0 a 100) para quien tiene esa evaluacion en centipeones.
static func ganar_cp(cp: int) -> float:
	var limitado: float = clampf(float(cp), -1000.0, 1000.0)
	return 50.0 + 50.0 * (2.0 / (1.0 + exp(-0.00368208 * limitado)) - 1.0)


## Lo mismo a partir de lo que dice el motor: {"cp": n} o {"mate": n} (positivo = da mate quien mueve).
static func ganar(evaluacion: Dictionary) -> float:
	if evaluacion.has("mate"):
		return 100.0 if int(evaluacion["mate"]) > 0 else 0.0
	return ganar_cp(int(evaluacion.get("cp", 0)))


## Precision (0 a 100) de una jugada, segun cuanta probabilidad de ganar tenia antes y cuanta le quedo.
static func precision_jugada(antes: float, despues: float) -> float:
	if despues >= antes:
		return 100.0
	var bruta: float = 103.1668100711649 * exp(-0.04354415386753951 * (antes - despues)) - 3.166924740191411
	return clampf(bruta + 1.0, 0.0, 100.0)


## Precision de la partida por color: [blancas, negras], o -1 si ese color no movio.
## "ganar_blancas" lleva la probabilidad de ganar de las blancas en cada posicion (la inicial y tras cada jugada).
## Mezcla una media que da mas peso a los momentos tensos con una media armonica que castiga los errores graves.
static func precision_partida(ganar_blancas: PackedFloat64Array, empiezan_blancas: bool = true) -> PackedFloat64Array:
	var jugadas: int = ganar_blancas.size() - 1
	if jugadas < 1:
		return PackedFloat64Array([-1.0, -1.0])
	var ventana: int = clampi(jugadas / 10, 2, 8)
	var pesos: PackedFloat64Array = PackedFloat64Array()
	for i: int in jugadas:
		# Ventana que termina en la posicion i + 1; al principio se repite la primera ventana completa.
		var fin: int = maxi(i + 2, mini(ventana, ganar_blancas.size()))
		var inicio: int = maxi(0, fin - ventana)
		pesos.append(clampf(_desviacion(ganar_blancas.slice(inicio, fin)), 0.5, 12.0))
	var resultado: PackedFloat64Array = PackedFloat64Array([-1.0, -1.0])
	for color: int in 2:
		var suma_pesada: float = 0.0
		var suma_pesos: float = 0.0
		var suma_inversos: float = 0.0
		var cuenta: int = 0
		for i: int in jugadas:
			var mueven_blancas: bool = (i % 2 == 0) == empiezan_blancas
			if mueven_blancas != (color == 0):
				continue
			var antes: float = ganar_blancas[i] if mueven_blancas else 100.0 - ganar_blancas[i]
			var despues: float = ganar_blancas[i + 1] if mueven_blancas else 100.0 - ganar_blancas[i + 1]
			var precision: float = precision_jugada(antes, despues)
			suma_pesada += precision * pesos[i]
			suma_pesos += pesos[i]
			suma_inversos += 1.0 / maxf(precision, 1.0)
			cuenta += 1
		if cuenta > 0:
			resultado[color] = (suma_pesada / suma_pesos + float(cuenta) / suma_inversos) / 2.0
	return resultado


## Clase de una jugada por los puntos esperados (0 a 1) que perdio frente a la mejor.
static func clase_por_perdida(perdida: float, es_la_mejor: bool) -> Clase:
	if es_la_mejor or perdida <= 0.0:
		return Clase.MEJOR
	if perdida <= 0.02:
		return Clase.EXCELENTE
	if perdida <= 0.05:
		return Clase.BUENA
	if perdida <= 0.10:
		return Clase.IMPRECISION
	if perdida <= 0.20:
		return Clase.ERROR
	return Clase.ERROR_GRAVE


## La clase completa de una jugada, con todo lo que se sabe de ella. Claves de "d":
## perdida (0 a 1), es_la_mejor, libro, forzada, sacrificio, recaptura, mate_directo (bool), ganar_antes y ganar_despues
## (0 a 100, de quien juega), ganar_segunda (lo que dejaba la segunda mejor jugada; -1 si no se sabe) y
## perdida_rival (lo que perdio el rival en su jugada anterior, de 0 a 1).
static func clasificar(d: Dictionary) -> Clase:
	var perdida: float = float(d.get("perdida", 0.0))
	var es_la_mejor: bool = bool(d.get("es_la_mejor", false))
	var antes: float = float(d.get("ganar_antes", 50.0))
	var despues: float = float(d.get("ganar_despues", 50.0))
	if bool(d.get("libro", false)):
		return Clase.LIBRO
	if bool(d.get("forzada", false)):
		return Clase.FORZADA
	# Brillante: entrega material de verdad, casi no pierde frente a la mejor, no estaba ya ganado y no queda peor.
	if bool(d.get("sacrificio", false)) and perdida <= BRILLANTE_PERDIDA and antes < YA_GANADO and despues >= 50.0:
		return Clase.BRILLANTE
	# Gran jugada: la unica que sostiene la posicion (la segunda mejor dejaba mucho menos) y no es algo evidente
	# (retomar una pieza o dar mate en una).
	var segunda: float = float(d.get("ganar_segunda", -1.0))
	if (es_la_mejor or perdida <= 0.0) and segunda >= 0.0 and antes - segunda > UNICA_DIFERENCIA \
			and not bool(d.get("recaptura", false)) and not bool(d.get("mate_directo", false)):
		return Clase.GRAN_JUGADA
	var clase: Clase = clase_por_perdida(perdida, es_la_mejor)
	# Oportunidad perdida: el rival acababa de fallar y no se le castigo, pero tampoco se quedo perdiendo.
	if clase >= Clase.ERROR and float(d.get("perdida_rival", 0.0)) >= 0.10 and despues >= 45.0:
		return Clase.OPORTUNIDAD_PERDIDA
	return clase


## Si jugar "j" en "p" entrega material: siguiendo la linea del motor ("linea": la respuesta del rival y lo que
## sigue), quien juega queda con 2 puntos o mas de material menos tras la respuesta y sigue asi tras su propia
## jugada siguiente (o sea, no es un cambio que se retoma enseguida).
static func es_sacrificio(p: Posicion, j: int, linea: PackedStringArray) -> bool:
	if p == null or not p.es_legal(j) or linea.size() < 2:
		return false
	var color: int = p.turno
	var antes: int = PorQue.material(p, color) - PorQue.material(p, 1 - color)
	var q: Posicion = p.copia()
	q.hacer(j)
	for n: int in 2:
		var siguiente: int = Notacion.de_uci(q, linea[n])
		if siguiente == Posicion.JUGADA_NULA:
			return false
		q.hacer(siguiente)
		if PorQue.material(q, color) - PorQue.material(q, 1 - color) > antes - 2:
			return false
	return true


static func _desviacion(valores: PackedFloat64Array) -> float:
	if valores.is_empty():
		return 0.0
	var media: float = 0.0
	for v: float in valores:
		media += v
	media /= valores.size()
	var suma: float = 0.0
	for v: float in valores:
		suma += (v - media) * (v - media)
	return sqrt(suma / valores.size())
