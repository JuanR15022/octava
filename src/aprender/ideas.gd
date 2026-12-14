class_name Ideas
extends RefCounted
## Las ideas de una jugada que entiende una persona: que desarrolla, que libera, que prepara, que amenaza, que clava,
## que descubre, que defiende y que debilita. Todo se saca mirando el tablero antes y despues de la jugada: nada de
## esto es una opinion ni sale de la evaluacion del motor, asi que una frase armada con estas ideas solo cuenta cosas
## que se pueden comprobar en el tablero. Las casillas que nombra una idea van en "casillas" para el validador.

const VALOR: Array[int] = [0, 1, 3, 3, 5, 9, 100]
const CENTRO: Array[int] = [27, 28, 35, 36]
## Direcciones de los rayos (columna, fila) por tipo de pieza que se desliza.
const RECTAS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]
const DIAGONALES: Array[Vector2i] = [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]


## Las ideas de jugar "j" en "p". Devuelve un diccionario con claves que solo estan si la idea se cumple:
##   desarrolla (tipo), centro (true), libera (tipo de la pieza liberada), prepara_enroque (true),
##   columna (true: torre o dama a una columna sin peones propios), clava ({"clavada": tipo, "detras": tipo}),
##   descubre ({"pieza": tipo, "objetivo": tipo}), amenaza ({"tipo": tipo} o {"mate": true}),
##   defiende (tipo), salva (tipo), debilita_rey (true), mueve_rey_temprano (true).
static func de_jugada(p: Posicion, j: int) -> Dictionary:
	var ideas: Dictionary = {}
	if p == null or not p.es_legal(j):
		return ideas
	var color: int = p.turno
	var desde: int = Posicion.desde_de(j)
	var hacia: int = Posicion.hacia_de(j)
	var tipo: int = Posicion.tipo_de(p.pieza(desde))
	var enroque: bool = Posicion.es_enroque(j)
	var q: Posicion = p.copia()
	q.hacer(j)
	var destino: int = -1 if enroque else hacia
	var fila_base: int = 0 if color == Posicion.BLANCO else 7
	# Desarrollo: un caballo o un alfil que sale por primera vez de su fila de atras.
	if (tipo == Posicion.CABALLO or tipo == Posicion.ALFIL) and (desde >> 3) == fila_base and (hacia >> 3) != fila_base:
		ideas["desarrolla"] = tipo
	# Centro: un peon que llega al centro o una pieza que pasa a mirar mas casillas centrales.
	if not enroque:
		if tipo == Posicion.PEON and (hacia in CENTRO or (_columna(hacia) in [2, 3, 4, 5] and _avance(hacia, color) == 3)):
			ideas["centro"] = true
		elif tipo != Posicion.REY and tipo != Posicion.PEON and _centro_visto(q, hacia) >= 2 and _centro_visto(p, desde) < _centro_visto(q, hacia):
			ideas["centro"] = true
	# Libera: otra pieza propia (alfil, torre o dama) que estaba encerrada y ahora puede moverse.
	var liberada: int = _liberada(p, q, color, desde, hacia)
	if liberada != 0:
		ideas["libera"] = liberada
	# Prepara el enroque: antes no se podia enrocar y despues si (si fuera otra vez su turno).
	if not enroque and tipo != Posicion.REY and _enroques_posibles(q, color) > _enroques_posibles(p, color):
		ideas["prepara_enroque"] = true
	# Torre o dama a una columna sin peones propios.
	if tipo == Posicion.TORRE and not enroque and _columna(desde) != _columna(hacia) \
			and not _hay_peon_propio(q, _columna(hacia), color):
		ideas["columna"] = true
	if destino >= 0 and tipo in [Posicion.ALFIL, Posicion.TORRE, Posicion.DAMA]:
		var clavada: Dictionary = _clavada(q, destino, color)
		if not clavada.is_empty() and _clavada(p, desde, color).is_empty():
			ideas["clava"] = clavada
	var descubierta: Dictionary = _descubierta(p, q, color, desde)
	if not descubierta.is_empty():
		ideas["descubre"] = descubierta
	var amenaza: Dictionary = _amenaza(p, q, color)
	if not amenaza.is_empty():
		ideas["amenaza"] = amenaza
	# Defiende: una pieza propia que estaba en peligro deja de estarlo (sin ser la que se mueve).
	var salvada: int = _salvada(p, q, color, desde, destino)
	if salvada != 0:
		ideas["salva" if salvada < 0 else "defiende"] = absi(salvada)
	# Debilita el rey: un peon del enroque que avanza.
	if tipo == Posicion.PEON and _rey_enrocado(p, color) and absi(_columna(desde) - _columna(p.reyes[color])) <= 1 \
			and _avance(desde, color) == 1:
		ideas["debilita_rey"] = true
	if tipo == Posicion.REY and not enroque and p.numero <= 15 and not p.en_jaque(color) and _tenia_derecho(p, color):
		ideas["mueve_rey_temprano"] = true
	return ideas


