extends RefCounted
## El narrador por texto: habla poco, solo de lo que se ve en el tablero, y nunca nombra otra jugada que la hecha.


func _jugar(narrador: Narrador, sans: String, apertura_en: Dictionary = {}) -> Array[String]:
	var dichos: Array[String] = []
	var p: Posicion = Posicion.inicial()
	var n: int = 0
	for san: String in sans.split(" "):
		var j: int = Notacion.de_san(p, san)
		n += 1
		dichos.append(narrador.comentar(p, j, n, str(apertura_en.get(n, "")), Notacion.LETRAS_PGN))
		p.hacer(j)
	return dichos


func test_habla_poco_y_de_lo_que_se_ve(_arbol: SceneTree) -> String:
	var narrador: Narrador = Narrador.new()
	var dichos: Array[String] = _jugar(narrador, "e4 e5 Nf3 Nc6 Bc4 Bc5 O-O Nf6 d3 O-O", {4: "Apertura Italiana"})
	# El enroque blanco (media jugada 7) cae dentro de la pausa tras nombrar la apertura (4): se calla.
	for i: int in [0, 1, 2, 4, 5, 6, 7, 8]:
		if not dichos[i].is_empty():
			return "una jugada tranquila no se comenta: %s" % dichos[i]
	if not "Apertura Italiana" in dichos[3]:
		return "al reconocer la apertura se dice su nombre: %s" % dichos[3]
	if dichos[9].is_empty() or not "O-O" in dichos[9]:
		return "el enroque se comenta pasada la pausa: %s" % dichos[9]
	narrador.reiniciar()
	# Dos jaques seguidos: el segundo cae dentro de la pausa y se calla.
	dichos = _jugar(narrador, "e4 e5 Qh5 Nc6 Qxf7+ Kxf7")
	if dichos[4].is_empty() or not "Qxf7+" in dichos[4]:
		return "el jaque se comenta con su jugada: %s" % dichos[4]
	if not dichos[5].is_empty():
		return "no se habla dos jugadas seguidas"
	return ""


func test_el_mate_siempre_se_comenta(_arbol: SceneTree) -> String:
	var narrador: Narrador = Narrador.new()
	var dichos: Array[String] = _jugar(narrador, "f3 e5 g4 Qh4#")
	if dichos[3].is_empty() or not "Qh4#" in dichos[3]:
		return "el mate se comenta aunque la partida sea corta: %s" % dichos[3]
	# Coronar tambien, aunque se acabe de hablar.
	var p: Posicion = Posicion.desde_fen("8/4P1k1/8/8/8/8/6K1/8 w - - 0 1")
	var frase: String = narrador.comentar(p, Notacion.de_san(p, "e8=Q"), 5, "", Notacion.LETRAS_PGN)
	if frase.is_empty() or not "e8=Q" in frase:
		return "la coronacion se comenta siempre: %s" % frase
	return ""


func test_ninguna_frase_nombra_otra_jugada(_arbol: SceneTree) -> String:
	var patron: RegEx = RegEx.create_from_string("[a-h][1-8]|O-O|0-0|[KQRBNCATDR]x")
	for idioma: String in ["es", "en"]:
		TranslationServer.set_locale(idioma)
		var claves: Array[String] = ["NAR_CRO_APERTURA", "NAR_CRO_PAREJA", "NAR_CRO_VUELCO"]
		for tipo: String in Narrador.VARIANTES:
			for n: int in int(Narrador.VARIANTES[tipo]):
				claves.append("NAR_%s_%d" % [tipo, n])
		for tipo: String in Narrador.VARIANTES_REVISION:
			for n: int in int(Narrador.VARIANTES_REVISION[tipo]):
				claves.append("NAR_REV_%s_%d" % [tipo, n])
		for clave: String in claves:
			var plantilla: String = TranslationServer.translate(clave)
			TranslationServer.set_locale("es")
			if plantilla == clave:
				return "falta el texto %s en %s" % [clave, idioma]
			if not clave.begins_with("NAR_CRO") and plantilla.count("%s") != 1:
				return "%s debe tener un solo hueco: el de la jugada hecha" % clave
			if patron.search(plantilla) != null:
				return "%s nombra una jugada o casilla por su cuenta: %s" % [clave, plantilla]
			TranslationServer.set_locale(idioma)
	TranslationServer.set_locale("es")
	# Y con una jugada de verdad, la frase pasa el mismo validador que el "por que".
	var narrador: Narrador = Narrador.new()
	var p: Posicion = Posicion.desde_fen("rnb1kbnr/pppp1ppp/8/4p1q1/4P3/3P4/PPP2PPP/RNBQKBNR w KQkq - 1 3")
	var j: int = Notacion.de_san(p, "Bxg5")
	var frase: String = narrador.comentar(p, j, 5, "", Notacion.LETRAS_ES)
	if frase.is_empty() or not PorQue.validar(frase, PorQue.hechos(p, j, PackedStringArray(), {}, Notacion.LETRAS_ES)):
		return "la frase de capturar la dama debe pasar el validador: %s" % frase
	return ""


func test_comentarios_de_la_revision_y_cronica(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva()
	for san: String in "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#".split(" "):
		partida.jugar_san(san)
	var jugadas: Array = []
	for i: int in 7:
		jugadas.append({"san": partida.sans[i], "color": i % 2, "clase": Medida.Clase.MEJOR, "ganar_antes": 50.0,
			"ganar_despues": 50.0, "evaluacion": {"cp": 0}})
	(jugadas[5] as Dictionary).merge({"clase": Medida.Clase.ERROR_GRAVE, "ganar_antes": 45.0, "ganar_despues": 0.0}, true)
	(jugadas[6] as Dictionary).merge({"evaluacion": {"mate": 0}}, true)
	var informe: Dictionary = {"jugadas": jugadas}
	if not Narrador.de_jugada(jugadas[0], 0, "e4").is_empty():
		return "una jugada normal no lleva comentario en la revision"
	if not "Nf6" in Narrador.de_jugada(jugadas[5], 5, "Nf6") or not "Qxf7#" in Narrador.de_jugada(jugadas[6], 6, "Qxf7#"):
		return "el error grave y el mate si se comentan, con su jugada"
	var momentos: PackedInt32Array = Momentos.de_informe(informe)
	if Narrador.vuelco(informe, momentos) != 5:
		return "el vuelco es la jugada de mayor cambio"
	var cronica: String = Narrador.cronica(partida, informe, momentos, "Ataque Parham", partida.sans)
	# Las negras bajaron de 45 a 0: visto desde las blancas, de 55 a 100.
	for trozo: String in ["Ataque Parham", "3... Nf6", "55 %", "100 %", "Ganan las blancas", "jaque mate"]:
		if not trozo in cronica:
			return "a la cronica le falta «%s»: %s" % [trozo, cronica]
	if Narrador.numero_de(partida, 0) != "1." or Narrador.numero_de(partida, 6) != "4.":
		return "numeros de jugada"
	var tranquila: String = Narrador.cronica(Partida.nueva(), {"jugadas": []}, PackedInt32Array(), "", PackedStringArray())
	if tranquila.is_empty() or "%" in tranquila:
		return "sin momentos clave la cronica lo dice sin cifras: %s" % tranquila
	return ""
