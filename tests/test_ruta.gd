extends RefCounted
## La ruta de aprendizaje: sale del nivel, avanza con lo que se hace, pone delante lo que mas se falla y lleva
## directo al paso que sigue desde Aprender y desde el menu.

const RUTA: String = "user://prueba_ruta.json"
const RUTA_NIVEL: String = "user://prueba_ruta_nivel.json"


func _antes() -> void:
	Guardado.borrar(RUTA)
	Guardado.borrar(RUTA_NIVEL)
	Progreso.reiniciar(RUTA)
	MiNivel.reiniciar(RUTA_NIVEL)


func _despues() -> void:
	Guardado.borrar(RUTA)
	Guardado.borrar(RUTA_NIVEL)
	Progreso.reiniciar("user://aprender.json")
	MiNivel.reiniciar("user://nivel.json")


func test_cada_paso_existe_y_tiene_texto(_arbol: SceneTree) -> String:
	var vistos: Dictionary = {}
	var techo: int = 0
	for i: int in Ruta.TRAMOS.size():
		if int(Ruta.TRAMOS[i]["hasta"]) <= techo:
			return "los tramos van de menor a mayor nivel"
		techo = int(Ruta.TRAMOS[i]["hasta"])
		for escrito: String in Ruta.TRAMOS[i]["pasos"]:
			if vistos.has(escrito):
				return "paso repetido: " + escrito
			vistos[escrito] = true
			var partes: PackedStringArray = escrito.split(":")
			var existe: bool = false
			match partes[0]:
				"leccion":
					existe = not Lecciones.por_clave(partes[1]).is_empty()
				"final":
					existe = not Finales.por_clave(partes[1]).is_empty()
				"apertura":
					existe = not AperturasIdeas.por_clave(partes[1]).is_empty()
				"puzzles":
					existe = Puzzles.TEMAS.has(partes[1]) and partes.size() == 3 and int(partes[2]) > 0
			if not existe:
				return "el paso %s no lleva a nada" % escrito
		for idioma: String in ["es", "en"]:
			var clave: String = "RUTA_TRAMO_" + str(Ruta.TRAMOS[i]["clave"]).to_upper()
			if TranslationServer.get_translation_object(idioma).get_message(clave).is_empty():
				return "falta %s en %s" % [clave, idioma]
	for paso: Dictionary in Ruta.pasos(1):
		if Ruta.titulo(paso).is_empty() or Ruta.titulo(paso).begins_with("RUTA_") or Ruta.nombre(paso).contains("_"):
			return "paso sin texto: %s" % str(paso)
	return ""


func test_la_ruta_sale_del_nivel_y_cambia_al_subir(_arbol: SceneTree) -> String:
	_antes()
	var hoy: int = 20000
	var motivo: String = ""
	var estado: Dictionary = Ruta.estado(hoy)
	if str(estado["de"]) != "inicial" or int(estado["tramo"]) != Ruta.tramo_de(1000):
		motivo = "quien no ha jugado nada empieza en el tramo de 1000"
	# Gana varias partidas por el nivel contra gente fuerte: sube de tramo.
	if motivo.is_empty():
		for _i: int in 8:
			MiNivel.anotar("rapida", "elena", 2200.0, 60.0, 1.0, hoy)
		var arriba: Dictionary = Ruta.estado(hoy)
		if str(arriba["de"]) != "partidas" or int(arriba["tramo"]) <= int(estado["tramo"]):
			motivo = "al subir de nivel la ruta pasa a un tramo mas alto (iba en %d, va en %d)" % [int(estado["tramo"]), int(arriba["tramo"])]
		elif arriba["pasos"] == estado["pasos"]:
			motivo = "otro tramo trae otros pasos"
	if motivo.is_empty() and (Ruta.tramo_de(500) != 0 or Ruta.tramo_de(899) != 0 or Ruta.tramo_de(900) != 1 or Ruta.tramo_de(2500) != 4):
		motivo = "los limites de los tramos"
	_despues()
	return motivo


