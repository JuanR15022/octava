extends RefCounted
## Bot Juan: perfil desde las partidas del dueno, libro de aperturas propio, eleccion entre jugadas naturales y voz.

const CARPETA: String = "user://prueba_bot_juan"


func _pgn(blancas: String, negras: String, jugadas: String, resultado: String = "1-0") -> String:
	return "[Event \"?\"]\n[White \"%s\"]\n[Black \"%s\"]\n[Result \"%s\"]\n\n%s %s\n\n" % [blancas, negras, resultado, jugadas, resultado]


func _partidas(texto: String) -> Array[Partida]:
	var lista: Array[Partida] = []
	for partida: Partida in Pgn.importar(texto)["partidas"]:
		lista.append(partida)
	return lista


func _limpiar() -> void:
	Guardado.borrar(CARPETA + "_bot_juan.json")
	if not DirAccess.dir_exists_absolute(CARPETA):
		return
	for archivo: String in DirAccess.get_files_at(CARPETA):
		DirAccess.remove_absolute(CARPETA.path_join(archivo))
	DirAccess.remove_absolute(CARPETA)


func test_solo_cuentan_sus_partidas_y_sus_jugadas(_arbol: SceneTree) -> String:
	var texto: String = _pgn("juanito", "Otro", "1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Bxc6 dxc6 5. O-O f6") \
		+ _pgn("Otro", "Juanito", "1. d4 Nf6 2. c4 g6 3. Nc3 Bg7", "0-1") \
		+ _pgn("Fulano", "Mengano", "1. c4 c5 2. Nc3 Nc6") \
		+ _pgn("Jugador", "Jugador 2", "1. f4 d5 2. Nf3 Nf6")
	var perfil: Dictionary = BotJuan.construir(_partidas(texto), PackedStringArray(["juanito", "jugador"]))
	if int(perfil["partidas"]) != 2:
		return "son suyas dos partidas (ni la ajena ni la de dos personas en el mismo PC): %d" % int(perfil["partidas"])
	if int(perfil["jugadas"]) != 8:
		return "se cuentan solo sus jugadas (5 de blancas y 3 de negras): %d" % int(perfil["jugadas"])
	if absf(float(perfil["capturas"]) - 1.0 / 8.0) > 0.001 or absf(float(perfil["enroque_corto"]) - 0.5) > 0.001:
		return "una captura en ocho jugadas y un enroque corto en dos partidas"
	var libro: Dictionary = perfil["libro"]
	if int((libro[""] as Dictionary).get("e2e4", 0)) != 1 or (libro[""] as Dictionary).size() != 1:
		return "el libro de blancas arranca con su jugada, no con la de otros"
	if int((libro.get("d2d4", {}) as Dictionary).get("g8f6", 0)) != 1:
		return "el libro de negras guarda su respuesta"
	if libro.has("e2e4"):
		return "las respuestas del rival no entran en su libro"
	return ""


func test_el_libro_sale_con_su_frecuencia(_arbol: SceneTree) -> String:
	var texto: String = ""
	for i: int in 9:
		texto += _pgn("yo", "x", "1. e4 e5 2. Nf3 Nc6")
	texto += _pgn("yo", "x", "1. d4 d5 2. c4 e6")
	var perfil: Dictionary = BotJuan.construir(_partidas(texto), PackedStringArray(["yo"]))
	var azar: RandomNumberGenerator = RandomNumberGenerator.new()
	azar.seed = 7
	var e4: int = 0
	for i: int in 400:
		var jugada: String = BotJuan.de_libro(perfil, PackedStringArray(), azar)
		if not jugada in ["e2e4", "d2d4"]:
			return "del libro solo salen sus jugadas: %s" % jugada
		if jugada == "e2e4":
			e4 += 1
	if e4 < 320 or e4 > 395:
		return "e4 debe salir cerca de 9 de cada 10 veces (salio %d de 400)" % e4
	if BotJuan.de_libro(perfil, PackedStringArray(["a2a3"]), azar) != "":
		return "donde nunca estuvo no hay libro"
	if BotJuan.mas_jugada(perfil, PackedStringArray()) != "e2e4":
		return "su primera jugada mas repetida es e4"
	return ""


