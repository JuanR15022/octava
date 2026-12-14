extends RefCounted
## Lo que cierra la Fase 1: ajustes, guardado sin perdidas, reanudar, tablas, jugada escrita, teclado y pantallas nuevas.


func _partida(arbol: SceneTree, config: Dictionary, guardada: Dictionary = {}) -> PantallaPartida:
	Ajustes.poner("velocidad", 0.0)
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = config
	pantalla.reanudar = guardada
	arbol.root.add_child(pantalla)
	return pantalla


func _cerrar(pantalla: Node) -> void:
	pantalla.queue_free()
	Guardado.borrar(Guardado.EN_CURSO)
	Ajustes.poner("velocidad", 1.0)


func test_guardado_ida_y_vuelta_y_archivo_roto(_arbol: SceneTree) -> String:
	var ruta: String = "user://prueba_guardado.json"
	if not Guardado.escribir_json(ruta, {"a": 1, "b": ["x", "y"]}):
		return "no se pudo escribir"
	var leido: Variant = Guardado.leer_json(ruta, null)
	if not leido is Dictionary or int((leido as Dictionary)["a"]) != 1 or ((leido as Dictionary)["b"] as Array).size() != 2:
		return "lo leido no es lo escrito"
	if FileAccess.file_exists(ruta + ".tmp"):
		return "no debe quedar el archivo temporal"
	var roto: FileAccess = FileAccess.open(ruta, FileAccess.WRITE)
	roto.store_string("{esto no es json")
	roto.close()
	if Guardado.leer_json(ruta, "defecto") != "defecto":
		return "un archivo roto debe devolver el valor por defecto"
	if not FileAccess.file_exists(ruta + ".roto"):
		return "el archivo roto se guarda aparte para no perderlo"
	Guardado.borrar(ruta)
	Guardado.borrar(ruta + ".roto")
	return ""


func test_ajustes_restablecer_conserva_idioma(_arbol: SceneTree) -> String:
	Ajustes.poner("idioma", "en")
	Ajustes.poner("tablero", "marmol")
	Ajustes.poner("volumen_musica", 0.1)
	Ajustes.restablecer()
	var motivo: String = ""
	if str(Ajustes.leer("tablero")) != "nogal" or absf(float(Ajustes.leer("volumen_musica")) - 0.55) > 0.001:
		motivo = "restablecer debe volver a los valores de fabrica"
	elif str(Ajustes.leer("idioma")) != "en":
		motivo = "restablecer no cambia el idioma"
	elif TranslationServer.get_locale() != "en":
		motivo = "cambiar el idioma en ajustes debe cambiarlo en el programa"
	Ajustes.poner("idioma", "es")
	return motivo


func test_partida_de_adorno_es_legal_y_acaba_en_mate(_arbol: SceneTree) -> String:
	# Las partidas del menu viven ahora en src/ui/exhibicion.gd (y tests/test_inicio_y_menu.gd las repasa todas).
	for i: int in Exhibicion.cuantas():
		var partida: Partida = Partida.nueva()
		for san: String in str(Exhibicion.PARTIDAS[i]["san"]).split(" ", false):
			if not partida.jugar_san(san):
				return "jugada ilegal en la partida %s del menu: %s" % [Exhibicion.clave(i), san]
		if partida.fin != Partida.Fin.MATE:
			return "la partida %s del menu debe acabar en mate" % Exhibicion.clave(i)
	return ""


func test_reanudar_deja_todo_como_estaba(arbol: SceneTree) -> String:
	var config: Dictionary = {"modo": "amigo", "nivel": 2, "color": 0, "ritmo": "5+3"}
	var pantalla: PantallaPartida = _partida(arbol, config)
	for san: String in "d4 Nf6 c4 e6 Nc3".split(" "):
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
	pantalla.reloj.avanzar(7000)
	var fen: String = pantalla.partida.posicion.fen()
	var tiempos: Array = [pantalla.reloj.restante_ms[0], pantalla.reloj.restante_ms[1]]
	pantalla.guardar_en_curso()
	pantalla.queue_free()
	if not Guardado.hay_partida_en_curso():
		return "la partida a medias debe quedar en disco"
	var guardada: Variant = Guardado.leer_json(Guardado.EN_CURSO, null)
	if not guardada is Dictionary:
		return "no se pudo leer la partida a medias"
	var otra: PantallaPartida = _partida(arbol, (guardada as Dictionary)["config"], guardada)
	var motivo: String = ""
	if otra.partida.posicion.fen() != fen:
		motivo = "al reanudar la posicion debe ser la misma"
	elif otra.partida.sans.size() != 5 or otra.partida.comentarios.size() != 5:
		motivo = "al reanudar se conservan las jugadas y sus tiempos"
	elif absi(otra.reloj.restante_ms[0] - int(tiempos[0])) > 50 or absi(otra.reloj.restante_ms[1] - int(tiempos[1])) > 50:
		motivo = "al reanudar los relojes siguen donde iban"
	elif otra.reloj.activo != 1:
		motivo = "al reanudar corre el reloj de quien mueve (negras)"
	elif otra.tablero.posicion.fen() != fen:
		motivo = "el tablero debe mostrar la posicion reanudada"
	# Al terminar, ya no queda nada que continuar.
	otra._rendirse()
	if motivo.is_empty() and Guardado.hay_partida_en_curso():
		motivo = "una partida terminada no se ofrece para continuar"
	_cerrar(otra)
	return motivo


