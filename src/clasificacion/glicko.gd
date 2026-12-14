class_name Glicko
extends RefCounted
## Glicko-2 (Mark Glickman, descripcion publica: glicko.net/glicko/glicko2.pdf), escrito desde el articulo.
## Ademas del numero guarda cuanta duda tiene (la desviacion): con pocas partidas el numero se mueve rapido y
## con muchas se asienta; si se pasa tiempo sin jugar, la duda vuelve a crecer.

const ESCALA: float = 173.7178
const INICIAL: float = 1500.0
const DESVIACION_INICIAL: float = 350.0
const DESVIACION_MINIMA: float = 45.0
const VOLATILIDAD_INICIAL: float = 0.06
## Cuanto puede cambiar la volatilidad de un periodo a otro (valor recomendado: entre 0,3 y 1,2).
const TAU: float = 0.75
## Periodos de clasificacion que caben en un dia sin jugar (la duda crece con ellos).
const PERIODOS_POR_DIA: float = 0.21436
## Con una desviacion mayor que esta el numero se muestra como provisional.
const PROVISIONAL: float = 110.0


static func nuevo(puntos: float = INICIAL) -> Dictionary:
	return {"puntos": puntos, "desviacion": DESVIACION_INICIAL, "volatilidad": VOLATILIDAD_INICIAL}


static func _g(fi: float) -> float:
	return 1.0 / sqrt(1.0 + 3.0 * fi * fi / (PI * PI))


static func _e(mu: float, mu_j: float, fi_j: float) -> float:
	return 1.0 / (1.0 + exp(-_g(fi_j) * (mu - mu_j)))


## Resultado esperado (0 a 1) de un jugador contra otro, contando la duda sobre el rival.
static func esperado(jugador: Dictionary, rival: Dictionary) -> float:
	return _e((float(jugador["puntos"]) - INICIAL) / ESCALA, (float(rival["puntos"]) - INICIAL) / ESCALA,
		float(rival["desviacion"]) / ESCALA)


## La duda crece con el tiempo sin jugar. Devuelve una copia.
static func envejecer(jugador: Dictionary, dias: float) -> Dictionary:
	var copia: Dictionary = jugador.duplicate()
	if dias <= 0.0:
		return copia
	var fi: float = float(jugador["desviacion"]) / ESCALA
	var sigma: float = float(jugador["volatilidad"])
	copia["desviacion"] = minf(DESVIACION_INICIAL, sqrt(fi * fi + sigma * sigma * dias * PERIODOS_POR_DIA) * ESCALA)
	return copia


## El jugador tras un periodo con esas partidas. "partidas": [{"puntos", "desviacion", "resultado"}] con resultado
## 1 (gano el jugador), 0,5 (tablas) o 0 (perdio). Devuelve una copia; sin partidas solo crece la duda.
static func actualizar(jugador: Dictionary, partidas: Array[Dictionary], tau: float = TAU) -> Dictionary:
	var mu: float = (float(jugador["puntos"]) - INICIAL) / ESCALA
	var fi: float = float(jugador["desviacion"]) / ESCALA
	var sigma: float = float(jugador["volatilidad"])
	var copia: Dictionary = jugador.duplicate()
	if partidas.is_empty():
		copia["desviacion"] = minf(DESVIACION_INICIAL, sqrt(fi * fi + sigma * sigma) * ESCALA)
		return copia
	var inverso_v: float = 0.0
	var suma: float = 0.0
	for rival: Dictionary in partidas:
		var mu_j: float = (float(rival["puntos"]) - INICIAL) / ESCALA
		var fi_j: float = float(rival["desviacion"]) / ESCALA
		var g: float = _g(fi_j)
		var e: float = _e(mu, mu_j, fi_j)
		inverso_v += g * g * e * (1.0 - e)
		suma += g * (float(rival["resultado"]) - e)
	var v: float = 1.0 / inverso_v
	var delta: float = v * suma
	# Nueva volatilidad: la raiz de f(x) por el metodo de Illinois, como en el articulo.
	var a: float = log(sigma * sigma)
	var f: Callable = func(x: float) -> float:
		var ex: float = exp(x)
		var d: float = fi * fi + v + ex
		return ex * (delta * delta - fi * fi - v - ex) / (2.0 * d * d) - (x - a) / (tau * tau)
	var extremo_a: float = a
	var extremo_b: float
	if delta * delta > fi * fi + v:
		extremo_b = log(delta * delta - fi * fi - v)
	else:
		var k: float = 1.0
		while float(f.call(a - k * tau)) < 0.0 and k < 100.0:
			k += 1.0
		extremo_b = a - k * tau
	var fa: float = f.call(extremo_a)
	var fb: float = f.call(extremo_b)
	var vueltas: int = 0
	while absf(extremo_b - extremo_a) > 0.000001 and vueltas < 200:
		var c: float = extremo_a + (extremo_a - extremo_b) * fa / (fb - fa)
		var fc: float = f.call(c)
		if fc * fb <= 0.0:
			extremo_a = extremo_b
			fa = fb
		else:
			fa /= 2.0
		extremo_b = c
		fb = fc
		vueltas += 1
	var sigma_nueva: float = exp(extremo_a / 2.0)
	var fi_previa: float = sqrt(fi * fi + sigma_nueva * sigma_nueva)
	var fi_nueva: float = 1.0 / sqrt(1.0 / (fi_previa * fi_previa) + 1.0 / v)
	var mu_nueva: float = mu + fi_nueva * fi_nueva * suma
	copia["puntos"] = mu_nueva * ESCALA + INICIAL
	copia["desviacion"] = clampf(fi_nueva * ESCALA, DESVIACION_MINIMA, DESVIACION_INICIAL)
	copia["volatilidad"] = sigma_nueva
	return copia