func test_el_estilo_pesa_segun_las_partidas(_arbol: SceneTree) -> String:
	# Posicion con una captura y una jugada tranquila igual de naturales.
	var p: Posicion = Posicion.desde_fen("rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2")
	var politica: Dictionary = {"e4d5": 0.40, "e4e5": 0.42, "a2a3": 0.01}
	var azar: RandomNumberGenerator = RandomNumberGenerator.new()
	azar.seed = 3
	var tipos: Array[float] = [0.0, 0.28, 0.15, 0.15, 0.14, 0.14, 0.14]
	var capturador: Dictionary = {"partidas": 60, "capturas": 0.30, "jaques": 0.06, "tipos": tipos}
	var tranquilo: Dictionary = {"partidas": 60, "capturas": 0.10, "jaques": 0.06, "tipos": tipos}
	var novato: Dictionary = {"partidas": 0, "capturas": 0.30, "jaques": 0.06, "tipos": tipos}
	if BotJuan.elegir(politica, "e4e5", p, capturador, 20, azar) != "e4d5":
		return "quien captura mucho toma el peon"
	if BotJuan.elegir(politica, "e4e5", p, tranquilo, 20, azar) != "e4e5":
		return "quien captura poco avanza"
	if BotJuan.elegir(politica, "e4e5", p, novato, 20, azar) != "e4e5":
		return "sin partidas el perfil no pesa: sale la mas natural"
	if absf(BotJuan.gusto(p, Notacion.de_uci(p, "e4d5"), novato) - 1.0) > 0.001:
		return "sin partidas el gusto es neutro"
	# Una jugada que la red casi no considera no sale nunca, por mucho que encaje con el estilo.
	for i: int in 50:
		if BotJuan.elegir(politica, "e4e5", p, capturador, 2, azar) == "a2a3":
			return "las jugadas poco naturales quedan fuera"
	if BotJuan.fiabilidad({"partidas": 15}) != 0.5 or BotJuan.fiabilidad({"partidas": 90}) != 1.0:
		return "la fiabilidad sube con las partidas hasta 30"
	return ""


func test_lee_la_carpeta_y_la_ficha_lo_cuenta(arbol: SceneTree) -> String:
	var carpeta_antes: String = BotJuan.carpeta
	var usuarios_antes: String = str(Ajustes.leer("mis_usuarios"))
	BotJuan.carpeta = CARPETA
	_limpiar()
	Ajustes.poner("mis_usuarios", "")
	var pantalla: PantallaRivales = PantallaRivales.new()
	pantalla.elegido = BotJuan.ID
	arbol.root.add_child(pantalla)
	await arbol.process_frame
	var motivo: String = ""
	if int(BotJuan.perfil().get("partidas", 0)) != 0:
		motivo = "sin partidas el perfil esta vacio"
	var texto: String = _pgn("MiUsuario", "Rival", "1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5") + _pgn("Rival", "miusuario", "1. d4 d5 2. c4 e6", "0-1")
	if motivo.is_empty() and pantalla.traer_pgn(texto) != 0:
		motivo = "sin su usuario no se sabe cuales son suyas"
	if motivo.is_empty() and not pantalla._aviso_juan.contains(pantalla.tr("BJ_FALTA_USUARIO")):
		motivo = "se le pide el usuario cuando ninguna partida se reconoce"
	if motivo.is_empty():
		Ajustes.poner("mis_usuarios", "MiUsuario, otro")
		if int(BotJuan.perfil().get("partidas", 0)) != 2:
			motivo = "con su usuario las dos partidas son suyas (sin importar mayusculas)"
	if motivo.is_empty():
		# Lo leido se recuerda: un archivo que ya estaba no se vuelve a leer aunque cambie por dentro; uno nuevo si.
		var memoria: Variant = Guardado.leer_json(BotJuan.ruta_memoria(), null)
		if not (memoria is Dictionary) or ((memoria as Dictionary).get("archivos", {}) as Dictionary).size() != 2:
			motivo = "lo que aporta cada archivo queda guardado para no leerlo otra vez"
		else:
			pantalla.traer_pgn(_pgn("miusuario", "Zutano", "1. c4 e5 2. Nc3 Nf6"))
			if int(BotJuan.perfil().get("partidas", 0)) != 3 or BotJuan.de_libro(BotJuan.perfil(), PackedStringArray(["d2d4"]), RandomNumberGenerator.new()) != "d7d5":
				motivo = "una partida nueva se suma a lo ya recordado (%d partidas; libro %s; archivos %s)" % [int(BotJuan.perfil().get("partidas", 0)), str((BotJuan.perfil()["libro"] as Dictionary).keys()), str(DirAccess.get_files_at(CARPETA))]
	if motivo.is_empty():
		var config: Dictionary = pantalla.configuracion(true)
		if str(config.get("rival", "")) != BotJuan.ID or config.has("clasificada"):
			motivo = "contra Bot Juan nunca se juega por el nivel"
	if motivo.is_empty():
		var rival: Dictionary = BotJuan.rival("10+0", Repaso.hoy())
		var base: int = int(rival["elo"])
		Ajustes.poner("bot_juan_exigente", true)
		if int(BotJuan.rival("10+0", Repaso.hoy())["elo"]) != base + 100:
			motivo = "exigente = 100 puntos mas"
		Ajustes.poner("bot_juan_exigente", false)
	pantalla.queue_free()
	_limpiar()
	BotJuan.carpeta = carpeta_antes
	Ajustes.poner("mis_usuarios", usuarios_antes)
	return motivo


