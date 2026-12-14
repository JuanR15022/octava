class_name Posicion
extends RefCounted
## Una posicion de ajedrez completa y su generador de jugadas legales. Reglas puras: sin nodos, sin pantalla, sin motor.
##
## Casillas: 0 = a1, 7 = h1, 56 = a8, 63 = h8 (columna = c & 7, fila = c >> 3).
## Piezas: 0 vacia; tipo en los 3 bits bajos (PEON..REY); bit 8 = negra.
## Jugada (int): desde | hacia << 6 | promocion << 12 | marca << 15. La jugada 0 no existe (JUGADA_NULA).
## El enroque se guarda como "el rey va a la casilla de su torre": asi sirve igual en ajedrez clasico y en Chess960.

const BLANCO: int = 0
const NEGRO: int = 1

const PEON: int = 1
const CABALLO: int = 2
const ALFIL: int = 3
const TORRE: int = 4
const DAMA: int = 5
const REY: int = 6

const NORMAL: int = 0
const DOBLE: int = 1
const AL_PASO: int = 2
const ENROQUE_CORTO: int = 3
const ENROQUE_LARGO: int = 4

const JUGADA_NULA: int = 0
const FEN_INICIAL: String = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
const LETRAS_FEN: String = " PNBRQK"
const _DATOS_PILA: int = 8

static var _caballo: Array[PackedInt32Array] = []
static var _rey: Array[PackedInt32Array] = []
## _rayos[casilla * 8 + direccion]: 0-3 lineas rectas (torre), 4-7 diagonales (alfil).
static var _rayos: Array[PackedInt32Array] = []

var casillas: PackedInt32Array = PackedInt32Array()
var turno: int = BLANCO
## Casilla de la torre con derecho a enroque, o -1: [blanco corto, blanco largo, negro corto, negro largo].
var torres_enroque: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var al_paso: int = -1
## Medias jugadas desde la ultima captura o avance de peon (regla de las 50 y 75 jugadas).
var medio_reloj: int = 0
var numero: int = 1
var reyes: PackedInt32Array = PackedInt32Array([-1, -1])
var ajedrez960: bool = false
var _pila: PackedInt32Array = PackedInt32Array()


static func _static_init() -> void:
	var saltos_caballo: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, -1), Vector2i(1, -2),
		Vector2i(-1, -2), Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, 2)]
	var direcciones: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
	for casilla: int in 64:
		var columna: int = casilla & 7
		var fila: int = casilla >> 3
		var destinos_caballo: PackedInt32Array = PackedInt32Array()
		for salto: Vector2i in saltos_caballo:
			if _dentro(columna + salto.x, fila + salto.y):
				destinos_caballo.append((fila + salto.y) * 8 + columna + salto.x)
		_caballo.append(destinos_caballo)
		var destinos_rey: PackedInt32Array = PackedInt32Array()
		for direccion: Vector2i in direcciones:
			if _dentro(columna + direccion.x, fila + direccion.y):
				destinos_rey.append((fila + direccion.y) * 8 + columna + direccion.x)
			var rayo: PackedInt32Array = PackedInt32Array()
			var c: int = columna + direccion.x
			var f: int = fila + direccion.y
			while _dentro(c, f):
				rayo.append(f * 8 + c)
				c += direccion.x
				f += direccion.y
			_rayos.append(rayo)
		_rey.append(destinos_rey)


static func _dentro(columna: int, fila: int) -> bool:
	return columna >= 0 and columna < 8 and fila >= 0 and fila < 8


func _init() -> void:
	casillas.resize(64)


# --- Jugadas como enteros -------------------------------------------------------------------------------------------

static func jugada(desde: int, hacia: int, promocion: int = 0, marca: int = NORMAL) -> int:
	return desde | (hacia << 6) | (promocion << 12) | (marca << 15)


static func desde_de(j: int) -> int:
	return j & 63


static func hacia_de(j: int) -> int:
	return (j >> 6) & 63


static func promocion_de(j: int) -> int:
	return (j >> 12) & 7


