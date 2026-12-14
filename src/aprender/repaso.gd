class_name Repaso
extends RefCounted
## Repaso espaciado (tipo tarjetas): lo que aciertas vuelve cada vez mas tarde; lo que fallas, manana.
## Es la regla SM-2 simplificada. Reglas puras: el "hoy" siempre llega de fuera, asi se prueba sin esperar dias.
## Una carta: {"i": dias hasta el proximo repaso, "f": facilidad, "v": dia en que vence, "n": aciertos seguidos,
## "x": fallos en total}. El dia es un numero entero (dias desde 1970 en hora local).

const FACILIDAD_INICIAL: float = 2.5
const FACILIDAD_MINIMA: float = 1.3
const FACILIDAD_MAXIMA: float = 3.0


static func nueva(hoy: int) -> Dictionary:
	return {"i": 0, "f": FACILIDAD_INICIAL, "v": hoy, "n": 0, "x": 0}


## Devuelve la carta tras un repaso. No cambia la que recibe.
static func calificar(carta: Dictionary, acierto: bool, hoy: int) -> Dictionary:
	var c: Dictionary = carta.duplicate()
	var facilidad: float = float(c.get("f", FACILIDAD_INICIAL))
	var seguidos: int = int(c.get("n", 0))
	var intervalo: int = int(c.get("i", 0))
	if not acierto:
		c["n"] = 0
		c["i"] = 1
		c["f"] = maxf(FACILIDAD_MINIMA, facilidad - 0.2)
		c["x"] = int(c.get("x", 0)) + 1
		c["v"] = hoy + 1
		return c
	seguidos += 1
	if seguidos == 1:
		intervalo = 1
	elif seguidos == 2:
		intervalo = 3
	else:
		intervalo = maxi(intervalo + 1, roundi(intervalo * facilidad))
	c["n"] = seguidos
	c["i"] = intervalo
	c["f"] = minf(FACILIDAD_MAXIMA, facilidad + 0.05)
	c["v"] = hoy + intervalo
	return c


static func vence(carta: Dictionary, hoy: int) -> bool:
	return int(carta.get("v", hoy)) <= hoy


## El dia de hoy como numero, en la hora del PC (no en UTC: el dia cambia a medianoche del jugador).
static func hoy() -> int:
	var fecha: Dictionary = Time.get_date_dict_from_system()
	return int(Time.get_unix_time_from_datetime_dict({"year": fecha["year"], "month": fecha["month"], "day": fecha["day"],
		"hour": 12, "minute": 0, "second": 0}) / 86400)
