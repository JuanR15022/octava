class_name Notacion
extends RefCounted
## Jugadas como texto: SAN (la de los libros y el PGN, "Cf3", "exd5", "O-O") y UCI (la de los motores, "g1f3").

const LETRAS_PGN: String = " PNBRQK"
const LETRAS_ES: String = " PCATDR"


## Texto SAN de una jugada legal. "letras" decide el idioma de las piezas (LETRAS_PGN para guardar, LETRAS_ES para ver).
static func san(posicion: Posicion, j: int, letras: String = LETRAS_PGN) -> String:
	var texto: String = _san_sin_sufijo(posicion, j, posicion.legales(), letras)
	posicion.hacer(j)
	if posicion.en_jaque(posicion.turno):
		texto += "#" if posicion.legales().is_empty() else "+"
	posicion.deshacer()
	return texto


static func _san_sin_sufijo(posicion: Posicion, j: int, legales: PackedInt32Array, letras: String) -> String:
	var marca: int = Posicion.marca_de(j)
	if marca == Posicion.ENROQUE_CORTO:
		return "O-O"
	if marca == Posicion.ENROQUE_LARGO:
		return "O-O-O"
	var desde: int = Posicion.desde_de(j)
	var hacia: int = Posicion.hacia_de(j)
	var tipo: int = Posicion.tipo_de(posicion.pieza(desde))
	var captura: bool = posicion.pieza(hacia) != 0 or marca == Posicion.AL_PASO
	var texto: String = ""
	if tipo == Posicion.PEON:
		if captura:
			texto = char(97 + (desde & 7)) + "x"
		texto += Posicion.nombre_casilla(hacia)
		var promocion: int = Posicion.promocion_de(j)
		if promocion != 0:
			texto += "=" + letras[promocion]
		return texto
	texto = letras[tipo]
	var hay_otra: bool = false
	var misma_columna: bool = false
	var misma_fila: bool = false
	for otra: int in legales:
		if otra == j or Posicion.es_enroque(otra) or Posicion.hacia_de(otra) != hacia:
			continue
		var origen: int = Posicion.desde_de(otra)
		if Posicion.tipo_de(posicion.pieza(origen)) != tipo:
			continue
		hay_otra = true
		if (origen & 7) == (desde & 7):
			misma_columna = true
		if (origen >> 3) == (desde >> 3):
			misma_fila = true
	if hay_otra:
		if not misma_columna:
			texto += char(97 + (desde & 7))
		elif not misma_fila:
			texto += char(49 + (desde >> 3))
		else:
			texto += Posicion.nombre_casilla(desde)
	if captura:
		texto += "x"
	return texto + Posicion.nombre_casilla(hacia)


## Jugada legal que corresponde a un texto SAN, o JUGADA_NULA. Tolera "0-0", falta de "x", "+", "#", "!", "?" y
## desambiguaciones de mas ("Cbd7" cuando solo un caballo llega).
static func de_san(posicion: Posicion, texto: String, letras: String = LETRAS_PGN) -> int:
	var limpio: String = texto.strip_edges().replace("e.p.", "")
	while not limpio.is_empty() and limpio[limpio.length() - 1] in "+#!?":
		limpio = limpio.substr(0, limpio.length() - 1)
	if limpio.is_empty():
		return Posicion.JUGADA_NULA
	var legales: PackedInt32Array = posicion.legales()
	var enroque: String = limpio.replace("0", "O").replace("o", "O")
	if enroque == "O-O" or enroque == "O-O-O":
		var buscada: int = Posicion.ENROQUE_CORTO if enroque == "O-O" else Posicion.ENROQUE_LARGO
		for j: int in legales:
			if Posicion.marca_de(j) == buscada:
				return j
		return Posicion.JUGADA_NULA
	var promocion: int = 0
	var igual: int = limpio.find("=")
	if igual >= 0:
		promocion = letras.find(limpio.substr(igual + 1, 1).to_upper())
		limpio = limpio.substr(0, igual)
	elif limpio.length() >= 3 and letras.find(limpio[limpio.length() - 1]) >= 2 \
			and limpio[limpio.length() - 2].is_valid_int():
		promocion = letras.find(limpio[limpio.length() - 1])
		limpio = limpio.substr(0, limpio.length() - 1)
	if promocion < 0 or promocion == Posicion.PEON or promocion == Posicion.REY:
		return Posicion.JUGADA_NULA
	limpio = limpio.replace("x", "").replace("-", "")
	if limpio.length() < 2:
		return Posicion.JUGADA_NULA
	var tipo: int = Posicion.PEON
	var indice_letra: int = letras.find(limpio[0])
	if indice_letra >= 2:
		tipo = indice_letra
		limpio = limpio.substr(1)
	if limpio.length() < 2:
		return Posicion.JUGADA_NULA
	var hacia: int = Posicion.casilla_de(limpio.substr(limpio.length() - 2))
	if hacia < 0:
		return Posicion.JUGADA_NULA
	var pistas: String = limpio.substr(0, limpio.length() - 2)
	var encontrada: int = Posicion.JUGADA_NULA
	for j: int in legales:
		if Posicion.es_enroque(j) or Posicion.hacia_de(j) != hacia or Posicion.promocion_de(j) != promocion:
			continue
		var desde: int = Posicion.desde_de(j)
		if Posicion.tipo_de(posicion.pieza(desde)) != tipo:
			continue
		var encaja: bool = true
		for pista: String in pistas:
			if pista.is_valid_int():
				encaja = encaja and (desde >> 3) == pista.to_int() - 1
			else:
				encaja = encaja and (desde & 7) == pista.unicode_at(0) - 97
		if not encaja:
			continue
		if encontrada != Posicion.JUGADA_NULA:
			return Posicion.JUGADA_NULA
		encontrada = j
	return encontrada


## Texto UCI. En ajedrez clasico el enroque es "e1g1"; en Chess960, rey a la casilla de la torre ("e1h1").
static func uci(posicion: Posicion, j: int) -> String:
	var desde: int = Posicion.desde_de(j)
	var hacia: int = Posicion.hacia_de(j)
	if Posicion.es_enroque(j) and not posicion.ajedrez960:
		hacia = Posicion.destinos_enroque(posicion.turno, Posicion.marca_de(j))[0]
	var texto: String = Posicion.nombre_casilla(desde) + Posicion.nombre_casilla(hacia)
	var promocion: int = Posicion.promocion_de(j)
	if promocion != 0:
		texto += LETRAS_PGN[promocion].to_lower()
	return texto


static func de_uci(posicion: Posicion, texto: String) -> int:
	var limpio: String = texto.strip_edges().to_lower()
	for j: int in posicion.legales():
		if uci(posicion, j) == limpio:
			return j
		# Tambien se acepta el enroque escrito como "rey toma torre" en ajedrez clasico.
		if Posicion.es_enroque(j) and limpio == Posicion.nombre_casilla(Posicion.desde_de(j)) \
				+ Posicion.nombre_casilla(Posicion.hacia_de(j)):
			return j
	# Y al reves: en Chess960, el enroque escrito a la clasica ("e1g1"), como quedo en partidas guardadas antes.
	# Solo si ninguna jugada normal se escribe asi (va en una segunda vuelta para no pisar un paso del rey).
	if posicion.ajedrez960:
		for j: int in posicion.legales():
			if Posicion.es_enroque(j) and limpio == Posicion.nombre_casilla(Posicion.desde_de(j)) \
					+ Posicion.nombre_casilla(Posicion.destinos_enroque(posicion.turno, Posicion.marca_de(j))[0]):
				return j
	return Posicion.JUGADA_NULA