static func _columna(casilla: int) -> int:
	return casilla & 7


## En que fila esta la casilla contando desde el lado propio (0 = la fila de atras).
static func _avance(casilla: int, color: int) -> int:
	return (casilla >> 3) if color == Posicion.BLANCO else 7 - (casilla >> 3)


## Casillas a las que llega la pieza de "casilla" (vacias o con una pieza rival), sin mirar si deja al rey en jaque.
static func alcance(p: Posicion, casilla: int) -> PackedInt32Array:
	var lista: PackedInt32Array = PackedInt32Array()
	var pieza: int = p.pieza(casilla)
	if pieza == 0:
		return lista
	var espejo: Posicion = p.copia()
	espejo.turno = Posicion.color_de(pieza)
	espejo.al_paso = -1
	for m: int in espejo.generar_pseudo():
		if Posicion.desde_de(m) == casilla and not Posicion.es_enroque(m):
			lista.append(Posicion.hacia_de(m))
	return lista


## Casillas que ataca la pieza (para un peon, sus dos diagonales; para las demas, su alcance).
static func ataques(p: Posicion, casilla: int) -> PackedInt32Array:
	var pieza: int = p.pieza(casilla)
	if Posicion.tipo_de(pieza) != Posicion.PEON:
		return alcance(p, casilla)
	var lista: PackedInt32Array = PackedInt32Array()
	var paso: int = 8 if Posicion.color_de(pieza) == Posicion.BLANCO else -8
	for lado: int in [-1, 1]:
		var columna: int = _columna(casilla) + lado
		var destino: int = casilla + paso + lado
		if columna >= 0 and columna < 8 and destino >= 0 and destino < 64:
			lista.append(destino)
	return lista


static func _centro_visto(p: Posicion, casilla: int) -> int:
	var cuantas: int = 0
	for destino: int in ataques(p, casilla):
		if destino in CENTRO:
			cuantas += 1
	return cuantas


static func _liberada(p: Posicion, q: Posicion, color: int, desde: int, hacia: int) -> int:
	var mejor: int = 0
	for casilla: int in 64:
		var pieza: int = q.pieza(casilla)
		if pieza == 0 or Posicion.color_de(pieza) != color or casilla == hacia or casilla == desde:
			continue
		var tipo: int = Posicion.tipo_de(pieza)
		if not tipo in [Posicion.ALFIL, Posicion.TORRE, Posicion.DAMA] or p.pieza(casilla) != pieza:
			continue
		var antes: int = alcance(p, casilla).size()
		var despues: int = alcance(q, casilla).size()
		# Encerrada de verdad (a lo sumo una casilla) y ahora con camino.
		if antes <= 1 and despues >= antes + 2 and (mejor == 0 or tipo == Posicion.ALFIL):
			mejor = tipo
	return mejor


## Cuantos enroques podria hacer "color" si le tocara mover en "p".
static func _enroques_posibles(p: Posicion, color: int) -> int:
	if p.en_jaque(color):
		return 0
	var espejo: Posicion = p.copia()
	espejo.turno = color
	espejo.al_paso = -1
	var cuantos: int = 0
	for m: int in espejo.legales():
		if Posicion.es_enroque(m):
			cuantos += 1
	return cuantos


static func _tenia_derecho(p: Posicion, color: int) -> bool:
	return p.torres_enroque[color * 2] >= 0 or p.torres_enroque[color * 2 + 1] >= 0


