extends RefCounted
## Reglas: jugadas especiales, finales de partida y tablas.


func _jugar(partida: Partida, sans: String) -> String:
	for san: String in sans.split(" ", false):
		if not partida.jugar_san(san):
			return "no se pudo jugar %s en %s" % [san, partida.posicion.fen()]
	return ""


func test_mate_del_loco(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva()
	var error: String = _jugar(partida, "f3 e5 g4 Qh4")
	if not error.is_empty():
		return error
	if partida.fin != Partida.Fin.MATE or partida.resultado != "0-1" or partida.ganador() != Posicion.NEGRO:
		return "deberia ser mate de las negras: fin %d resultado %s" % [partida.fin, partida.resultado]
	if partida.sans[3] != "Qh4#":
		return "el mate deberia escribirse Qh4#, salio %s" % partida.sans[3]
	if partida.jugar_san("a3"):
		return "se pudo jugar despues del mate"
	return ""


func test_ahogado(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")
	if partida.fin != Partida.Fin.AHOGADO or partida.resultado != "1/2-1/2":
		return "deberia ser ahogado: fin %d" % partida.fin
	return ""


func test_al_paso(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva()
	var error: String = _jugar(partida, "e4 a6 e5 d5 exd6")
	if not error.is_empty():
		return error
	var p: Posicion = partida.posicion
	if p.pieza(Posicion.casilla_de("d5")) != 0 or p.pieza(Posicion.casilla_de("d6")) != Posicion.PEON:
		return "la captura al paso no quito el peon o no puso el propio"
	partida.deshacer()
	if p.pieza(Posicion.casilla_de("d5")) != (Posicion.PEON | 8) or p.al_paso != Posicion.casilla_de("d6"):
		return "deshacer no repuso la captura al paso"
	return ""


func test_al_paso_clavado_es_ilegal(_arbol: SceneTree) -> String:
	var p: Posicion = Posicion.desde_fen("8/8/8/K2pP2r/8/8/8/7k w - d6 0 1")
	for j: int in p.legales():
		if Posicion.marca_de(j) == Posicion.AL_PASO:
			return "capturar al paso dejaria al rey en jaque de la torre y aun asi se permite"
	return ""


func test_enroques(_arbol: SceneTree) -> String:
	var p: Posicion = Posicion.desde_fen("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
	var corto: int = Notacion.de_san(p, "O-O")
	var largo: int = Notacion.de_san(p, "0-0-0")
	if corto == Posicion.JUGADA_NULA or largo == Posicion.JUGADA_NULA:
		return "faltan enroques legales"
	if Notacion.uci(p, corto) != "e1g1" or Notacion.uci(p, largo) != "e1c1":
		return "UCI del enroque mal: %s %s" % [Notacion.uci(p, corto), Notacion.uci(p, largo)]
	if Notacion.de_uci(p, "e1g1") != corto or Notacion.de_uci(p, "e1h1") != corto:
		return "no se reconoce el enroque en UCI"
	p.hacer(corto)
	if p.pieza(6) != Posicion.REY or p.pieza(5) != Posicion.TORRE or p.pieza(4) != 0 or p.pieza(7) != 0:
		return "el enroque corto no dejo rey en g1 y torre en f1"
	if p.torres_enroque[0] != -1 or p.torres_enroque[1] != -1 or p.torres_enroque[2] < 0:
		return "los derechos de enroque no se actualizaron bien"
	p.deshacer()
	if p.fen() != "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1":
		return "deshacer el enroque no restauro: %s" % p.fen()
	# Torre capturada: el rival pierde ese enroque.
	p.hacer(Notacion.de_san(p, "Rxa8+"))
	if p.torres_enroque[3] != -1 or p.torres_enroque[1] != -1:
		return "capturar la torre deberia quitar el enroque largo de ambos"
	return ""


func test_no_se_enroca_pasando_por_jaque(_arbol: SceneTree) -> String:
	var p: Posicion = Posicion.desde_fen("5rk1/8/8/8/8/8/8/R3K2R w KQ - 0 1")
	if Notacion.de_san(p, "O-O") != Posicion.JUGADA_NULA:
		return "se permite el enroque corto pasando por f1 atacada"
	if Notacion.de_san(p, "O-O-O") == Posicion.JUGADA_NULA:
		return "el enroque largo deberia ser legal"
	var en_jaque: Posicion = Posicion.desde_fen("4r1k1/8/8/8/8/8/8/R3K2R w KQ - 0 1")
	if Notacion.de_san(en_jaque, "O-O") != Posicion.JUGADA_NULA or Notacion.de_san(en_jaque, "O-O-O") != 0:
		return "se permite enrocar estando en jaque"
	return ""


func test_promocion(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva("8/P6k/8/8/8/8/8/K7 w - - 0 1")
	if Notacion.de_san(partida.posicion, "a8") != Posicion.JUGADA_NULA:
		return "promocion sin pieza no deberia aceptarse"
	if not partida.jugar_san("a8=N"):
		return "no se pudo subpromocionar a caballo"
	if partida.posicion.pieza(56) != Posicion.CABALLO or partida.sans[0] != "a8=N":
		return "subpromocion mal: %s" % partida.sans[0]
	partida.deshacer()
	if partida.posicion.pieza(48) != Posicion.PEON or partida.posicion.pieza(56) != 0:
		return "deshacer la promocion no devolvio el peon"
	if not partida.jugar_san("a8Q"):
		return "no se acepto la forma a8Q"
	return ""


func test_repeticion_triple_y_quintuple(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva()
	var vuelta: String = "Nf3 Nf6 Ng1 Ng8"
	var error: String = _jugar(partida, vuelta)
	if not error.is_empty():
		return error
	if partida.puede_reclamar_tablas():
		return "con dos apariciones no se puede reclamar"
	error = _jugar(partida, vuelta)
	if not error.is_empty():
		return error
	if partida.repeticiones() != 3 or not partida.puede_reclamar_tablas() or partida.terminada():
		return "a la tercera aparicion se debe poder reclamar, sin terminar sola (%d)" % partida.repeticiones()
	error = _jugar(partida, vuelta + " " + vuelta)
	if not error.is_empty():
		return error
	if partida.fin != Partida.Fin.REPETICION_QUINTUPLE:
		return "a la quinta aparicion son tablas automaticas: fin %d" % partida.fin
	partida.deshacer()
	if partida.terminada() or partida.repeticiones() != 4:
		return "deshacer deberia reabrir la partida"
	if not partida.reclamar_tablas() or partida.fin != Partida.Fin.REPETICION_TRIPLE:
		return "no se pudo reclamar la triple repeticion"
	return ""


func test_repeticion_distingue_al_paso_posible(_arbol: SceneTree) -> String:
	# Tras e4 hay casilla al paso, pero ningun peon negro puede capturar: cuenta igual que sin ella.
	var con: Posicion = Posicion.desde_fen("rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1")
	var sin: Posicion = Posicion.desde_fen("rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1")
	if con.clave() != sin.clave():
		return "una casilla al paso que nadie puede usar no deberia cambiar la posicion"
	var real: Posicion = Posicion.desde_fen("rnbqkbnr/ppp1pppp/8/8/3pP3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1")
	var real_sin: Posicion = Posicion.desde_fen("rnbqkbnr/ppp1pppp/8/8/3pP3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1")
	if real.clave() == real_sin.clave():
		return "una captura al paso posible si cambia la posicion"
	return ""


func test_cincuenta_y_setenta_y_cinco(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva("4k3/8/8/8/8/8/8/R3K3 w - - 99 60")
	if partida.puede_reclamar_tablas():
		return "con 99 medias jugadas aun no se puede reclamar"
	partida.jugar_san("Ra2")
	if not partida.puede_reclamar_tablas() or partida.terminada():
		return "con 100 medias jugadas se puede reclamar"
	var larga: Partida = Partida.nueva("4k3/8/8/8/8/8/8/R3K3 w - - 149 90")
	larga.jugar_san("Ra2")
	if larga.fin != Partida.Fin.SETENTA_Y_CINCO:
		return "con 150 medias jugadas son tablas automaticas"
	return ""


func test_material_insuficiente(_arbol: SceneTree) -> String:
	var tablas: Array[String] = ["8/8/8/8/8/2k5/8/K7 w - - 0 1", "8/8/8/8/8/2k5/8/K1B5 w - - 0 1",
		"8/8/8/8/8/2k5/8/K1N5 w - - 0 1", "8/8/8/8/8/2k1b3/8/K1B5 w - - 0 1"]
	for fen: String in tablas:
		if Partida.nueva(fen).fin != Partida.Fin.MATERIAL_INSUFICIENTE:
			return "deberia ser material insuficiente: %s" % fen
	var se_juega: Array[String] = ["8/8/8/8/8/2k5/8/K1N1N3 w - - 0 1", "8/8/8/8/8/2k2b2/8/K1B5 w - - 0 1",
		"8/8/8/8/8/2k5/P7/K7 w - - 0 1", "8/8/8/8/8/2k1n3/8/K1B5 w - - 0 1"]
	for fen: String in se_juega:
		if Partida.nueva(fen).terminada():
			return "no es material insuficiente: %s" % fen
	return ""


func test_fin_por_tiempo_rendicion_y_acuerdo(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva()
	partida.caer_bandera(Posicion.BLANCO)
	if partida.fin != Partida.Fin.TIEMPO or partida.resultado != "0-1":
		return "caer la bandera blanca da la victoria a las negras"
	var rey_solo: Partida = Partida.nueva("8/8/8/8/8/2k5/P7/K7 w - - 0 1")
	rey_solo.caer_bandera(Posicion.BLANCO)
	if rey_solo.fin != Partida.Fin.TIEMPO_SIN_MATERIAL or rey_solo.resultado != "1/2-1/2":
		return "si al rival solo le queda el rey, caer por tiempo son tablas"
	var rendida: Partida = Partida.nueva()
	rendida.rendirse(Posicion.NEGRO)
	if rendida.resultado != "1-0":
		return "rendirse las negras da 1-0"
	var acuerdo: Partida = Partida.nueva()
	acuerdo.acordar_tablas()
	if acuerdo.resultado != "1/2-1/2" or acuerdo.jugar_san("e4"):
		return "tras el acuerdo no se juega mas"
	return ""


func test_fen_ida_y_vuelta_y_errores(_arbol: SceneTree) -> String:
	var fens: Array[String] = [Posicion.FEN_INICIAL,
		"r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
		"rnbqkbnr/ppp1pppp/8/8/3pP3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 2", "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 b - - 12 34"]
	for fen: String in fens:
		var p: Posicion = Posicion.desde_fen(fen)
		if p == null or p.fen() != fen:
			return "FEN no sobrevive ida y vuelta: %s" % fen
	var malos: Array[String] = ["", "8/8/8/8/8/8/8/8 w - - 0 1", "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBN w KQkq - 0 1",
		"rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR x KQkq - 0 1", "k6K/8/8/8/8/8/8/P7 w - - 0 1",
		"4k3/8/8/8/8/8/8/4K2R w KQkq - 0 1", "4k3/8/8/8/8/8/4q3/4K3 b - - 0 1", "kk6/8/8/8/8/8/8/K7 w - - 0 1"]
	for fen: String in malos:
		if Posicion.desde_fen(fen) != null:
			return "se acepto un FEN invalido: '%s'" % fen
	return ""
