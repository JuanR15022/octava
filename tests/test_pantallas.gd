extends RefCounted
## Las pantallas de punta a punta, sin ventana: partida entre dos, partida contra el bot real, revision y textos.

const RUTA: String = "res://motores/stockfish/bin/stockfish.exe"


func _motor() -> MotorUci:
	var ruta: String = ProjectSettings.globalize_path(RUTA)
	if not FileAccess.file_exists(ruta):
		print("  (saltada: falta ", RUTA, ")")
		return null
	var motor: MotorUci = MotorUci.new()
	if not motor.iniciar(ruta):
		return null
	motor.opcion("Threads", 1)
	motor.opcion("Hash", 16)
	return motor


func _partida(arbol: SceneTree, config: Dictionary, motor: MotorUci) -> PantallaPartida:
	Ajustes.poner("velocidad", 0.0)
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = config
	pantalla.motor = motor
	arbol.root.add_child(pantalla)
	return pantalla


func _cerrar(pantalla: Node, motor: MotorUci) -> void:
	pantalla.queue_free()
	if motor != null:
		motor.cerrar()
	Ajustes.poner("velocidad", 1.0)


func test_partida_entre_dos_hasta_el_mate(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "amigo", "nivel": 1, "color": 0, "ritmo": "5+3"}, null)
	var motivo: String = ""
	for san: String in "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#".split(" "):
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
	if pantalla.partida.fin != Partida.Fin.MATE or pantalla.partida.ganador() != 0:
		motivo = "la partida debe acabar en mate de las blancas"
	elif not pantalla._final.visible:
		motivo = "debe aparecer el cartel de fin"
	elif pantalla.tablero.interactivo:
		motivo = "tras el final no se puede seguir moviendo"
	elif pantalla.reloj.activo >= 0:
		motivo = "el reloj debe parar al terminar"
	elif pantalla.partida.comentarios.size() != 7:
		motivo = "cada jugada con reloj debe guardar su tiempo para el PGN"
	elif DirAccess.get_files_at("user://partidas").is_empty():
		motivo = "la partida terminada debe quedar guardada en PGN"
	_cerrar(pantalla, null)
	return motivo


func test_deshacer_y_rendirse(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "amigo", "nivel": 1, "color": 0, "ritmo": "sin"}, null)
	var motivo: String = ""
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e4"))
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e5"))
	pantalla._deshacer()
	if pantalla.partida.medias_jugadas() != 1 or pantalla.tablero.posicion.fen() != pantalla.partida.posicion.fen():
		motivo = "deshacer debe quitar una jugada y el tablero debe mostrarlo"
	pantalla._rendirse()
	if pantalla.partida.fin != Partida.Fin.RENDICION or pantalla.partida.ganador() != 0:
		motivo = "si se rinde el que mueve (negras), ganan las blancas"
	_cerrar(pantalla, null)
	return motivo


func test_bandera_termina_la_partida(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "amigo", "nivel": 1, "color": 0, "ritmo": "1+0"}, null)
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e4"))
	pantalla.reloj.avanzar(61000)
	pantalla._process(0.0)
	var motivo: String = ""
	if pantalla.partida.fin != Partida.Fin.TIEMPO or pantalla.partida.ganador() != 0:
		motivo = "si a las negras se les acaba el tiempo, ganan las blancas"
	_cerrar(pantalla, null)
	return motivo


func test_el_bot_contesta_y_se_puede_deshacer(arbol: SceneTree) -> String:
	var motor: MotorUci = _motor()
	if motor == null:
		return ""
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "bot", "nivel": 1, "color": 0, "ritmo": "sin"}, motor)
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e4"))
	var inicio: int = Time.get_ticks_msec()
	while pantalla.partida.medias_jugadas() < 2 and Time.get_ticks_msec() - inicio < 30000:
		await arbol.process_frame
	var motivo: String = ""
	if pantalla.partida.medias_jugadas() != 2:
		motivo = "el bot no contesto en 30 s"
	else:
		pantalla._deshacer()
		if pantalla.partida.medias_jugadas() != 0 or pantalla.partida.turno() != 0:
			motivo = "contra el bot, deshacer devuelve el turno a la persona"
	_cerrar(pantalla, motor)
	return motivo