static func _hay_peon_propio(p: Posicion, columna: int, color: int) -> bool:
	for fila: int in 8:
		if p.pieza(fila * 8 + columna) == (Posicion.PEON | (color << 3)):
			return true
	return false


static func _rey_enrocado(p: Posicion, color: int) -> bool:
	var rey: int = p.reyes[color]
	return _avance(rey, color) == 0 and _columna(rey) in [0, 1, 2, 6, 7]


static func _rayos_de(tipo: int) -> Array[Vector2i]:
	if tipo == Posicion.ALFIL:
		return DIAGONALES
	if tipo == Posicion.TORRE:
		return RECTAS
	var todos: Array[Vector2i] = []
	todos.append_array(RECTAS)
	todos.append_array(DIAGONALES)
	return todos


## Si la pieza de "casilla" clava una pieza rival contra otra mas valiosa (o contra el rey). {} si no.
static func _clavada(p: Posicion, casilla: int, color: int) -> Dictionary:
	var tipo: int = Posicion.tipo_de(p.pieza(casilla))
	for rayo: Vector2i in _rayos_de(tipo):
		var c: int = _columna(casilla) + rayo.x
		var f: int = (casilla >> 3) + rayo.y
		var primera: int = -1
		while c >= 0 and c < 8 and f >= 0 and f < 8:
			var aqui: int = f * 8 + c
			var otra: int = p.pieza(aqui)
			if otra != 0:
				if Posicion.color_de(otra) == color:
					break
				if primera < 0:
					primera = aqui
				else:
					var delante: int = Posicion.tipo_de(p.pieza(primera))
					var detras: int = Posicion.tipo_de(otra)
					if delante != Posicion.REY and VALOR[detras] > VALOR[delante] and VALOR[delante] < VALOR[tipo] + 3:
						return {"clavada": delante, "detras": detras}
					break
			c += rayo.x
			f += rayo.y
	return {}


## Si al mover la pieza de "desde" otra pieza propia (que se desliza) queda atacando algo valioso que antes no veia.
static func _descubierta(p: Posicion, q: Posicion, color: int, desde: int) -> Dictionary:
	for casilla: int in 64:
		var pieza: int = q.pieza(casilla)
		if pieza == 0 or Posicion.color_de(pieza) != color or p.pieza(casilla) != pieza:
			continue
		var tipo: int = Posicion.tipo_de(pieza)
		if not tipo in [Posicion.ALFIL, Posicion.TORRE, Posicion.DAMA]:
			continue
		var antes: PackedInt32Array = alcance(p, casilla)
		for objetivo: int in alcance(q, casilla):
			var otra: int = q.pieza(objetivo)
			if otra == 0 or Posicion.color_de(otra) == color or objetivo in antes:
				continue
			var tipo_objetivo: int = Posicion.tipo_de(otra)
			# Tiene que pasar por donde estaba la pieza que se movio, y valer la pena.
			if not _entre(casilla, objetivo, desde):
				continue
			if tipo_objetivo == Posicion.REY or VALOR[tipo_objetivo] > VALOR[tipo] or not q.atacada(objetivo, 1 - color):
				if tipo_objetivo != Posicion.PEON:
					return {"pieza": tipo, "objetivo": tipo_objetivo}
	return {}


## Si "medio" esta en la linea recta entre "a" y "b" (sin contarlas).
static func _entre(a: int, b: int, medio: int) -> bool:
	var dc: int = _columna(b) - _columna(a)
	var df: int = (b >> 3) - (a >> 3)
	var pasos: int = maxi(absi(dc), absi(df))
	if pasos <= 1 or (dc != 0 and df != 0 and absi(dc) != absi(df)):
		return false
	var sc: int = signi(dc)
	var sf: int = signi(df)
	for i: int in range(1, pasos):
		if (_columna(a) + sc * i) + ((a >> 3) + sf * i) * 8 == medio:
			return true
	return false