func test_la_voz_de_juan_solo_con_su_interruptor(_arbol: SceneTree) -> String:
	var reemplazo: String = Voces.id_para(Voces.PERSONAJE_JUAN, "", false)
	if reemplazo in Voces.CLONADAS or not Voces.es_estandar(reemplazo):
		return "con el interruptor apagado Bot Juan habla con una voz estandar de reemplazo"
	if reemplazo != Voces.id_de(Voces.clave_efectiva(Voces.PERSONAJE_JUAN, Voces.REEMPLAZO_JUAN)):
		return "la voz de reemplazo es la anunciada"
	if not Voces.id_para(Voces.PERSONAJE_JUAN, "", true) in Voces.CLONADAS:
		return "con el interruptor encendido usa su voz"
	# Nadie mas llega a una voz clonada, ni con el interruptor encendido.
	for personaje: String in ["narrador", "entrenador", "rival", ""]:
		for clave: String in ["", "will", "george"]:
			if Voces.id_para(personaje, clave, true) in Voces.CLONADAS:
				return "%s no puede salir con la voz de Juan" % personaje
	for rival: Dictionary in Rivales.LISTA:
		if Voces.id_de(str(rival["voz"])) in Voces.CLONADAS or str(rival["id"]) == BotJuan.ID:
			return "ningun rival de la escalera lleva la voz ni el nombre de Bot Juan"
	if bool(Ajustes.DEFECTO["voz_juan_verificada"]):
		return "el interruptor de la voz de Juan viene apagado"
	if BotJuan.rival("10+0", 0)["voz"] != Voces.REEMPLAZO_JUAN:
		return "la ficha de Bot Juan lleva la voz de reemplazo"
	return ""


func test_la_partida_contra_bot_juan(arbol: SceneTree) -> String:
	Ajustes.poner("velocidad", 0.0)
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = {"modo": "bot", "rival": BotJuan.ID, "nivel": 3, "color": 1, "ritmo": "sin", "clasificada": true}
	arbol.root.add_child(pantalla)
	await arbol.process_frame
	var motivo: String = ""
	if not pantalla.es_bot_juan() or pantalla.clasificada():
		motivo = "es Bot Juan y la partida no cuenta para el nivel"
	elif str(pantalla.partida.etiquetas["White"]) != "Bot Juan" or not pantalla._caja_rival.visible:
		motivo = "Bot Juan aparece con su nombre y su retrato"
	pantalla.queue_free()
	Guardado.borrar(Guardado.EN_CURSO)
	Ajustes.poner("velocidad", 1.0)
	return motivo
