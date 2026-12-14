extends RefCounted
## El tablero visible: geometria, que las piezas dibujadas coincidan con la posicion tras cada jugada, y la entrada.


func _tablero(arbol: SceneTree, fen: String) -> Tablero:
	Ajustes.poner("velocidad", 0.0)
	var tablero: Tablero = Tablero.new()
	tablero.posicion = Posicion.desde_fen(fen)
	arbol.root.add_child(tablero)
	return tablero


func _cerrar(tablero: Tablero) -> void:
	tablero.queue_free()
	Ajustes.poner("velocidad", 1.0)


## "" si cada casilla ocupada tiene su nodo con la pieza correcta y no sobra ninguno.
func _coincide(tablero: Tablero) -> String:
	for casilla: int in 64:
		var p: int = tablero.posicion.pieza(casilla)
		var nodo: Node2D = tablero._nodos.get(casilla)
		if p == 0 and nodo != null:
			return "sobra una pieza dibujada en %s" % Posicion.nombre_casilla(casilla)
		if p != 0 and (nodo == null or int(nodo.get_meta("pieza")) != p):
			return "falta o no coincide la pieza de %s" % Posicion.nombre_casilla(casilla)
		if nodo != null and nodo.position.distance_to(tablero._centro(casilla)) > 0.5:
			return "la pieza de %s no esta en su casilla" % Posicion.nombre_casilla(casilla)
	return ""


func test_geometria_ida_y_vuelta(arbol: SceneTree) -> String:
	var tablero: Tablero = _tablero(arbol, Posicion.FEN_INICIAL)
	var motivo: String = ""
	for orientacion: int in 2:
		tablero.orientacion = orientacion
		for casilla: int in 64:
			if tablero._casilla_en(tablero._centro(casilla)) != casilla:
				motivo = "casilla %d mal ubicada con orientacion %d" % [casilla, orientacion]
	if tablero._casilla_en(Vector2(-5, 10)) != -1 or tablero._casilla_en(Vector2(10, tablero.lado + 1)) != -1:
		motivo = "un punto fuera del tablero no es ninguna casilla"
	tablero.orientacion = 0
	if tablero._centro(Posicion.casilla_de("a1")).y < tablero._centro(Posicion.casilla_de("a8")).y:
		motivo = "con blancas abajo, a1 debe quedar abajo"
	_cerrar(tablero)
	return motivo


func test_piezas_siguen_a_la_posicion(arbol: SceneTree) -> String:
	# Captura, al paso, enroque corto y largo, y promocion con captura.
	var casos: Dictionary = {
		"r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3": ["Nxe5", "Nxe5"],
		"rnbqkbnr/ppp1pppp/8/8/3pP3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 2": ["dxe3"],
		"r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R w KQkq - 0 1": ["O-O", "O-O-O"],
		"1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1": ["axb8=N"],
	}
	var motivo: String = ""
	for fen: Variant in casos:
		var tablero: Tablero = _tablero(arbol, str(fen))
		for san: String in casos[fen]:
			var j: int = Notacion.de_san(tablero.posicion, san)
			if j == Posicion.JUGADA_NULA:
				motivo = "jugada de prueba ilegal: %s" % san
				break
			tablero.animar(j)
			var falla: String = _coincide(tablero)
			if not falla.is_empty():
				motivo = "%s tras %s" % [falla, san]
		_cerrar(tablero)
	return motivo


func test_clic_clic_elige_jugada(arbol: SceneTree) -> String:
	var tablero: Tablero = _tablero(arbol, Posicion.FEN_INICIAL)
	var elegidas: Array[int] = []
	tablero.jugada_elegida.connect(func(j: int) -> void: elegidas.append(j))
	var e2: Vector2 = tablero._centro(Posicion.casilla_de("e2"))
	tablero._al_presionar(e2)
	tablero._al_soltar(e2)
	var motivo: String = ""
	if tablero._destinos.size() != 2:
		motivo = "el peon de e2 debe mostrar 2 destinos, muestra %d" % tablero._destinos.size()
	tablero._al_presionar(tablero._centro(Posicion.casilla_de("e4")))
	if elegidas.size() != 1 or Notacion.uci(tablero.posicion, elegidas[0]) != "e2e4":
		motivo = "clic en e2 y luego en e4 debe elegir e2e4"
	# Una pieza del rival no se puede tomar.
	elegidas.clear()
	var e7: Vector2 = tablero._centro(Posicion.casilla_de("e7"))
	tablero._al_presionar(e7)
	tablero._al_soltar(e7)
	if tablero._seleccion != -1:
		motivo = "no se debe poder seleccionar una pieza del que no mueve"
	# Ni mover cuando ese color lo lleva el bot.
	tablero.mueve_humano = [false, true]
	tablero._al_presionar(e2)
	tablero._al_soltar(e2)
	if tablero._seleccion != -1:
		motivo = "no se debe poder mover por el bot"
	_cerrar(tablero)
	return motivo


func test_arrastre_y_promocion(arbol: SceneTree) -> String:
	var tablero: Tablero = _tablero(arbol, "8/P3k3/8/8/8/8/8/4K3 w - - 0 1")
	var elegidas: Array[int] = []
	tablero.jugada_elegida.connect(func(j: int) -> void: elegidas.append(j))
	tablero._al_presionar(tablero._centro(Posicion.casilla_de("a7")))
	tablero._al_soltar(tablero._centro(Posicion.casilla_de("a8")))
	var motivo: String = ""
	if not elegidas.is_empty() or tablero._promocion.is_empty():
		motivo = "al coronar hay que preguntar la pieza antes de jugar"
	else:
		# La tercera opcion (dos casillas hacia el centro) es la tercera promocion ofrecida.
		var esperada: int = int((tablero._promocion["jugadas"] as Array)[2])
		tablero._al_presionar(tablero._centro(Posicion.casilla_de("a6")))
		if elegidas.size() != 1 or elegidas[0] != esperada:
			motivo = "elegir la tercera pieza debe jugar esa promocion"
		elif not tablero._promocion.is_empty():
			motivo = "el selector debe cerrarse al elegir"
	_cerrar(tablero)
	return motivo