## Lo que "color" ganaria si pudiera volver a mover: mate, o la mejor pieza rival que queda atacada sin defensa o
## por una pieza de menos valor. Solo cuenta si es nuevo (antes de la jugada no estaba).
static func _amenaza(p: Posicion, q: Posicion, color: int) -> Dictionary:
	if q.en_jaque(1 - color) or q.legales().is_empty():
		return {}
	var espejo: Posicion = q.copia()
	espejo.turno = color
	espejo.al_paso = -1
	if espejo.en_jaque(1 - color):
		return {}
	if _mate_en_una(espejo, color) and not _mate_en_una(p, color):
		return {"mate": true}
	var mejor_antes: Dictionary = _mejor_ganancia(p, color)
	var mejor: Dictionary = _mejor_ganancia(espejo, color)
	if mejor.is_empty() or int(mejor["casilla"]) == int(mejor_antes.get("casilla", -1)):
		return {}
	return {"tipo": int(mejor["tipo"])}


static func _mate_en_una(p: Posicion, color: int) -> bool:
	var espejo: Posicion = p.copia()
	espejo.turno = color
	espejo.al_paso = -1
	if espejo.en_jaque(1 - color):
		return false
	# Solo las jugadas que dan jaque pueden ser mate: las demas no se miran (asi es barato).
	for m: int in espejo.legales():
		espejo.hacer(m)
		var mate: bool = espejo.en_jaque(1 - color) and espejo.legales().is_empty()
		espejo.deshacer()
		if mate:
			return true
	return false


## La pieza rival mas valiosa que "color" (al que le toca en "p") puede ganar ya: sin defensa o por una pieza
## de menos valor. {} si no hay.
static func _mejor_ganancia(p: Posicion, color: int) -> Dictionary:
	var mejor: Dictionary = {}
	var ganancia: int = 0
	if p.turno != color:
		return mejor
	for m: int in p.legales():
		var objetivo: int = Posicion.hacia_de(m)
		var otra: int = p.pieza(objetivo)
		if otra == 0 or Posicion.es_enroque(m) or Posicion.color_de(otra) == color:
			continue
		var tipo: int = Posicion.tipo_de(otra)
		var atacante: int = Posicion.tipo_de(p.pieza(Posicion.desde_de(m)))
		var gana: int = VALOR[tipo] if not p.atacada(objetivo, 1 - color) else VALOR[tipo] - VALOR[atacante]
		if gana >= 1 and gana > ganancia:
			ganancia = gana
			mejor = {"tipo": tipo, "casilla": objetivo}
	return mejor


## Una pieza propia esta en peligro si la atacan y no esta defendida, o si la ataca una pieza de menos valor.
static func en_peligro(p: Posicion, casilla: int) -> bool:
	var pieza: int = p.pieza(casilla)
	if pieza == 0 or Posicion.tipo_de(pieza) == Posicion.REY:
		return false
	var color: int = Posicion.color_de(pieza)
	if not p.atacada(casilla, 1 - color):
		return false
	if not p.atacada(casilla, color):
		return true
	var espejo: Posicion = p.copia()
	espejo.turno = 1 - color
	espejo.al_paso = -1
	for m: int in espejo.generar_pseudo():
		if Posicion.hacia_de(m) == casilla and VALOR[Posicion.tipo_de(espejo.pieza(Posicion.desde_de(m)))] < VALOR[Posicion.tipo_de(pieza)]:
			return true
	return false


## Tipo de la pieza propia que deja de estar en peligro: positivo si es otra (la defiende), negativo si es la que se
## movio (la salva). 0 si ninguna.
static func _salvada(p: Posicion, q: Posicion, color: int, desde: int, destino: int) -> int:
	if destino >= 0 and en_peligro(p, desde) and not en_peligro(q, destino) and Posicion.tipo_de(p.pieza(desde)) != Posicion.PEON:
		return -Posicion.tipo_de(p.pieza(desde))
	var mejor: int = 0
	for casilla: int in 64:
		var pieza: int = p.pieza(casilla)
		if pieza == 0 or Posicion.color_de(pieza) != color or casilla == desde or q.pieza(casilla) != pieza:
			continue
		if en_peligro(p, casilla) and not en_peligro(q, casilla) and VALOR[Posicion.tipo_de(pieza)] > VALOR[mejor]:
			mejor = Posicion.tipo_de(pieza)
	return mejor