static func marca_de(j: int) -> int:
	return (j >> 15) & 7


static func es_enroque(j: int) -> bool:
	var marca: int = (j >> 15) & 7
	return marca == ENROQUE_CORTO or marca == ENROQUE_LARGO


static func nombre_casilla(casilla: int) -> String:
	return char(97 + (casilla & 7)) + char(49 + (casilla >> 3))


## Casilla de un texto como "e4", o -1.
static func casilla_de(texto: String) -> int:
	if texto.length() != 2:
		return -1
	var columna: int = texto.unicode_at(0) - 97
	var fila: int = texto.unicode_at(1) - 49
	if not _dentro(columna, fila):
		return -1
	return fila * 8 + columna


## Donde quedan el rey y la torre tras un enroque: [rey, torre].
static func destinos_enroque(color: int, marca: int) -> PackedInt32Array:
	var base: int = color * 56
	if marca == ENROQUE_CORTO:
		return PackedInt32Array([base + 6, base + 5])
	return PackedInt32Array([base + 2, base + 3])


# --- Consultas ------------------------------------------------------------------------------------------------------

func pieza(casilla: int) -> int:
	return casillas[casilla]


static func color_de(p: int) -> int:
	return p >> 3


static func tipo_de(p: int) -> int:
	return p & 7


func copia() -> Posicion:
	var otra: Posicion = Posicion.new()
	otra.casillas = casillas.duplicate()
	otra.turno = turno
	otra.torres_enroque = torres_enroque.duplicate()
	otra.al_paso = al_paso
	otra.medio_reloj = medio_reloj
	otra.numero = numero
	otra.reyes = reyes.duplicate()
	otra.ajedrez960 = ajedrez960
	return otra


## Verdadero si alguna pieza del color "por" ataca la casilla.
func atacada(casilla: int, por: int) -> bool:
	var c: PackedInt32Array = casillas
	var columna: int = casilla & 7
	var bit: int = por << 3
	if por == BLANCO:
		if columna > 0 and casilla >= 9 and c[casilla - 9] == PEON:
			return true
		if columna < 7 and casilla >= 7 and c[casilla - 7] == PEON:
			return true
	else:
		if columna > 0 and casilla <= 56 and c[casilla + 7] == (PEON | 8):
			return true
		if columna < 7 and casilla <= 54 and c[casilla + 9] == (PEON | 8):
			return true
	var caballo: int = CABALLO | bit
	for destino: int in _caballo[casilla]:
		if c[destino] == caballo:
			return true
	var rey: int = REY | bit
	for destino: int in _rey[casilla]:
		if c[destino] == rey:
			return true
	var dama: int = DAMA | bit
	var torre: int = TORRE | bit
	var alfil: int = ALFIL | bit
	var base: int = casilla * 8
	for direccion: int in 8:
		for destino: int in _rayos[base + direccion]:
			var p: int = c[destino]
			if p == 0:
				continue
			if p == dama or (direccion < 4 and p == torre) or (direccion >= 4 and p == alfil):
				return true
			break
	return false


func en_jaque(color: int) -> bool:
	return atacada(reyes[color], color ^ 1)


# --- Generacion -----------------------------------------------------------------------------------------------------

## Jugadas que respetan como se mueve cada pieza, sin comprobar si dejan al rey propio en jaque.
func generar_pseudo() -> PackedInt32Array:
	var lista: PackedInt32Array = PackedInt32Array()
	var c: PackedInt32Array = casillas
	var color: int = turno
	for casilla: int in 64:
		var p: int = c[casilla]
		if p == 0 or (p >> 3) != color:
			continue
		var tipo: int = p & 7
		if tipo == PEON:
			_peon(casilla, color, lista)
		elif tipo == CABALLO:
			_saltos(casilla, _caballo[casilla], color, lista)
		elif tipo == REY:
			_saltos(casilla, _rey[casilla], color, lista)
		elif tipo == ALFIL:
			_deslizar(casilla, 4, 8, color, lista)
		elif tipo == TORRE:
			_deslizar(casilla, 0, 4, color, lista)
		else:
			_deslizar(casilla, 0, 8, color, lista)
	_enroques(color, lista)
	return lista


