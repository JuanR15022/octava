extends RefCounted
## Los modos de "Partida nueva": Chess960, ventajas, Armagedon, Bronstein y retraso, y mano y cerebro.


func _cuadros(arbol: SceneTree, cuantos: int = 3) -> void:
	for _i: int in cuantos:
		await arbol.process_frame


func _partida(arbol: SceneTree, config: Dictionary) -> PantallaPartida:
	Ajustes.poner("velocidad", 0.0)
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = config
	arbol.root.add_child(pantalla)
	return pantalla


func _cerrar(pantalla: Node) -> void:
	pantalla.queue_free()
	Guardado.borrar(Guardado.EN_CURSO)
	Ajustes.poner("velocidad", 1.0)


func test_ventajas_quitan_la_pieza_al_bot(_arbol: SceneTree) -> String:
	var esperado: Dictionary = {"peon": [Posicion.PEON, 15], "caballo": [Posicion.CABALLO, 15], "torre": [Posicion.TORRE, 15],
		"dama": [Posicion.DAMA, 15]}
	for que: String in esperado:
		for color_humano: int in 2:
			var p: Posicion = Posicion.desde_fen(Modos.fen_con_ventaja(que, color_humano))
			if p == null:
				return "posicion mal escrita: %s" % que
			var del_bot: int = 0
			var del_tipo: int = 0
			var del_humano: int = 0
			for casilla: int in 64:
				var pieza: int = p.pieza(casilla)
				if pieza == 0:
					continue
				if Posicion.color_de(pieza) == color_humano:
					del_humano += 1
				else:
					del_bot += 1
					if Posicion.tipo_de(pieza) == int(esperado[que][0]):
						del_tipo += 1
			var de_fabrica: int = 8 if que == "peon" else (1 if que == "dama" else 2)
			if del_humano != 16 or del_bot != 15 or del_tipo != de_fabrica - 1:
				return "%s (humano %d): quedan %d del bot y %d de ese tipo" % [que, color_humano, del_bot, del_tipo]
			if p.turno != Posicion.BLANCO or p.legales().size() < 18:
				return "%s: la partida tiene que poder empezar" % que
	if Modos.fen_con_ventaja("", 0) != Posicion.FEN_INICIAL or Modos.fen_con_ventaja("tiempo", 0) != Posicion.FEN_INICIAL:
		return "sin ventaja de pieza la posicion es la clasica"
	# La ventaja es contra el bot y no se mezcla con Chess960.
	if not Modos.ventaja({"modo": "amigo", "ventaja": "dama"}).is_empty() or not Modos.ventaja({"modo": "bot", "ventaja": "dama",
			"variante": "960"}).is_empty():
		return "la ventaja solo vale contra el bot en la posicion clasica"
	return ""


func test_relojes_de_los_modos(_arbol: SceneTree) -> String:
	var armagedon: Reloj = Modos.reloj({"modo": "amigo", "variante": "armagedon", "ritmo": "10+5", "color": 0})
	if armagedon.restante_ms[0] != 300000 or armagedon.restante_ms[1] != 240000 or armagedon.incremento_ms[0] != 0:
		return "Armagedon: 5 minutos contra 4 y sin incremento"
	var bronstein: Reloj = Modos.reloj({"modo": "bot", "ritmo": "5+3", "reloj_modo": "bronstein", "color": 0})
	if bronstein.modo != Reloj.Modo.BRONSTEIN or bronstein.incremento_ms[0] != 3000:
		return "Bronstein con sus segundos"
	bronstein.iniciar(0)
	bronstein.avanzar(1000)
	bronstein.pulsar()
	if bronstein.restante_ms[0] != 300000:
		return "Bronstein devuelve lo gastado, sin regalar tiempo (quedan %d)" % bronstein.restante_ms[0]
	var retraso: Reloj = Modos.reloj({"modo": "bot", "ritmo": "5+3", "reloj_modo": "retraso", "color": 0})
	retraso.iniciar(0)
	retraso.avanzar(2000)
	if retraso.modo != Reloj.Modo.RETRASO or retraso.restante_ms[0] != 300000:
		return "con retraso el reloj espera antes de correr"
	retraso.avanzar(2000)
	if retraso.restante_ms[0] != 299000:
		return "pasado el retraso el reloj corre"
	var mitad: Reloj = Modos.reloj({"modo": "bot", "ritmo": "10+0", "ventaja": "tiempo", "color": 1})
	if mitad.restante_ms[0] != 300000 or mitad.restante_ms[1] != 600000:
		return "ventaja de tiempo: el bot (blancas) con la mitad"
	if Modos.reloj({"modo": "bot", "ritmo": "sin", "color": 0}).modo != Reloj.Modo.SIN_RELOJ:
		return "sin reloj sigue sin reloj"
	return ""