func test_el_bot_abre_si_juego_con_negras(arbol: SceneTree) -> String:
	var motor: MotorUci = _motor()
	if motor == null:
		return ""
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "bot", "nivel": 4, "color": 1, "ritmo": "3+2"}, motor)
	var inicio: int = Time.get_ticks_msec()
	while pantalla.partida.medias_jugadas() < 1 and Time.get_ticks_msec() - inicio < 30000:
		await arbol.process_frame
	var motivo: String = ""
	if pantalla.partida.medias_jugadas() != 1:
		motivo = "con negras, el bot debe hacer la primera jugada"
	elif pantalla.tablero.orientacion != 1:
		motivo = "con negras, mis piezas van abajo"
	_cerrar(pantalla, motor)
	return motivo


func test_revision_muestra_el_informe(arbol: SceneTree) -> String:
	var motor: MotorUci = _motor()
	if motor == null:
		return ""
	var partida: Partida = Partida.nueva()
	for san: String in "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#".split(" "):
		partida.jugar_san(san)
	var pantalla: PantallaRevision = PantallaRevision.new()
	pantalla.partida = partida
	pantalla.motor = motor
	arbol.root.add_child(pantalla)
	pantalla._analizador.nodos = 40000
	var inicio: int = Time.get_ticks_msec()
	while pantalla._informe.is_empty() and Time.get_ticks_msec() - inicio < 60000:
		motor.procesar()
		await arbol.process_frame
	var motivo: String = ""
	if pantalla._informe.is_empty():
		motivo = "la revision no termino en 60 s"
	elif pantalla._lista.item_count != 7:
		motivo = "la lista debe tener las 7 medias jugadas"
	else:
		pantalla._mostrar(2)
		if pantalla.tablero.posicion.fen() != "rnbqkbnr/pppp1ppp/8/4p2Q/4P3/8/PPPP1PPP/RNB1KBNR b KQkq - 1 2":
			motivo = "al elegir la tercera media jugada el tablero debe mostrar esa posicion"
		pantalla._mostrar(-5)
		if pantalla._actual != -1:
			motivo = "no se puede retroceder antes del inicio"
	_cerrar(pantalla, motor)
	return motivo


func test_menu_lanza_la_partida(arbol: SceneTree) -> String:
	var menu: PantallaMenu = PantallaMenu.new()
	arbol.root.add_child(menu)
	var recibidas: Array[Dictionary] = []
	menu.jugar.connect(func(config: Dictionary) -> void: recibidas.append(config))
	menu._lanzar("amigo")
	var motivo: String = ""
	if recibidas.size() != 1 or recibidas[0].get("modo") != "amigo" or not recibidas[0].has("ritmo"):
		motivo = "el menu debe avisar con el modo y el ritmo elegidos"
	menu.queue_free()
	return motivo


## Toda clave usada con tr("...") en el codigo tiene fila en textos.csv con espanol e ingles.
func test_textos_completos(_arbol: SceneTree) -> String:
	var claves: Dictionary = {}
	var csv: FileAccess = FileAccess.open("res://i18n/textos.csv", FileAccess.READ)
	if csv == null:
		return "no se pudo abrir i18n/textos.csv"
	while not csv.eof_reached():
		var fila: PackedStringArray = csv.get_csv_line()
		if fila.size() >= 3 and not fila[1].is_empty() and not fila[2].is_empty():
			claves[fila[0]] = true
	var patron: RegEx = RegEx.create_from_string("tr\\(\"([A-Z0-9_]+)\"")
	var pendientes: Array[String] = ["res://src"]
	while not pendientes.is_empty():
		var carpeta: String = pendientes.pop_back()
		for sub: String in DirAccess.get_directories_at(carpeta):
			pendientes.append(carpeta.path_join(sub))
		for archivo: String in DirAccess.get_files_at(carpeta):
			if not archivo.ends_with(".gd"):
				continue
			for hallazgo: RegExMatch in patron.search_all(FileAccess.get_file_as_string(carpeta.path_join(archivo))):
				var clave: String = hallazgo.get_string(1)
				if clave.ends_with("_"):
					continue
				if not claves.has(clave):
					return "falta la clave %s en textos.csv (%s)" % [clave, archivo]
	for fin: int in range(1, Partida.Fin.size()):
		if not claves.has("FIN_%d" % fin):
			return "falta el texto del final FIN_%d" % fin
	for clave: String in Medida.CLAVES:
		if not claves.has("CLASE_" + clave):
			return "falta el texto de la clase %s" % clave
	return ""