func legales() -> PackedInt32Array:
	var lista: PackedInt32Array = PackedInt32Array()
	var color: int = turno
	var rival: int = color ^ 1
	for j: int in generar_pseudo():
		hacer(j)
		if not atacada(reyes[color], rival):
			lista.append(j)
		deshacer()
	return lista


func es_legal(j: int) -> bool:
	return j != JUGADA_NULA and legales().has(j)


func perft(profundidad: int) -> int:
	if profundidad <= 0:
		return 1
	var lista: PackedInt32Array = legales()
	if profundidad == 1:
		return lista.size()
	var total: int = 0
	for j: int in lista:
		hacer(j)
		total += perft(profundidad - 1)
		deshacer()
	return total


func _saltos(casilla: int, destinos: PackedInt32Array, color: int, lista: PackedInt32Array) -> void:
	var c: PackedInt32Array = casillas
	for destino: int in destinos:
		var p: int = c[destino]
		if p == 0 or (p >> 3) != color:
			lista.append(casilla | (destino << 6))


func _deslizar(casilla: int, primera: int, ultima: int, color: int, lista: PackedInt32Array) -> void:
	var c: PackedInt32Array = casillas
	var base: int = casilla * 8
	for direccion: int in range(primera, ultima):
		for destino: int in _rayos[base + direccion]:
			var p: int = c[destino]
			if p == 0:
				lista.append(casilla | (destino << 6))
				continue
			if (p >> 3) != color:
				lista.append(casilla | (destino << 6))
			break


func _peon(casilla: int, color: int, lista: PackedInt32Array) -> void:
	var c: PackedInt32Array = casillas
	var columna: int = casilla & 7
	var fila: int = casilla >> 3
	if color == BLANCO:
		var corona: bool = fila == 6
		var frente: int = casilla + 8
		if c[frente] == 0:
			if corona:
				_promociones(casilla, frente, lista)
			else:
				lista.append(casilla | (frente << 6))
				if fila == 1 and c[casilla + 16] == 0:
					lista.append(casilla | ((casilla + 16) << 6) | (DOBLE << 15))
		if columna > 0:
			_captura_peon(casilla, casilla + 7, corona, color, lista)
		if columna < 7:
			_captura_peon(casilla, casilla + 9, corona, color, lista)
	else:
		var corona: bool = fila == 1
		var frente: int = casilla - 8
		if c[frente] == 0:
			if corona:
				_promociones(casilla, frente, lista)
			else:
				lista.append(casilla | (frente << 6))
				if fila == 6 and c[casilla - 16] == 0:
					lista.append(casilla | ((casilla - 16) << 6) | (DOBLE << 15))
		if columna > 0:
			_captura_peon(casilla, casilla - 9, corona, color, lista)
		if columna < 7:
			_captura_peon(casilla, casilla - 7, corona, color, lista)


func _captura_peon(casilla: int, destino: int, corona: bool, color: int, lista: PackedInt32Array) -> void:
	var p: int = casillas[destino]
	if p != 0:
		if (p >> 3) != color:
			if corona:
				_promociones(casilla, destino, lista)
			else:
				lista.append(casilla | (destino << 6))
	elif destino == al_paso:
		lista.append(casilla | (destino << 6) | (AL_PASO << 15))


func _promociones(casilla: int, destino: int, lista: PackedInt32Array) -> void:
	var base: int = casilla | (destino << 6)
	lista.append(base | (DAMA << 12))
	lista.append(base | (TORRE << 12))
	lista.append(base | (ALFIL << 12))
	lista.append(base | (CABALLO << 12))


