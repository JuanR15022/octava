class_name Pgn
extends RefCounted
## Leer y escribir partidas en PGN, el formato estandar que entienden lichess, chess.com y cualquier programa.

const ORDEN_ETIQUETAS: Array[String] = ["Event", "Site", "Date", "Round", "White", "Black", "Result"]


static func exportar(partida: Partida) -> String:
	var etiquetas: Dictionary = partida.etiquetas.duplicate()
	etiquetas["Result"] = partida.resultado
	if partida.fen_inicial != Posicion.FEN_INICIAL:
		etiquetas["SetUp"] = "1"
		etiquetas["FEN"] = partida.fen_inicial
	if partida.posicion.ajedrez960:
		etiquetas["Variant"] = "Chess960"
	var texto: String = ""
	for nombre: String in ORDEN_ETIQUETAS:
		texto += _etiqueta(nombre, str(etiquetas.get(nombre, "?")))
	var otras: Array = etiquetas.keys()
	otras.sort()
	for nombre: Variant in otras:
		if not str(nombre) in ORDEN_ETIQUETAS:
			texto += _etiqueta(str(nombre), str(etiquetas[nombre]))
	texto += "\n"
	var inicio: Posicion = partida.posicion_inicial()
	var numero: int = inicio.numero
	var negras: bool = inicio.turno == Posicion.NEGRO
	var fichas: PackedStringArray = PackedStringArray()
	var tras_comentario: bool = true
	for i: int in partida.sans.size():
		if not negras:
			fichas.append("%d." % numero)
		elif tras_comentario:
			fichas.append("%d..." % numero)
		fichas.append(partida.sans[i])
		tras_comentario = false
		if partida.comentarios.has(i):
			fichas.append("{ %s }" % str(partida.comentarios[i]).replace("}", ")"))
			tras_comentario = true
		if negras:
			numero += 1
		negras = not negras
	fichas.append(partida.resultado)
	var linea: String = ""
	for ficha: String in fichas:
		if not linea.is_empty() and linea.length() + 1 + ficha.length() > 80:
			texto += linea + "\n"
			linea = ""
		linea += ficha if linea.is_empty() else " " + ficha
	return texto + linea + "\n"


static func _etiqueta(nombre: String, valor: String) -> String:
	return "[%s \"%s\"]\n" % [nombre, valor.replace("\\", "\\\\").replace("\"", "\\\"")]


## Lee una o varias partidas. Devuelve {"partidas": Array[Partida], "errores": PackedStringArray}.
## Las variantes entre parentesis se saltan; los comentarios entre llaves se guardan.
static func importar(texto: String) -> Dictionary:
	var partidas: Array[Partida] = []
	var errores: PackedStringArray = PackedStringArray()
	var etiquetas: Dictionary = {}
	var fichas: Array[String] = []
	var hay_jugadas: bool = false
	var i: int = 0
	var largo: int = texto.length()
	while i < largo:
		var letra: String = texto[i]
		if letra == "[" and (fichas.is_empty() or hay_jugadas):
			if hay_jugadas:
				_cerrar_partida(etiquetas, fichas, partidas, errores)
				etiquetas = {}
				fichas = []
				hay_jugadas = false
			var cierre: int = _fin_etiqueta(texto, i)
			_leer_etiqueta(texto.substr(i + 1, cierre - i - 1), etiquetas)
			i = cierre + 1
		elif letra == "{":
			var cierre: int = texto.find("}", i)
			if cierre < 0:
				cierre = largo
			fichas.append("{" + texto.substr(i + 1, cierre - i - 1).strip_edges())
			hay_jugadas = true
			i = cierre + 1
		elif letra == ";" or (letra == "%" and (i == 0 or texto[i - 1] == "\n")):
			var salto: int = texto.find("\n", i)
			i = largo if salto < 0 else salto + 1
		elif letra == "(":
			var nivel: int = 1
			i += 1
			while i < largo and nivel > 0:
				if texto[i] == "(":
					nivel += 1
				elif texto[i] == ")":
					nivel -= 1
				elif texto[i] == "{":
					var cierre: int = texto.find("}", i)
					i = largo if cierre < 0 else cierre
				i += 1
		elif letra == " " or letra == "\n" or letra == "\r" or letra == "\t":
			i += 1
		else:
			var fin: int = i
			while fin < largo and not texto[fin] in " \n\r\t{}();":
				fin += 1
			var ficha: String = texto.substr(i, fin - i)
			i = maxi(fin, i + 1)
			fichas.append(ficha)
			hay_jugadas = true
			if ficha in ["1-0", "0-1", "1/2-1/2", "*"]:
				_cerrar_partida(etiquetas, fichas, partidas, errores)
				etiquetas = {}
				fichas = []
				hay_jugadas = false
	if hay_jugadas or not etiquetas.is_empty():
		_cerrar_partida(etiquetas, fichas, partidas, errores)
	return {"partidas": partidas, "errores": errores}


