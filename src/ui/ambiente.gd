class_name Ambiente
extends RefCounted
## El ambiente de la sala (la luz y el empuje de la musica) acompana la partida. Solo mira lo que cualquiera ve
## en el tablero y en el reloj: cuanto material queda, si hay jaque, si hubo capturas hace poco y si al que mueve
## le queda poco tiempo. NUNCA la evaluacion del motor: una luz que cambiara cuando alguien se equivoca seria una
## pista (regla 11 y regla de Juan del 10 dic 2026).

enum Fase { APERTURA, MEDIO_JUEGO, FINAL }

const VALOR: Array[int] = [0, 0, 3, 3, 5, 9, 0]


## {"fase", "tension" de 0 a 1}. "restante_ms": lo que le queda en el reloj al que mueve (-1 si no hay reloj).
static func de(partida: Partida, restante_ms: int = -1) -> Dictionary:
	var material: int = 0
	for casilla: int in 64:
		var pieza: int = partida.posicion.pieza(casilla)
		if pieza != 0:
			material += VALOR[Posicion.tipo_de(pieza)]
	var fase: int = Fase.MEDIO_JUEGO
	if material <= 26:
		fase = Fase.FINAL
	elif partida.medias_jugadas() < 16 and material >= 56:
		fase = Fase.APERTURA
	var tension: float = 0.1 * float(fase)
	if not partida.terminada() and partida.posicion.en_jaque(partida.turno()):
		tension += 0.35
	for i: int in range(maxi(0, partida.sans.size() - 4), partida.sans.size()):
		if "x" in partida.sans[i]:
			tension += 0.08
	if restante_ms >= 0 and not partida.terminada():
		if restante_ms < 10000:
			tension += 0.5
		elif restante_ms < 30000:
			tension += 0.25
	return {"fase": fase, "tension": clampf(tension, 0.0, 1.0)}


## El tinte de la lampara sobre el tablero: calido al abrir, neutro en el medio juego, frio en el final, y un
## punto mas rojo y mas intenso cuanta mas tension. Siempre muy tenue: acompana, no tapa.
static func luz(ambiente: Dictionary) -> Color:
	var tintes: Array[Color] = [Color("ffb45a"), Color("ffe2b8"), Color("7fa8d9")]
	var tension: float = float(ambiente.get("tension", 0.0))
	var color: Color = tintes[clampi(int(ambiente.get("fase", 1)), 0, 2)].lerp(Color("e0503a"), tension * 0.6)
	color.a = 0.035 + 0.075 * tension
	return color