func _enroques(color: int, lista: PackedInt32Array) -> void:
	var c: PackedInt32Array = casillas
	var rey: int = reyes[color]
	var rival: int = color ^ 1
	for lado: int in 2:
		var torre: int = torres_enroque[color * 2 + lado]
		if torre < 0:
			continue
		var marca: int = ENROQUE_CORTO if lado == 0 else ENROQUE_LARGO
		var destinos: PackedInt32Array = destinos_enroque(color, marca)
		var libre: bool = true
		# Todo lo que recorren el rey y la torre debe estar vacio, salvo ellos mismos.
		for casilla: int in range(mini(mini(rey, destinos[0]), mini(torre, destinos[1])),
				maxi(maxi(rey, destinos[0]), maxi(torre, destinos[1])) + 1):
			if casilla != rey and casilla != torre and c[casilla] != 0:
				libre = false
				break
		if not libre:
			continue
		# El rey no puede salir de jaque, pasar por jaque ni llegar a jaque.
		for casilla: int in range(mini(rey, destinos[0]), maxi(rey, destinos[0]) + 1):
			if atacada(casilla, rival):
				libre = false
				break
		if libre:
			lista.append(rey | (torre << 6) | (marca << 15))


# --- Hacer y deshacer -----------------------------------------------------------------------------------------------

## Aplica una jugada (se supone al menos pseudolegal). Siempre se puede revertir con deshacer().
func hacer(j: int) -> void:
	var c: PackedInt32Array = casillas
	var desde: int = j & 63
	var hacia: int = (j >> 6) & 63
	var promocion: int = (j >> 12) & 7
	var marca: int = (j >> 15) & 7
	var color: int = turno
	var p: int = c[desde]
	var tipo: int = p & 7
	var capturada: int = 0
	var derechos: PackedInt32Array = torres_enroque
	_pila.append(j)
	_pila.append(derechos[0])
	_pila.append(derechos[1])
	_pila.append(derechos[2])
	_pila.append(derechos[3])
	_pila.append(al_paso)
	_pila.append(medio_reloj)
	if marca == ENROQUE_CORTO or marca == ENROQUE_LARGO:
		var destinos: PackedInt32Array = destinos_enroque(color, marca)
		var torre: int = c[hacia]
		c[desde] = 0
		c[hacia] = 0
		c[destinos[0]] = p
		c[destinos[1]] = torre
		reyes[color] = destinos[0]
	elif marca == AL_PASO:
		var victima: int = hacia - 8 if color == BLANCO else hacia + 8
		capturada = c[victima]
		c[victima] = 0
		c[hacia] = p
		c[desde] = 0
	else:
		capturada = c[hacia]
		c[hacia] = ((color << 3) | promocion) if promocion != 0 else p
		c[desde] = 0
		if tipo == REY:
			reyes[color] = hacia
	_pila.append(capturada)
	al_paso = ((desde + hacia) >> 1) if marca == DOBLE else -1
	if tipo == REY:
		derechos[color * 2] = -1
		derechos[color * 2 + 1] = -1
	for i: int in 4:
		if derechos[i] == desde or derechos[i] == hacia:
			derechos[i] = -1
	medio_reloj = 0 if (tipo == PEON or capturada != 0) else medio_reloj + 1
	if color == NEGRO:
		numero += 1
	turno = color ^ 1


func deshacer() -> void:
	var c: PackedInt32Array = casillas
	var tope: int = _pila.size() - _DATOS_PILA
	var j: int = _pila[tope]
	var capturada: int = _pila[tope + 7]
	var desde: int = j & 63
	var hacia: int = (j >> 6) & 63
	var promocion: int = (j >> 12) & 7
	var marca: int = (j >> 15) & 7
	turno ^= 1
	var color: int = turno
	if color == NEGRO:
		numero -= 1
	torres_enroque[0] = _pila[tope + 1]
	torres_enroque[1] = _pila[tope + 2]
	torres_enroque[2] = _pila[tope + 3]
	torres_enroque[3] = _pila[tope + 4]
	al_paso = _pila[tope + 5]
	medio_reloj = _pila[tope + 6]
	_pila.resize(tope)
	if marca == ENROQUE_CORTO or marca == ENROQUE_LARGO:
		var destinos: PackedInt32Array = destinos_enroque(color, marca)
		var rey: int = c[destinos[0]]
		var torre: int = c[destinos[1]]
		c[destinos[0]] = 0
		c[destinos[1]] = 0
		c[desde] = rey
		c[hacia] = torre
		reyes[color] = desde
	elif marca == AL_PASO:
		c[desde] = c[hacia]
		c[hacia] = 0
		c[hacia - 8 if color == BLANCO else hacia + 8] = capturada
	else:
		var p: int = c[hacia]
		if promocion != 0:
			p = (color << 3) | PEON
		c[desde] = p
		c[hacia] = capturada
		if (p & 7) == REY:
			reyes[color] = desde