func test_la_espera_entre_ofertas_de_tablas_se_conserva(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "amigo", "nivel": 2, "color": 0, "ritmo": "5+3"})
	for san: String in "e4 e5".split(" "):
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
	pantalla._oferta_en = 2
	if not pantalla.guardar_en_curso():
		return "guardar la partida a medias debe avisar que salio bien"
	pantalla.queue_free()
	var guardada: Variant = Guardado.leer_json(Guardado.EN_CURSO, null)
	if not guardada is Dictionary:
		return "no se pudo leer la partida a medias"
	var otra: PantallaPartida = _partida(arbol, (guardada as Dictionary)["config"], guardada)
	var motivo: String = "" if otra._oferta_en == 2 else "cerrar y abrir no debe saltarse la espera entre ofertas de tablas"
	_cerrar(otra)
	return motivo


func test_tablas_con_un_amigo(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "amigo", "nivel": 1, "color": 0, "ritmo": "sin"})
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e4"))
	pantalla._tablas()
	var motivo: String = ""
	if not pantalla._dialogo.visible or pantalla.partida.terminada():
		motivo = "ofrecer tablas a un amigo debe preguntar, no terminar la partida"
	elif pantalla.tablero.interactivo:
		motivo = "con la pregunta abierta no se puede mover"
	else:
		(pantalla._botones_dialogo.get_child(1) as Button).pressed.emit()
		if pantalla.partida.terminada() or pantalla._dialogo.visible or not pantalla.tablero.interactivo:
			motivo = "al rechazar, la partida sigue"
		elif not pantalla._boton_tablas.disabled:
			motivo = "tras una oferta rechazada hay que esperar unas jugadas para volver a ofrecer"
		else:
			pantalla._oferta_en = -100
			pantalla._tablas()
			(pantalla._botones_dialogo.get_child(0) as Button).pressed.emit()
			if pantalla.partida.fin != Partida.Fin.ACUERDO or pantalla.partida.resultado != "1/2-1/2":
				motivo = "al aceptar, la partida acaba en tablas de comun acuerdo"
	_cerrar(pantalla)
	return motivo


func test_el_bot_decide_las_tablas_por_su_ultimo_calculo(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "bot", "nivel": 5, "color": 0, "ritmo": "sin"})
	var motivo: String = ""
	pantalla._juicio_bot = {"cp": -80}
	if pantalla.bot_acepta_tablas():
		motivo = "en la jugada 1 el bot no acepta tablas"
	for vuelta: int in 8:
		for san: String in ["Nf3", "Nf6", "Ng1", "Ng8"]:
			pantalla.partida.jugar_san(san)
			if pantalla.partida.terminada():
				break
	if pantalla.partida.terminada():
		# La repeticion quintuple la cierra sola: para esta prueba basta con una partida larga sin terminar.
		pantalla.partida = Partida.nueva()
		for san: String in ("e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5 Bb3 d6 c3 O-O h3 Nb8 d4 Nbd7 Nbd2 Bb7 Bc2 Re8 Nf1 Bf8 "
				+ "Ng3 g6 a4 c5 d5 c4").split(" "):
			if not pantalla.partida.jugar_san(san):
				return "jugada ilegal en la partida de prueba: " + san
	if motivo.is_empty():
		pantalla._juicio_bot = {"cp": 180}
		if pantalla.bot_acepta_tablas():
			motivo = "si el bot va mejor, rechaza"
		pantalla._juicio_bot = {"cp": -40}
		if not pantalla.bot_acepta_tablas():
			motivo = "si el bot no va mejor, acepta"
		pantalla._juicio_bot = {"mate": 3}
		if pantalla.bot_acepta_tablas():
			motivo = "si el bot ve mate a su favor, rechaza"
		pantalla._juicio_bot = {}
		if pantalla.bot_acepta_tablas():
			motivo = "sin calculo propio, el bot no acepta a ciegas"
	_cerrar(pantalla)
	return motivo


func test_jugada_escrita(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "amigo", "nivel": 1, "color": 0, "ritmo": "sin"})
	Ajustes.poner("letras_es", true)
	pantalla._al_escribir("Cf3")
	pantalla._al_escribir("Nf6")
	pantalla._al_escribir("g2g3")
	var motivo: String = ""
	if pantalla.partida.sans != PackedStringArray(["Nf3", "Nf6", "g3"]):
		motivo = "deben valer letras espanolas, de PGN y casillas: " + str(pantalla.partida.sans)
	else:
		pantalla._al_escribir("Dh7")
		if pantalla.partida.sans.size() != 3 or pantalla._estado.text.is_empty():
			motivo = "una jugada imposible no se juega y se avisa"
	_cerrar(pantalla)
	return motivo


