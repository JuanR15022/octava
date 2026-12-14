class_name Modos
extends RefCounted
## Los modos de juego que se eligen en "Partida nueva" ademas de la partida clasica: Chess960, mano y cerebro,
## Armagedon, partidas con ventaja y las formas de sumar tiempo del reloj. Aqui solo estan las cuentas (posicion
## de salida y reloj); la pantalla de la partida las usa.
## En la "config" de una partida: "variante" ("", "960", "cerebro", "armagedon"), "numero960" (0 a 959),
## "ventaja" ("", "peon", "caballo", "torre", "dama", "tiempo") y "reloj_modo" ("", "bronstein", "retraso").

const VARIANTES: Array[String] = ["", "960", "cerebro", "armagedon"]
const VENTAJAS: Array[String] = ["", "peon", "caballo", "torre", "dama", "tiempo"]
const RELOJES: Array[String] = ["", "bronstein", "retraso"]
## Armagedon: las blancas tienen mas tiempo, pero las tablas valen como victoria de las negras.
const ARMAGEDON_BLANCAS_MS: int = 300000
const ARMAGEDON_NEGRAS_MS: int = 240000


static func variante(config: Dictionary) -> String:
	var valor: String = str(config.get("variante", ""))
	return valor if VARIANTES.has(valor) else ""


static func ventaja(config: Dictionary) -> String:
	var valor: String = str(config.get("ventaja", ""))
	# Las ventajas son contra el bot y en la posicion clasica.
	if not VENTAJAS.has(valor) or str(config.get("modo", "")) != "bot" or variante(config) in ["960", "armagedon"]:
		return ""
	# Sin reloj no hay tiempo que regalar.
	if valor == "tiempo" and not "+" in str(config.get("ritmo", "sin")):
		return ""
	return valor


static func es_armagedon(config: Dictionary) -> bool:
	return variante(config) == "armagedon"


## A quien le dice la pieza el "cerebro": "amigo" (dos personas por bando, en el mismo PC), "bot" (el motor es
## el cerebro de la persona) o "" si la partida no es de mano y cerebro.
static func cerebro(config: Dictionary) -> String:
	if variante(config) != "cerebro":
		return ""
	return "bot" if str(config.get("modo", "")) == "bot" else "amigo"


## La posicion de salida de esa partida y si es de Chess960. Una ventaja de pieza se la quita al bot.
static func salida(config: Dictionary) -> Dictionary:
	if config.has("fen"):
		return {"fen": str(config["fen"]), "es_960": bool(config.get("es_960", false))}
	if variante(config) == "960":
		return {"fen": Ajedrez960.fen(int(config.get("numero960", 518))), "es_960": true}
	return {"fen": fen_con_ventaja(ventaja(config), int(config.get("color", 0))), "es_960": false}


## La posicion clasica sin la pieza que el bot regala. "color_humano" es el de quien recibe la ventaja.
## Peon: el de f. Caballo: el de b. Torre: la de a (y ya no hay enroque largo). Dama: la dama.
static func fen_con_ventaja(que: String, color_humano: int) -> String:
	var piezas: String = "rnbqkbnr"
	var peones: String = "pppppppp"
	var enroque: String = "kq"
	match que:
		"peon":
			peones = "ppppp1pp"
		"caballo":
			piezas = "r1bqkbnr"
		"torre":
			piezas = "1nbqkbnr"
			enroque = "k"
		"dama":
			piezas = "rnb1kbnr"
		_:
			return Posicion.FEN_INICIAL
	if color_humano == Posicion.BLANCO:
		# El bot lleva las negras.
		return "%s/%s/8/8/8/8/PPPPPPPP/RNBQKBNR w KQ%s - 0 1" % [piezas, peones, enroque]
	return "rnbqkbnr/pppppppp/8/8/8/8/%s/%s w %skq - 0 1" % [peones.to_upper(), piezas.to_upper(), enroque.to_upper()]


## El reloj de esa partida. "ritmo" es "sin" o "minutos+segundos".
static func reloj(config: Dictionary) -> Reloj:
	if es_armagedon(config):
		var especial: Reloj = Reloj.crear(Reloj.Modo.FISCHER, ARMAGEDON_BLANCAS_MS, 0)
		especial.restante_ms[Posicion.NEGRO] = ARMAGEDON_NEGRAS_MS
		return especial
	var ritmo: String = str(config.get("ritmo", "sin"))
	if ritmo == "sin" or not "+" in ritmo:
		return Reloj.crear(Reloj.Modo.SIN_RELOJ, 0)
	var partes: PackedStringArray = ritmo.split("+")
	var modo: Reloj.Modo = Reloj.Modo.FISCHER
	match str(config.get("reloj_modo", "")):
		"bronstein":
			modo = Reloj.Modo.BRONSTEIN
		"retraso":
			modo = Reloj.Modo.RETRASO
	var nuevo: Reloj = Reloj.crear(modo, partes[0].to_int() * 60000, partes[1].to_int() * 1000)
	# Ventaja de tiempo: el bot juega con la mitad.
	if ventaja(config) == "tiempo":
		var bot: int = int(config.get("color", 0)) ^ 1
		@warning_ignore("integer_division")
		nuevo.restante_ms[bot] = nuevo.restante_ms[bot] / 2
	return nuevo


## Los tipos de pieza (1 a 6) con los que ese bando puede mover ahora.
static func tipos_con_jugada(p: Posicion) -> Array[int]:
	var tipos: Array[int] = []
	for j: int in p.legales():
		var tipo: int = Posicion.tipo_de(p.pieza(Posicion.desde_de(j)))
		if not tipos.has(tipo):
			tipos.append(tipo)
	tipos.sort()
	return tipos