# --- FEN ------------------------------------------------------------------------------------------------------------

static func desde_fen(fen: String) -> Posicion:
	var posicion: Posicion = Posicion.new()
	if not posicion.cargar_fen(fen).is_empty():
		return null
	return posicion


static func inicial() -> Posicion:
	return desde_fen(FEN_INICIAL)


## Carga una posicion en FEN (acepta enroques KQkq y tambien por letra de columna, como en Chess960).
## Devuelve "" si todo va bien, o el motivo del error.
func cargar_fen(fen: String) -> String:
	var partes: PackedStringArray = fen.strip_edges().split(" ", false)
	if partes.size() < 2:
		return "faltan campos"
	var filas: PackedStringArray = partes[0].split("/")
	if filas.size() != 8:
		return "el tablero no tiene 8 filas"
	var nuevas: PackedInt32Array = PackedInt32Array()
	nuevas.resize(64)
	var nuevos_reyes: PackedInt32Array = PackedInt32Array([-1, -1])
	for i: int in 8:
		var fila: int = 7 - i
		var columna: int = 0
		for letra: String in filas[i]:
			if letra.is_valid_int():
				columna += letra.to_int()
				continue
			var tipo: int = LETRAS_FEN.find(letra.to_upper())
			if tipo < 1 or columna > 7:
				return "fila %d mal escrita" % (fila + 1)
			var color: int = BLANCO if letra == letra.to_upper() else NEGRO
			if tipo == PEON and (fila == 0 or fila == 7):
				return "hay un peon en la primera o la ultima fila"
			if tipo == REY:
				if nuevos_reyes[color] >= 0:
					return "hay dos reyes del mismo color"
				nuevos_reyes[color] = fila * 8 + columna
			nuevas[fila * 8 + columna] = (color << 3) | tipo
			columna += 1
		if columna != 8:
			return "fila %d no suma 8 casillas" % (fila + 1)
	if nuevos_reyes[0] < 0 or nuevos_reyes[1] < 0:
		return "falta un rey"
	if partes[1] != "w" and partes[1] != "b":
		return "turno desconocido"
	casillas = nuevas
	reyes = nuevos_reyes
	turno = BLANCO if partes[1] == "w" else NEGRO
	_pila.clear()
	torres_enroque = PackedInt32Array([-1, -1, -1, -1])
	ajedrez960 = false
	if partes.size() > 2 and partes[2] != "-":
		for letra: String in partes[2]:
			var error: String = _leer_enroque(letra)
			if not error.is_empty():
				return error
	al_paso = -1
	if partes.size() > 3 and partes[3] != "-":
		al_paso = casilla_de(partes[3])
		var fila_valida: int = 5 if turno == BLANCO else 2
		if al_paso < 0 or (al_paso >> 3) != fila_valida:
			return "casilla al paso imposible"
	medio_reloj = partes[4].to_int() if partes.size() > 4 and partes[4].is_valid_int() else 0
	numero = maxi(1, partes[5].to_int()) if partes.size() > 5 and partes[5].is_valid_int() else 1
	if atacada(reyes[turno ^ 1], turno):
		return "el bando que no mueve esta en jaque"
	return ""


