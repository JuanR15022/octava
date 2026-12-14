extends RefCounted
## Traer de lichess: se entiende lo que escribe la persona y lo que llega entra en "Mis partidas". Sin red.


func test_se_entiende_lo_escrito(_arbol: SceneTree) -> String:
	var casos: Dictionary = {
		"https://lichess.org/study/AbCd1234": ["estudio", "/api/study/AbCd1234.pgn"],
		"lichess.org/study/AbCd1234/XyZw9876#12": ["capitulo", "/api/study/AbCd1234/XyZw9876.pgn"],
		"https://lichess.org/q7ZvsdUF": ["partida", "/game/export/q7ZvsdUF?"],
		"https://lichess.org/q7ZvsdUF/black#34": ["partida", "/game/export/q7ZvsdUF?"],
		"https://lichess.org/q7ZvsdUFabcd": ["partida", "/game/export/q7ZvsdUF?"],
		"https://lichess.org/@/Un_Usuario-1": ["usuario", "/api/games/user/Un_Usuario-1?max=50"],
		"  Un_Usuario-1 ": ["usuario", "/api/games/user/Un_Usuario-1?max=50"],
	}
	for escrito: String in casos:
		var pedido: Dictionary = Lichess.pedido(escrito)
		if str(pedido.get("tipo", "")) != str(casos[escrito][0]) or not str(pedido.get("url", "")).contains(str(casos[escrito][1])):
			return "%s -> %s" % [escrito, str(pedido)]
		if not str(pedido["url"]).begins_with("https://lichess.org/"):
			return "solo se le pide a lichess: " + str(pedido["url"])
	for malo: String in ["", "hola que tal", "https://otrositio.org/study/AbCd1234", "https://lichess.org/study/corto",
			"a", "usuario con espacios", "https://lichess.org/"]:
		if not Lichess.pedido(malo).is_empty():
			return "no deberia entenderse: " + malo
	for cabecera: String in Lichess.CABECERAS:
		if "@" in cabecera or "juan" in cabecera.to_lower():
			return "las cabeceras no llevan datos de la persona"
	return ""


func test_un_estudio_que_llega_entra_en_mis_partidas(arbol: SceneTree) -> String:
	var carpeta: String = PantallaPartidas.CARPETA
	var antes: PackedStringArray = DirAccess.get_files_at(carpeta)
	var pantalla: PantallaPartidas = PantallaPartidas.new()
	arbol.root.add_child(pantalla)
	await arbol.process_frame
	var habia: int = pantalla.partidas.size()
	var motivo: String = ""
	pantalla._campo_lichess.text = "esto no es nada valido"
	if pantalla.traer_de_lichess():
		motivo = "un texto cualquiera no se pide a nadie"
	# Llega un estudio de dos capitulos: uno desde una posicion, con variante y comentario; otro sin jugadas.
	var estudio: String = "[Event \"Finales de prueba: Capitulo uno\"]\n[Site \"https://lichess.org/study/AbCd1234/XyZw9876\"]\n" \
		+ "[Result \"*\"]\n[FEN \"8/8/8/4k3/8/8/4P3/4K3 w - - 0 1\"]\n[SetUp \"1\"]\n\n" \
		+ "1. Kd2 { la idea } (1. e4 Kxe4) 1... Kd4 2. e3+ *\n\n" \
		+ "[Event \"Finales de prueba: Solo posicion\"]\n[Result \"*\"]\n\n*\n"
	if motivo.is_empty():
		pantalla._al_llegar_de_lichess(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), estudio.to_utf8_buffer())
		if pantalla.partidas.size() != habia + 1:
			motivo = "del estudio entra el capitulo con jugadas (habia %d, hay %d)" % [habia, pantalla.partidas.size()]
		else:
			var hallada: bool = false
			for i: int in pantalla._lista.item_count:
				if pantalla._lista.get_item_text(i).contains("Capitulo uno"):
					hallada = true
			if not hallada:
				motivo = "un capitulo se muestra con su nombre"
	if motivo.is_empty():
		pantalla._al_llegar_de_lichess(HTTPRequest.RESULT_SUCCESS, 404, PackedStringArray(), PackedByteArray())
		if not pantalla._aviso.text.contains("404"):
			motivo = "si lichess no lo tiene, se dice"
	pantalla.queue_free()
	# No se deja nada de la prueba en la carpeta de partidas.
	for archivo: String in DirAccess.get_files_at(carpeta):
		if not antes.has(archivo):
			DirAccess.remove_absolute(carpeta.path_join(archivo))
	return motivo