func test_el_menu_arma_cada_modo(arbol: SceneTree) -> String:
	var menu: PantallaMenu = PantallaMenu.new()
	arbol.root.add_child(menu)
	await _cuadros(arbol)
	menu._mostrar_nueva()
	var motivo: String = ""
	menu._modo = "bot"
	menu._ritmo = "5+3"
	menu._variante = "960"
	menu._ventaja = "dama"
	menu._reloj_modo = "bronstein"
	menu._refrescar()
	var config: Dictionary = menu.configuracion("bot", 0)
	if str(config.get("variante", "")) != "960" or not config.has("numero960") or config.has("ventaja") \
			or str(config.get("reloj_modo", "")) != "bronstein":
		motivo = "Chess960 con Bronstein y sin ventaja: %s" % str(config)
	if motivo.is_empty():
		menu._variante = ""
		menu._ritmo = "5+0"
		menu._refrescar()
		config = menu.configuracion("bot", 0)
		if str(config.get("ventaja", "")) != "dama" or config.has("reloj_modo") or config.has("variante"):
			motivo = "clasica con ventaja; sin segundos por jugada no hay Bronstein: %s" % str(config)
	if motivo.is_empty():
		menu._variante = "armagedon"
		menu._refrescar()
		if menu._fila_ritmo.visible or menu._fila_ventaja.visible or menu._nota_modo.text.is_empty():
			motivo = "en Armagedon no se elige ritmo ni ventaja y se explica la regla"
	if motivo.is_empty():
		menu._variante = "cerebro"
		menu._modo = "amigo"
		menu._refrescar()
		if menu._fila_ventaja.visible or menu._nota_modo.text != menu.tr("MODO_NOTA_CEREBRO_AMIGO"):
			motivo = "mano y cerebro entre dos personas se explica y no lleva ventaja"
	# Todo texto de los modos existe en los dos idiomas.
	if motivo.is_empty():
		for clave: String in ["MODO_960", "MODO_CEREBRO", "MODO_ARMAGEDON", "VENTAJA_PEON", "VENTAJA_TIEMPO", "RELOJ_BRONSTEIN",
				"RELOJ_NOTA_RETRASO", "FIN_ARMAGEDON", "CEREBRO_DICE", "PIEZA_2", "ROTULO_960"]:
			for idioma: String in ["es", "en"]:
				if TranslationServer.get_translation_object(idioma).get_message(clave).is_empty():
					motivo = "falta %s en %s" % [clave, idioma]
	menu.queue_free()
	return motivo


func test_chess960_y_ventaja_en_la_partida(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "sin", "variante": "960",
		"numero960": 0})
	await _cuadros(arbol)
	var motivo: String = ""
	if not pantalla.partida.posicion.ajedrez960 or pantalla.partida.fen_inicial != Ajedrez960.fen(0) \
			or not pantalla._rotulo_modo.visible or not pantalla._rotulo_modo.text.contains("960"):
		motivo = "la partida de Chess960 sale de su posicion y lo dice"
	_cerrar(pantalla)
	if motivo.is_empty():
		var con_ventaja: PantallaPartida = _partida(arbol, {"modo": "bot", "nivel": 3, "color": 0, "ritmo": "sin", "ventaja": "dama"})
		await _cuadros(arbol)
		if con_ventaja.partida.posicion.pieza(59) != 0 or not con_ventaja._rotulo_modo.text.contains(con_ventaja.tr("VENTAJA_DAMA")):
			motivo = "con ventaja de dama el bot (negras) sale sin ella y se dice"
		_cerrar(con_ventaja)
	return motivo


func test_armagedon_las_tablas_son_de_las_negras(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "5+0", "variante": "armagedon"})
	await _cuadros(arbol)
	var motivo: String = ""
	if pantalla.reloj.restante_ms[0] != 300000 or pantalla.reloj.restante_ms[1] != 240000:
		motivo = "Armagedon: 5 contra 4"
	if motivo.is_empty():
		pantalla.partida.acordar_tablas()
		await pantalla._terminar()
		if pantalla.partida.resultado != "0-1" or pantalla._texto_final.text != pantalla.tr("GANAN_NEGRAS") \
				or not pantalla._detalle_final.text.contains(pantalla.tr("FIN_ARMAGEDON")):
			motivo = "las tablas valen para las negras y se explica (%s, %s)" % [pantalla.partida.resultado, pantalla._texto_final.text]
	_cerrar(pantalla)
	return motivo