static func _fin_etiqueta(texto: String, inicio: int) -> int:
	var en_comillas: bool = false
	var i: int = inicio + 1
	while i < texto.length():
		var letra: String = texto[i]
		if letra == "\\" and en_comillas:
			i += 2
			continue
		if letra == "\"":
			en_comillas = not en_comillas
		elif (letra == "]" and not en_comillas) or letra == "\n":
			return i
		i += 1
	return texto.length()


static func _leer_etiqueta(contenido: String, etiquetas: Dictionary) -> void:
	var comilla: int = contenido.find("\"")
	var ultima: int = contenido.rfind("\"")
	if comilla < 1 or ultima <= comilla:
		return
	var nombre: String = contenido.substr(0, comilla).strip_edges()
	var valor: String = contenido.substr(comilla + 1, ultima - comilla - 1)
	etiquetas[nombre] = valor.replace("\\\"", "\"").replace("\\\\", "\\")


static func _cerrar_partida(etiquetas: Dictionary, fichas: Array[String], partidas: Array[Partida],
		errores: PackedStringArray) -> void:
	var numero_partida: int = partidas.size() + errores.size() + 1
	var fen: String = str(etiquetas.get("FEN", Posicion.FEN_INICIAL))
	var es_960: bool = str(etiquetas.get("Variant", "")).to_lower() in ["chess960", "fischerandom", "chess 960"]
	var partida: Partida = Partida.nueva(fen, es_960)
	if partida == null:
		errores.append("Partida %d: la posicion inicial (FEN) no es valida" % numero_partida)
		return
	var declarado: String = str(etiquetas.get("Result", "*"))
	for ficha: String in fichas:
		if ficha.begins_with("{"):
			if partida.medias_jugadas() > 0:
				partida.comentarios[partida.medias_jugadas() - 1] = ficha.substr(1)
			continue
		if ficha in ["1-0", "0-1", "1/2-1/2", "*"]:
			declarado = ficha
			continue
		if ficha.begins_with("$"):
			continue
		var san: String = ficha
		# "12.", "12...", y tambien "12.e4" pegado.
		var punto: int = san.rfind(".")
		if punto >= 0 and san.substr(0, punto).replace(".", "").is_valid_int():
			san = san.substr(punto + 1)
		if san.is_empty():
			continue
		# En el PGN quedan los comentarios, pero no cambian por jugar: se guardan y se reponen.
		if not partida.jugar_san(san):
			errores.append("Partida %d: no entiendo la jugada %d (%s)" % [numero_partida,
				partida.medias_jugadas() + 1, ficha])
			return
	partida.etiquetas = etiquetas.duplicate()
	partida.etiquetas.erase("Result")
	partida.etiquetas.erase("FEN")
	partida.etiquetas.erase("SetUp")
	# Armagedon: las tablas valen como victoria de las negras. Las jugadas dicen "tablas", pero el marcador es 0-1.
	if partida.fin != Partida.Fin.EN_JUEGO and partida.ganador() < 0 and declarado == "0-1" \
			and "armageddon" in str(etiquetas.get("Event", "")).to_lower():
		partida.resultado = "0-1"
	if partida.fin == Partida.Fin.EN_JUEGO and declarado != "*":
		# El PGN no dice por que termino (rendicion, tiempo o acuerdo): se respeta el marcador.
		partida.resultado = declarado
		partida.fin = Partida.Fin.ACUERDO if declarado == "1/2-1/2" else Partida.Fin.RENDICION
	partidas.append(partida)
