extends RefCounted
## La entrada (el peon que sube hasta la octava) y la partida de exhibicion del menu.


func _cuadros(arbol: SceneTree, cuantos: int = 3) -> void:
	if arbol.root.size != Vector2i(1600, 900):
		arbol.root.size = Vector2i(1600, 900)
	for _i: int in cuantos:
		await arbol.process_frame


func test_partidas_de_exhibicion_completas(_arbol: SceneTree) -> String:
	if Exhibicion.cuantas() < 4:
		return "debe haber varias partidas para no repetir siempre la misma"
	for i: int in Exhibicion.cuantas():
		var sans: PackedStringArray = str(Exhibicion.PARTIDAS[i]["san"]).split(" ", false)
		var escritas: int = sans.size()
		var jugadas: PackedInt32Array = Exhibicion.jugadas(i)
		if jugadas.size() != escritas:
			return "%s: la jugada %d no es legal" % [Exhibicion.clave(i), jugadas.size() + 1]
		var p: Posicion = Posicion.inicial()
		for n: int in jugadas.size():
			if Notacion.de_san(p, sans[n]) != jugadas[n]:
				return "%s: la jugada %d no coincide con su SAN" % [Exhibicion.clave(i), n + 1]
			p.hacer(jugadas[n])
		if not p.en_jaque(p.turno) or not p.legales().is_empty():
			return "%s debe acabar en mate" % Exhibicion.clave(i)
		for idioma: String in ["es", "en"]:
			var rotulo: String = TranslationServer.get_translation_object(idioma).get_message("EXH_" + Exhibicion.clave(i).to_upper())
			if rotulo.is_empty():
				return "falta el rotulo de %s en %s" % [Exhibicion.clave(i), idioma]
	return ""


func test_la_entrada_avanza_y_se_salta_con_el_mando(arbol: SceneTree) -> String:
	Ajustes.poner("velocidad", 1.0)
	Ajustes.poner("sobrio", false)
	var inicio: PantallaInicio = PantallaInicio.new()
	arbol.root.add_child(inicio)
	var avisos: Array[int] = []
	inicio.terminado.connect(func() -> void: avisos.append(1))
	await _cuadros(arbol)
	var motivo: String = ""
	# A medio camino el peon es chico y va por la columna; al final es el logo con corona y se lee el nombre.
	inicio._reloj = 1.0
	inicio._componer()
	var chico: float = inicio.marca.size.x
	var arriba: float = inicio.marca.position.y
	inicio._reloj = 1.6
	inicio._componer()
	if inicio.marca.position.y >= arriba:
		motivo = "el peon debe subir por la columna"
	inicio._reloj = 4.6
	inicio._componer()
	if motivo.is_empty() and (inicio.marca.size.x < chico * 2.0 or inicio.marca.corona < 0.99 or inicio._titulo.modulate.a < 0.99 \
			or inicio._lema.modulate.a < 0.99):
		motivo = "al final se ve el logo grande con corona, el nombre y el lema"
	if motivo.is_empty() and not avisos.is_empty():
		motivo = "la entrada no termina antes de tiempo"
	if motivo.is_empty():
		var boton: InputEventJoypadButton = InputEventJoypadButton.new()
		boton.button_index = JOY_BUTTON_A
		boton.pressed = true
		arbol.root.push_input(boton, true)
		arbol.root.push_input(boton, true)
		if avisos.size() != 1:
			motivo = "un boton del mando salta la entrada, una sola vez (avisos: %d)" % avisos.size()
	inicio.queue_free()
	# En modo sobrio: quieta y corta.
	if motivo.is_empty():
		Ajustes.poner("sobrio", true)
		var quieta: PantallaInicio = PantallaInicio.new()
		arbol.root.add_child(quieta)
		await _cuadros(arbol)
		if quieta.marca.corona < 0.99 or quieta._titulo.modulate.a < 0.99 or quieta._reloj < PantallaInicio.DURACION - 1.0:
			motivo = "en modo sobrio la entrada se muestra ya terminada"
		quieta.queue_free()
		Ajustes.poner("sobrio", false)
	return motivo


func test_exhibicion_del_menu(arbol: SceneTree) -> String:
	Ajustes.poner("velocidad", 0.0)
	var menu: PantallaMenu = PantallaMenu.new()
	arbol.root.add_child(menu)
	await _cuadros(arbol)
	var motivo: String = ""
	if menu.exhibiendo():
		motivo = "recien abierto el menu el tablero espera quieto"
	# Pasan los segundos sin que nadie toque nada.
	menu._quieto = PantallaMenu.ESPERA_QUIETO
	await _cuadros(arbol)
	if motivo.is_empty() and (not menu.exhibiendo() or menu._rotulo.text.is_empty() or menu._rotulo.text.begins_with("EXH_")):
		motivo = "tras unos segundos quietos empieza la exhibicion con su rotulo"
	var primera: int = menu._partida_demo
	if motivo.is_empty():
		for _i: int in 6:
			await menu._avanzar_demo()
		if menu.tablero.posicion.fen() == Posicion.inicial().fen() or menu._paso_demo != 6:
			motivo = "la exhibicion avanza jugada a jugada"
		elif menu._espera < PantallaMenu.RITMO:
			motivo = "entre jugada y jugada pasan por lo menos %.1f s (van %.1f)" % [PantallaMenu.RITMO, menu._espera]
	# Mover el raton la detiene sin tocar el tablero.
	if motivo.is_empty():
		var fen: String = menu.tablero.posicion.fen()
		var gesto: InputEventMouseMotion = InputEventMouseMotion.new()
		gesto.position = Vector2(300, 300)
		gesto.relative = Vector2(12, 5)
		arbol.root.push_input(gesto, true)
		await _cuadros(arbol)
		if menu.exhibiendo() or menu.tablero.posicion.fen() != fen:
			motivo = "al mover el raton la exhibicion se detiene donde iba"
	# Y al volver la quietud empieza otra partida, desde el principio.
	if motivo.is_empty():
		menu._quieto = PantallaMenu.ESPERA_QUIETO
		await _cuadros(arbol)
		if not menu.exhibiendo() or menu._partida_demo == primera or menu.tablero.posicion.fen() != Posicion.inicial().fen():
			motivo = "la siguiente exhibicion es otra partida y empieza de cero"
	# Un boton del mando tambien la detiene.
	if motivo.is_empty():
		var boton: InputEventJoypadButton = InputEventJoypadButton.new()
		boton.button_index = JOY_BUTTON_DPAD_DOWN
		boton.pressed = true
		arbol.root.push_input(boton, true)
		if menu.exhibiendo():
			motivo = "tocar el mando detiene la exhibicion"
	menu.queue_free()
	Ajustes.poner("velocidad", 1.0)
	return motivo