func _leer_enroque(letra: String) -> String:
	var color: int = BLANCO if letra == letra.to_upper() else NEGRO
	var base: int = color * 56
	var rey: int = reyes[color]
	if (rey >> 3) != color * 7:
		return "enroque sin el rey en su fila"
	var torre_propia: int = (color << 3) | TORRE
	var casilla_torre: int = -1
	var mayuscula: String = letra.to_upper()
	if mayuscula == "K":
		for casilla: int in range(base + 7, rey, -1):
			if casillas[casilla] == torre_propia:
				casilla_torre = casilla
				break
	elif mayuscula == "Q":
		for casilla: int in range(base, rey):
			if casillas[casilla] == torre_propia:
				casilla_torre = casilla
				break
	else:
		var columna: int = mayuscula.unicode_at(0) - 65
		if columna < 0 or columna > 7 or casillas[base + columna] != torre_propia:
			return "enroque sin torre"
		casilla_torre = base + columna
	if casilla_torre < 0:
		return "enroque sin torre"
	var lado: int = 0 if casilla_torre > rey else 1
	torres_enroque[color * 2 + lado] = casilla_torre
	if (rey & 7) != 4 or (casilla_torre & 7) != (7 if lado == 0 else 0):
		ajedrez960 = true
	return ""


func fen() -> String:
	var texto: String = ""
	for i: int in 8:
		var fila: int = 7 - i
		var vacias: int = 0
		for columna: int in 8:
			var p: int = casillas[fila * 8 + columna]
			if p == 0:
				vacias += 1
				continue
			if vacias > 0:
				texto += str(vacias)
				vacias = 0
			var letra: String = LETRAS_FEN[p & 7]
			texto += letra if (p >> 3) == BLANCO else letra.to_lower()
		if vacias > 0:
			texto += str(vacias)
		if i < 7:
			texto += "/"
	texto += " w " if turno == BLANCO else " b "
	texto += _fen_enroques()
	texto += " " + (nombre_casilla(al_paso) if al_paso >= 0 else "-")
	texto += " %d %d" % [medio_reloj, numero]
	return texto


func _fen_enroques() -> String:
	var texto: String = ""
	var letras: String = "KQkq"
	for i: int in 4:
		var torre: int = torres_enroque[i]
		if torre < 0:
			continue
		if ajedrez960:
			var letra: String = char(65 + (torre & 7))
			texto += letra if i < 2 else letra.to_lower()
		else:
			texto += letras[i]
	return texto if not texto.is_empty() else "-"


## Huella para la regla de repeticion: mismas piezas, mismo turno, mismos enroques y misma captura al paso POSIBLE.
func clave() -> String:
	var texto: String = casillas.to_byte_array().hex_encode()
	texto += "w" if turno == BLANCO else "b"
	texto += "%d,%d,%d,%d" % [torres_enroque[0], torres_enroque[1], torres_enroque[2], torres_enroque[3]]
	if al_paso >= 0:
		for j: int in legales():
			if ((j >> 15) & 7) == AL_PASO:
				texto += "p%d" % al_paso
				break
	return texto


## Verdadero si ningun bando puede dar mate ni con ayuda del rival (rey solo, o con una pieza menor, o solo alfiles
## del mismo color de casilla).
func material_insuficiente() -> bool:
	var caballos: int = 0
	var alfiles_claros: int = 0
	var alfiles_oscuros: int = 0
	for casilla: int in 64:
		var tipo: int = casillas[casilla] & 7
		if tipo == PEON or tipo == TORRE or tipo == DAMA:
			return false
		if tipo == CABALLO:
			caballos += 1
		elif tipo == ALFIL:
			if (((casilla & 7) + (casilla >> 3)) & 1) == 1:
				alfiles_claros += 1
			else:
				alfiles_oscuros += 1
	if caballos == 0:
		return alfiles_claros == 0 or alfiles_oscuros == 0
	return caballos == 1 and alfiles_claros + alfiles_oscuros == 0


## Verdadero si a ese color solo le queda el rey.
func rey_solo(color: int) -> bool:
	for casilla: int in 64:
		var p: int = casillas[casilla]
		if p != 0 and (p >> 3) == color and (p & 7) != REY:
			return false
	return true