func test_piezas_comidas_y_ventaja(_arbol: SceneTree) -> String:
	var p: Posicion = Posicion.desde_fen("rnb1kbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKB1R w KQkq - 0 1")
	var blancas: String = PantallaPartida.texto_capturas(p, 0)
	var negras: String = PantallaPartida.texto_capturas(p, 1)
	if blancas != "♕  +6":
		return "las blancas comieron la dama y van 6 arriba: «%s»" % blancas
	if negras != "♘":
		return "las negras comieron un caballo y no van arriba: «%s»" % negras
	return ""


func test_cursor_de_teclado(arbol: SceneTree) -> String:
	Ajustes.poner("velocidad", 0.0)
	var tablero: Tablero = Tablero.new()
	arbol.root.add_child(tablero)
	var elegidas: Array[int] = []
	tablero.jugada_elegida.connect(func(j: int) -> void: elegidas.append(j))
	var teclas: Array[Key] = [KEY_RIGHT, KEY_ENTER, KEY_UP, KEY_UP, KEY_ENTER]
	for tecla: Key in teclas:
		var evento: InputEventKey = InputEventKey.new()
		evento.keycode = tecla
		evento.pressed = true
		tablero._al_teclado(evento)
	var motivo: String = ""
	# El cursor nace en e2; la primera flecha solo lo muestra. Intro elige el peon, dos arriba, Intro juega e4.
	if elegidas.size() != 1 or Notacion.uci(tablero.posicion, elegidas[0]) != "e2e4":
		motivo = "con flechas e Intro debe salir e2e4, salio " + str(elegidas)
	tablero.queue_free()
	Ajustes.poner("velocidad", 1.0)
	return motivo


func test_pantallas_nuevas_se_arman(arbol: SceneTree) -> String:
	var motivo: String = ""
	var inicio: PantallaInicio = PantallaInicio.new()
	arbol.root.add_child(inicio)
	var avisos: Array[int] = []
	inicio.terminado.connect(func() -> void: avisos.append(1))
	inicio._terminar()
	inicio._terminar()
	if avisos.size() != 1:
		motivo = "la pantalla de inicio avisa una sola vez"
	inicio.queue_free()
	var menu: PantallaMenu = PantallaMenu.new()
	arbol.root.add_child(menu)
	menu._mostrar_nueva()
	menu._mostrar_principal()
	for vuelta: int in 6:
		menu._avanzar_demo()
	if menu.tablero.posicion.fen() == Posicion.FEN_INICIAL:
		motivo = "el tablero de adorno del menu debe ir jugando"
	menu.queue_free()
	var ajustes: PantallaAjustes = PantallaAjustes.new()
	arbol.root.add_child(ajustes)
	Ajustes.poner("piezas", "celtic")
	if ajustes.tablero._juego != "celtic":
		motivo = "el tablero de muestra de ajustes cambia al momento"
	Ajustes.poner("piezas", "chessnut")
	ajustes.queue_free()
	var lista: PantallaPartidas = PantallaPartidas.new()
	arbol.root.add_child(lista)
	var antes: int = lista.partidas.size()
	var entraron: int = lista.importar("[Event \"x\"]\n[White \"Ana\"]\n[Black \"Luis\"]\n[Result \"1-0\"]\n\n1. e4 e5 2. Qh5 Ke7 3. Qxe5# 1-0\n")
	if entraron != 1 or lista.partidas.size() != antes + 1:
		motivo = "importar un PGN debe sumar una partida a la lista"
	lista.queue_free()
	return motivo


## Las claves de texto que se arman por partes (tr("TABLERO_" + x)) tambien tienen que existir en los dos idiomas.
func test_textos_armados_por_partes(_arbol: SceneTree) -> String:
	var claves: Array[String] = []
	for clave: Variant in Estilo.TABLEROS:
		claves.append("TABLERO_" + str(clave).to_upper())
	for juego: String in Estilo.PIEZAS:
		claves.append("PIEZAS_" + juego.to_upper())
		for pieza: String in ["wP", "wN", "wB", "wR", "wQ", "wK", "bP", "bN", "bB", "bR", "bQ", "bK"]:
			if not FileAccess.file_exists("res://arte/piezas/%s/%s.svg" % [juego, pieza]):
				return "falta la pieza %s/%s" % [juego, pieza]
	for n: int in range(1, 5):
		claves.append("TRAMO_%d" % n)
	for ritmo: String in PantallaMenu.RITMOS:
		if ritmo != "sin":
			claves.append(PantallaMenu._categoria(ritmo))
	for idioma: String in ["es", "en"]:
		var traduccion: Translation = TranslationServer.get_translation_object(idioma)
		if traduccion == null:
			return "no hay traduccion para " + idioma
		for clave: String in claves:
			if str(traduccion.get_message(clave)).is_empty():
				return "falta %s en %s" % [clave, idioma]
	return ""
