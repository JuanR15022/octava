extends RefCounted
## "Rejugar desde aqui": desde la revision se abre una partida contra el bot en la posicion que se esta mirando.


func test_rejugar_desde_la_revision(arbol: SceneTree) -> String:
	Ajustes.poner("velocidad", 0.0)
	var jugada: Partida = Partida.nueva()
	for san: String in "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#".split(" "):
		jugada.jugar_san(san)
	var revision: PantallaRevision = PantallaRevision.new()
	revision.partida = jugada
	arbol.root.add_child(revision)
	var pedidas: Array[Dictionary] = []
	revision.rejugar.connect(func(config: Dictionary) -> void: pedidas.append(config))
	var motivo: String = ""
	# Tras 3...Cf6 les toca a las blancas: se rejuega con blancas desde ahi.
	revision._mostrar(5)
	var esperado: Posicion = Posicion.inicial()
	for n: int in 6:
		esperado.hacer(jugada.jugadas[n])
	if revision._boton_rejugar.disabled:
		motivo = "a media partida se puede rejugar"
	revision._boton_rejugar.pressed.emit()
	if motivo.is_empty() and (pedidas.size() != 1 or str(pedidas[0].get("fen", "")) != esperado.fen() or int(pedidas[0].get("color", -1)) != 0):
		motivo = "rejugar pide una partida desde esa posicion y con el bando que mueve"
	# En la posicion de mate no hay nada que rejugar.
	revision._mostrar(6)
	if motivo.is_empty() and (not revision._boton_rejugar.disabled or not revision.config_para_rejugar().is_empty()):
		motivo = "tras el mate no se ofrece rejugar"
	revision.queue_free()
	if motivo.is_empty():
		var pantalla: PantallaPartida = PantallaPartida.new()
		pantalla.config = pedidas[0]
		arbol.root.add_child(pantalla)
		if pantalla.partida.posicion.fen() != esperado.fen() or not pantalla.tablero.mueve_humano[0] or pantalla.tablero.mueve_humano[1]:
			motivo = "la partida nueva empieza en esa posicion y mueve la persona"
		elif not pantalla.partida.jugar_san("Qxf7#"):
			motivo = "desde ahi se puede jugar con normalidad"
		pantalla.queue_free()
		Guardado.borrar(Guardado.EN_CURSO)
	Ajustes.poner("velocidad", 1.0)
	return motivo
