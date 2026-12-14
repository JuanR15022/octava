extends RefCounted


func test_la_guia_conserva_la_partida_entre_arranques(_arbol: SceneTree) -> String:
	var guion: GDScript = load("res://src/aprender/guia_inicio.gd") if ResourceLoader.exists("res://src/aprender/guia_inicio.gd") else null
	if guion == null:
		return "falta un estado de la guía que se pueda guardar y retomar"
	var guia: RefCounted = guion.new("user://prueba_guia_%d.json" % Time.get_ticks_usec())
	var partida: Partida = Partida.nueva()
	partida.jugar_san("e4")
	partida.jugar_san("e5")
	partida.rendirse(0)
	guia.call("comenzar")
	guia.call("guardar_partida", partida, 0)
	var reabierta: RefCounted = guion.new(guia.get("ruta"))
	var guardada: Partida = reabierta.call("partida")
	if guardada == null or guardada.sans != partida.sans or guardada.resultado != partida.resultado:
		return "al retomar la guía debe entrar en la revisión de la partida ya jugada"
	var datos: Dictionary = reabierta.get("datos")
	if datos.get("etapa") != "revision" or int(datos.get("color", -1)) != 0:
		return "se debe conservar el paso siguiente y el bando del jugador"
	return ""


func test_ubicacion_y_controles_de_la_guia(arbol: SceneTree) -> String:
	var guia: GuiaInicio = GuiaInicio.new("user://prueba_guia_controles_%d.json" % Time.get_ticks_usec())
	var config: Dictionary = guia.configuracion()
	if not config.get("clasificada") or Rivales.por_id(str(config["rival"])).is_empty():
		return "la ubicación debe jugar contra un rival de campaña y contar en Glicko"
	var pantalla: PantallaGuia = PantallaGuia.new()
	pantalla.titulo = pantalla.tr("GUIA_TITULO")
	pantalla.botones = [{"clave": "jugar", "texto": pantalla.tr("GUIA_JUGAR")}]
	var acciones: Array[String] = []
	pantalla.accion.connect(func(accion: String) -> void: acciones.append(accion))
	arbol.root.add_child(pantalla)
	await arbol.process_frame
	await arbol.process_frame
	var foco: Button = arbol.root.gui_get_focus_owner() as Button
	var motivo: String = ""
	if foco == null or not pantalla.is_ancestor_of(foco):
		motivo = "la guía debe abrir con un botón enfocado"
	else:
		var evento: InputEventJoypadButton = InputEventJoypadButton.new()
		evento.device = 0
		evento.button_index = JOY_BUTTON_A
		evento.pressed = true
		arbol.root.push_input(evento, true)
		evento = evento.duplicate()
		evento.pressed = false
		arbol.root.push_input(evento, true)
		if acciones != ["jugar"]:
			motivo = "el mando debe activar el botón enfocado"
	pantalla.queue_free()
	await arbol.process_frame
	guia.comenzar()
	guia.saltar()
	if motivo.is_empty() and GuiaInicio.new(guia.ruta).mostrar_al_abrir():
		motivo = "una guía saltada no debe reaparecer al abrir"
	return motivo


## Si el disco no deja escribir la guia, quien llama debe saberlo para no borrar la partida en curso ya contada.
func test_guardar_partida_avisa_si_no_se_pudo_escribir(_arbol: SceneTree) -> String:
	var guia: GuiaInicio = GuiaInicio.new("user://carpeta_que_no_existe_%d/guia.json" % Time.get_ticks_usec())
	var partida: Partida = Partida.nueva()
	partida.jugar_san("e4")
	partida.rendirse(1)
	if guia.guardar_partida(partida, 0):
		return "guardar_partida debe devolver falso si no pudo escribir"
	if guia.etapa() != "revision" or guia.partida() == null:
		return "aunque no se escriba, la guia en memoria debe seguir a la revision con la partida"
	var buena: GuiaInicio = GuiaInicio.new("user://prueba_guia_bien_%d.json" % Time.get_ticks_usec())
	if not buena.guardar_partida(partida, 0):
		return "guardar_partida debe devolver verdadero cuando escribe"
	return ""