func test_mano_y_cerebro_entre_dos(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "sin", "variante": "cerebro"})
	await _cuadros(arbol)
	var motivo: String = ""
	var tablero: Tablero = pantalla.tablero
	if not pantalla._caja_cerebro.visible or tablero.solo_tipo != -1:
		motivo = "antes de que el cerebro hable no se mueve nada"
	# En la salida solo pueden mover peones y caballos.
	if motivo.is_empty():
		var libres: Array[int] = []
		for tipo: int in range(1, 7):
			if not pantalla._botones_cerebro[tipo - 1].disabled:
				libres.append(tipo)
		if libres != [Posicion.PEON, Posicion.CABALLO]:
			motivo = "el cerebro solo puede decir piezas que tengan jugada: %s" % str(libres)
	if motivo.is_empty():
		# Sin que el cerebro hable, tocar una pieza no la elige.
		tablero._al_presionar(tablero._centro(12))
		tablero._soltar_arrastre(true)
		if tablero._seleccion >= 0:
			motivo = "sin pieza dicha no se puede elegir ninguna"
	if motivo.is_empty():
		pantalla._botones_cerebro[Posicion.CABALLO - 1].pressed.emit()
		if tablero.solo_tipo != Posicion.CABALLO or not pantalla._texto_cerebro.text.contains(pantalla.tr("PIEZA_2")):
			motivo = "el cerebro dice caballo"
	if motivo.is_empty():
		tablero._al_presionar(tablero._centro(12))
		tablero._soltar_arrastre(true)
		if tablero._seleccion >= 0:
			motivo = "si el cerebro dijo caballo, un peon no se puede tocar"
	if motivo.is_empty():
		# Escrita tampoco vale otra pieza.
		pantalla._al_escribir("e4")
		if pantalla.partida.medias_jugadas() != 0:
			motivo = "escrita tampoco vale una jugada de otra pieza"
	if motivo.is_empty():
		pantalla._al_escribir("Nf3")
		await _cuadros(arbol, 6)
		if pantalla.partida.medias_jugadas() != 1:
			motivo = "la jugada de caballo si vale"
		elif tablero.solo_tipo != -1 or not pantalla._texto_cerebro.text.contains(pantalla.tr("CEREBRO_ELIGE_NEGRAS")):
			motivo = "tras mover le toca hablar al cerebro de las negras"
	_cerrar(pantalla)
	return motivo


func test_el_motor_como_cerebro(arbol: SceneTree) -> String:
	if not FileAccess.file_exists(Motores.stockfish()):
		return ""
	var motor: MotorUci = MotorUci.new()
	motor.iniciar(Motores.stockfish())
	Ajustes.poner("velocidad", 0.0)
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = {"modo": "bot", "nivel": 3, "color": 0, "ritmo": "sin", "variante": "cerebro"}
	pantalla.motor = motor
	arbol.root.add_child(pantalla)
	var motivo: String = ""
	var espera: int = 0
	while pantalla.tablero.solo_tipo <= 0 and espera < 600:
		await arbol.process_frame
		espera += 1
	var tipo: int = pantalla.tablero.solo_tipo
	if not [Posicion.PEON, Posicion.CABALLO].has(tipo):
		motivo = "el motor, de cerebro, dice una pieza que puede mover (dijo %d)" % tipo
	elif not pantalla._texto_cerebro.text.contains(pantalla.tr("PIEZA_%d" % tipo)):
		motivo = "se muestra la pieza que dijo el cerebro"
	else:
		# De la jugada del motor solo se sabe la pieza: ninguna casilla ni jugada aparece en pantalla.
		for casilla: String in ["e4", "d4", "f3", "c3", "e2", "g1"]:
			if pantalla._texto_cerebro.text.contains(casilla):
				motivo = "el cerebro solo dice la pieza, no la jugada"
	pantalla.queue_free()
	await arbol.process_frame
	motor.cerrar()
	Guardado.borrar(Guardado.EN_CURSO)
	Ajustes.poner("velocidad", 1.0)
	return motivo