func test_avanza_con_lo_hecho_y_pone_delante_lo_que_se_falla(_arbol: SceneTree) -> String:
	_antes()
	var hoy: int = 20000
	var motivo: String = ""
	var estado: Dictionary = Ruta.estado(hoy)
	var primero: Dictionary = estado["siguiente"]
	if Ruta.destino(primero) != "lecciones:pasillo" or int(estado["hechos"]) != 0:
		motivo = "el primer paso del tramo de 1000 es la leccion del pasillo (sale %s)" % Ruta.destino(primero)
	if motivo.is_empty():
		Progreso.marcar("lecciones", "pasillo")
		Progreso.marcar("lecciones", "horquilla")
		estado = Ruta.estado(hoy)
		if int(estado["hechos"]) != 2 or Ruta.destino(estado["siguiente"]) != "puzzles:fork":
			motivo = "hechas dos lecciones, siguen los puzzles de horquilla (sale %s)" % Ruta.destino(estado["siguiente"])
	if motivo.is_empty():
		for _i: int in 5:
			Progreso.anotar_temas(["fork", "short"], true)
		estado = Ruta.estado(hoy)
		var paso: Dictionary = estado["siguiente"]
		if int(paso["avance"]) != 5 or int(paso["meta"]) != 12 or not Ruta.titulo(paso).contains("5"):
			motivo = "los aciertos del tema cuentan para su paso: %s" % Ruta.titulo(paso)
	# Falla mucho las clavadas: eso pasa delante.
	if motivo.is_empty():
		for i: int in 8:
			Progreso.anotar_temas(["pin"], i < 2)
		estado = Ruta.estado(hoy)
		if Ruta.punto_debil() != "pin" or str((estado["siguiente"] as Dictionary)["tipo"]) != "refuerzo" \
				or Ruta.destino(estado["siguiente"]) != "puzzles:pin":
			motivo = "el tema que mas se falla va primero (sale %s)" % Ruta.destino(estado["siguiente"])
	# Y un error propio pendiente va antes que todo.
	if motivo.is_empty():
		Progreso.agregar_error({"fen": Posicion.inicial().fen(), "mejor": "e2e4", "jugada": "a2a3"}, hoy)
		estado = Ruta.estado(hoy)
		if Ruta.destino(estado["siguiente"]) != "errores":
			motivo = "los errores de hoy van delante (sale %s)" % Ruta.destino(estado["siguiente"])
	# El archivo guarda la cuenta por tema y la vuelve a leer.
	if motivo.is_empty():
		Progreso.guardar()
		Progreso.reiniciar(RUTA)
		if Progreso.tema("fork") != Vector2i(5, 0) or Progreso.tema("pin") != Vector2i(2, 6):
			motivo = "la cuenta por tema se guarda (%s, %s)" % [str(Progreso.tema("fork")), str(Progreso.tema("pin"))]
	_despues()
	return motivo


func test_aprender_y_el_menu_llevan_al_paso_que_sigue(arbol: SceneTree) -> String:
	_antes()
	var motivo: String = ""
	var portada: PantallaAprender = PantallaAprender.new()
	arbol.root.add_child(portada)
	var pedidas: Array[String] = []
	portada.abrir.connect(func(que: String) -> void: pedidas.append(que))
	var seguir: Button = portada.find_child("SeguirRuta", true, false) as Button
	if seguir == null or not seguir.text.contains(Lecciones.texto_titulo(Lecciones.por_clave("pasillo"))):
		motivo = "Aprender muestra el paso que sigue"
	else:
		seguir.pressed.emit()
		if pedidas != ["lecciones:pasillo"]:
			motivo = "el boton de la ruta abre ese paso: %s" % str(pedidas)
	portada.queue_free()
	if motivo.is_empty():
		var menu: PantallaMenu = PantallaMenu.new()
		arbol.root.add_child(menu)
		var del_menu: Array[String] = []
		menu.abrir.connect(func(que: String) -> void: del_menu.append(que))
		var atajo: Button = menu.find_child("AtajoRuta", true, false) as Button
		if atajo == null:
			motivo = "el menu sugiere el paso que sigue"
		else:
			atajo.pressed.emit()
			if del_menu != ["estudio:lecciones:pasillo"]:
				motivo = "el atajo del menu abre ese paso: %s" % str(del_menu)
		menu.queue_free()
	# Las pantallas se abren en lo pedido.
	if motivo.is_empty():
		var lecciones: PantallaLecciones = PantallaLecciones.new()
		lecciones.destino = "clavada"
		arbol.root.add_child(lecciones)
		if str(lecciones._leccion.get("clave", "")) != "clavada":
			motivo = "la pantalla de lecciones se abre en la leccion pedida"
		lecciones.queue_free()
	if motivo.is_empty():
		var aperturas: PantallaAperturas = PantallaAperturas.new()
		aperturas.destino = "londres"
		arbol.root.add_child(aperturas)
		if str(aperturas._apertura.get("clave", "")) != "londres":
			motivo = "la pantalla de aperturas se abre en la apertura pedida"
		aperturas.queue_free()
	if motivo.is_empty():
		var puzzles: PantallaPuzzle = PantallaPuzzle.new()
		puzzles.tema_inicial = "fork"
		arbol.root.add_child(puzzles)
		if puzzles._tema != "fork" or puzzles.sesion == null or not Array(puzzles.sesion.puzzle["temas"]).has("fork"):
			motivo = "la pantalla de puzzles se abre con el tema pedido"
		puzzles.queue_free()
	await arbol.process_frame
	_despues()
	return motivo
