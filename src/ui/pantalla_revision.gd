class_name PantallaRevision
extends Control
## Revision basica despues de la partida: grafica de quien iba ganando, precision de cada jugador y cada jugada con
## su clase. Al tocar una jugada, el tablero muestra ese momento y la que el motor preferia.

signal salir
## Pide una partida nueva contra el bot desde la posicion que se esta mirando.
signal rejugar(config: Dictionary)
signal analisis_listo(informe: Dictionary)

const ESPERA_VOZ_MS: int = 350
const ESPERA_REDACCION_MS: int = 1500

var partida: Partida
var motor: MotorUci
var tablero: Tablero
var _boton_vista: Button
var _marco: Control
var _analizador: Analizador = Analizador.new()
var _informe: Dictionary = {}
var _barra: ProgressBar
var _precision: Label
var _grafica: Control
var _lista: ItemList
var _detalle: RichTextLabel
var _actual: int = -1
## En la revision la pieza viaja algo mas despacio que al jugar (de 0,24 a 0,28 s): se quiere ver de donde a donde fue.
const CALMA: float = 1.4
var _apertura: Label
var _nota_errores: Label
var _fila_errores: HBoxContainer
var _boton_rejugar: Button
var _boton_momento: Button
var _momentos: PackedInt32Array = PackedInt32Array()
var _tarjeta: Dictionary = {}
var _boton_tarjeta: Button
var _capa_tarjeta: Control
var _estado_tarjeta: Label
var _botones_exportar: Array[Button] = []
var _grabador: Grabador
var _exportando: bool = false
var _redactor: Redactor
## Si se espera una respuesta del redactor (el redactor ya descarta por su cuenta las de pedidos viejos).
var _espera_redactor: bool = false
var _hechos_porque: Array[Dictionary] = []
var _explicacion: String = ""
var _base_detalle: String = ""
var _pregunta: LineEdit
var _voz_aviso: Label
var _subtitulo_voz: Label
var _guion: Dictionary = {}
var _solicitado_en: int = 0
var _voz_pendiente: bool = false
var _voz_hasta: int = 0
var _redaccion_hasta: int = 0
var _temporizador: Timer
var _tarea_album: int = -1
var _pasos: Array[Callable] = []
var _tarea_progreso: int = -1
var _reproduccion: Timer
var _boton_reproducir: Button
var _explicacion_inicial_pendiente: bool = false
var explicacion_forzada: bool = false
var salida_clave: String = "MENU"
## El boton que toma el foco al usar mando o teclado.
var _boton_de_partida: Button
var _posiciones: Dictionary = {}
var _claves_precarga: PackedInt32Array = PackedInt32Array()
var _indices_precarga: Array[int] = []
var _frases_precarga: Array[String] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fila: HBoxContainer = HBoxContainer.new()
	fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fila)
	var zona_tablero: VBoxContainer = VBoxContainer.new()
	zona_tablero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(zona_tablero)
	_marco = Control.new()
	_marco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marco.resized.connect(_acomodar)
	zona_tablero.add_child(_marco)
	tablero = Tablero3D.crear()
	tablero.interactivo = false
	## Pasar jugadas no acerca la camara en cada captura o jaque (al jugar si).
	tablero.acercar_en_jugadas = false
	_marco.add_child(tablero)
	_subtitulo_voz = Estilo.titulo("", 17, Estilo.TEXTO)
	_subtitulo_voz.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitulo_voz.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitulo_voz.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitulo_voz.custom_minimum_size.y = 76
	_subtitulo_voz.hide()
	zona_tablero.add_child(_subtitulo_voz)
	Voz.revision.subtitulo.connect(func(texto: String) -> void:
		_subtitulo_voz.text = texto
		_subtitulo_voz.visible = not texto.is_empty())
	Ajustes.cambiado.connect(_al_cambiar_ajuste)
	var lateral: PanelContainer = PanelContainer.new()
	lateral.custom_minimum_size.x = 440
	lateral.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PANEL, 0, Color.TRANSPARENT, 20))
	fila.add_child(lateral)
	var columna: VBoxContainer = VBoxContainer.new()
	columna.add_theme_constant_override("separation", 10)
	lateral.add_child(columna)
	var cabecera: HBoxContainer = HBoxContainer.new()
	columna.add_child(cabecera)
	var titulo: Label = Estilo.titulo(tr("REVISION"), 30, Estilo.ORO)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(titulo)
	# La revision tambien se puede mirar en 3D (es el mismo ajuste que en la partida).
	_boton_vista = Estilo.boton(_texto_vista(), func() -> void: Ajustes.poner("vista_3d", not bool(Ajustes.leer("vista_3d"))))
	_boton_vista.tooltip_text = tr("VISTA_AYUDA")
	cabecera.add_child(_boton_vista)
	_apertura = Label.new()
	_apertura.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	_apertura.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var apertura: Dictionary = Aperturas.de_partida(partida)
	_apertura.text = "%s  ·  %s" % [str(apertura["eco"]), Aperturas.nombre_visible(str(apertura["nombre"]))] if not apertura.is_empty() else ""
	_apertura.visible = not apertura.is_empty()
	columna.add_child(_apertura)
	_barra = ProgressBar.new()
	_barra.custom_minimum_size.y = 18
	columna.add_child(_barra)
	_precision = Label.new()
	_precision.add_theme_font_size_override("font_size", 19)
	columna.add_child(_precision)
	_grafica = Control.new()
	## La grafica cede alto en ventanas bajas (en 1280 x 720 la lista de jugadas quedaba en un renglon cortado).
	_grafica.custom_minimum_size.y = 130
	resized.connect(_ajustar_grafica)
	_ajustar_grafica.call_deferred()
	_grafica.draw.connect(_dibujar_grafica)
	_grafica.gui_input.connect(_al_tocar_grafica)
	columna.add_child(_grafica)
	_lista = ItemList.new()
	_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista.max_columns = 2
	_lista.same_column_width = true
	_lista.fixed_column_width = 180
	_lista.add_theme_stylebox_override("panel", Estilo.caja(Color(0, 0, 0, 0.18), 8))
	_lista.add_theme_color_override("font_color", Estilo.TEXTO)
	for nombre: String in ["selected", "selected_focus", "cursor", "cursor_unfocused"]:
		_lista.add_theme_stylebox_override(nombre, Estilo.caja(Color(Estilo.ORO, 0.16), 4, Color(Estilo.ORO, 0.5), 2))
	_lista.add_theme_stylebox_override("hovered", Estilo.caja(Color(1, 1, 1, 0.04), 4, Color.TRANSPARENT, 2))
	_lista.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_lista.item_selected.connect(func(i: int) -> void: _mostrar(i))
	_lista.custom_minimum_size.y = 72
	columna.add_child(_lista)
	_detalle = RichTextLabel.new()
	_detalle.bbcode_enabled = true
	## Crece con la ventana y, si el texto no cabe (ventanas bajas), se desplaza: nunca empuja el tablero fuera.
	_detalle.fit_content = false
	_detalle.scroll_active = true
	_detalle.custom_minimum_size.y = 96
	_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detalle.size_flags_stretch_ratio = 0.7
	columna.add_child(_detalle)
	# Preguntarle al entrenador por la jugada que se mira: aparece tras el "¿por que?" y solo si hay redactor.
	_pregunta = LineEdit.new()
	_pregunta.placeholder_text = tr("ENT_PREGUNTA")
	_pregunta.max_length = 200
	_pregunta.visible = false
	_pregunta.text_submitted.connect(preguntar)
	columna.add_child(_pregunta)
	_redactor = Redactor.new()
	add_child(_redactor)
	_redactor.listo.connect(_al_redactar)
	Voz.revision.respaldo_local.connect(_avisar_respaldo)
	Voz.revision.inicio.connect(func(origen: String, _ms: int) -> void:
		if origen != "local":
			_voz_aviso.hide())
	_voz_aviso = Estilo.titulo(tr("REV_VOZ_LOCAL"), 14, Estilo.TEXTO_SUAVE)
	_voz_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_voz_aviso.hide()
	columna.add_child(_voz_aviso)
	_temporizador = Timer.new()
	_temporizador.one_shot = true
	_temporizador.timeout.connect(_agotada_redaccion)
	add_child(_temporizador)
	_reproduccion = Timer.new()
	_reproduccion.wait_time = 5.0
	_reproduccion.timeout.connect(_avanzar_reproduccion)
	add_child(_reproduccion)
	_nota_errores = Label.new()
	_nota_errores.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	_nota_errores.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_nota_errores.visible = false
	columna.add_child(_nota_errores)
	# Si no se sabe con que color jugo la persona (partida importada), ella elige de quien guardar los errores.
	_fila_errores = HBoxContainer.new()
	_fila_errores.add_theme_constant_override("separation", 8)
	_fila_errores.visible = false
	columna.add_child(_fila_errores)
	for color: int in 2:
		var guardar: Button = Estilo.boton(tr("REV_ERRORES_BLANCAS") if color == 0 else tr("REV_ERRORES_NEGRAS"),
			func() -> void: guardar_errores(color))
		guardar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_fila_errores.add_child(guardar)
	_boton_rejugar = Estilo.boton(tr("REV_REJUGAR"), func() -> void:
		var config: Dictionary = config_para_rejugar()
		if not config.is_empty():
			rejugar.emit(config))
	_boton_momento = Estilo.boton(tr("REV_MOMENTO_NINGUNO"), siguiente_momento)
	_boton_momento.disabled = true
	_boton_momento.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boton_tarjeta = Estilo.boton(tr("TAR_BOTON"), abrir_tarjeta)
	_boton_tarjeta.disabled = true
	var fila_momento: HBoxContainer = HBoxContainer.new()
	fila_momento.add_theme_constant_override("separation", 8)
	fila_momento.add_child(_boton_momento)
	fila_momento.add_child(_boton_tarjeta)
	columna.add_child(fila_momento)
	columna.add_child(_boton_rejugar)
	var opciones: HBoxContainer = HBoxContainer.new()
	columna.add_child(opciones)
	var auto: CheckButton = CheckButton.new()
	auto.text = tr("REV_AUTO")
	auto.button_pressed = _automatica()
	auto.toggled.connect(func(activa: bool) -> void:
		explicacion_forzada = false
		Ajustes.poner("revision_automatica", activa)
		_cancelar_explicacion()
		if activa:
			por_que())
	opciones.add_child(auto)
	var silencio: CheckButton = CheckButton.new()
	silencio.text = tr("REV_SILENCIAR")
	silencio.button_pressed = bool(Ajustes.leer("revision_silenciada"))
	silencio.toggled.connect(func(activo: bool) -> void:
		Ajustes.poner("revision_silenciada", activo)
		if activo:
			_voz_pendiente = false
			Voz.revision.callar(true, true)
			_subtitulo_voz.hide()
		elif _automatica():
			por_que())
	opciones.add_child(silencio)
	var botones: HBoxContainer = HBoxContainer.new()
	botones.add_theme_constant_override("separation", 8)
	columna.add_child(botones)
	_boton_reproducir = Estilo.boton(tr("REV_REPRODUCIR"), _alternar_reproduccion)
	_boton_reproducir.disabled = true
	for boton: Button in [Estilo.boton(tr("REV_ANTERIOR"), func() -> void: _mostrar(_actual - 1)),
			Estilo.boton(tr("REV_SIGUIENTE"), func() -> void: _mostrar(_actual + 1)), Estilo.boton(tr("PZ_POR_QUE"), por_que),
			_boton_reproducir, Estilo.boton(tr(salida_clave), func() -> void: salir.emit())]:
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		botones.add_child(boton)
	# Con mando hace falta un boton enfocado desde donde moverse con la cruceta: el de avanzar, o el de salir cuando la
	# revision es un paso de la guia. Con raton no se enfoca nada (no se ve un boton marcado sin motivo) y con teclado
	# tampoco: ahi las flechas izquierda y derecha pasan jugadas, y con un boton enfocado moverian el foco.
	_boton_de_partida = botones.get_child(botones.get_child_count() - 1 if salida_clave != "MENU" else 1)
	if Tablero.con_mando:
		Estilo.enfocar(_boton_de_partida)
	tablero.orientacion = 0
	tablero.calma = CALMA
	tablero.poner(partida.posicion_inicial())
	_analizador.progreso.connect(func(hecho: int, total: int) -> void: _barra.value = 100.0 * hecho / total)
	_analizador.terminado.connect(_al_terminar)
	_analizador.fallo.connect(func() -> void:
		_precision.text = tr("ANALISIS_CORTADO")
		_barra.visible = false)
	_precision.text = tr("ANALIZANDO")
	if motor != null and motor.vivo() and not partida.jugadas.is_empty():
		motor.opcion("UCI_LimitStrength", false)
		_analizador.letras_de_guion = Estilo.letras()
		_analizador.iniciar(partida, motor)
	else:
		_precision.text = tr("SIN_MOTOR")
	_acomodar()


func _exit_tree() -> void:
	esperar_guardados()
	_analizador.cancelar()
	if is_instance_valid(Voz) and is_instance_valid(Voz.revision):
		Voz.revision.callar(true, true)


func _process(_delta: float) -> void:
	_analizador.procesar()
	if _explicacion_inicial_pendiente:
		_explicacion_inicial_pendiente = false
		por_que()
		return
	if _voz_pendiente and _voz_hasta != 0 and Time.get_ticks_msec() >= _voz_hasta:
		_agotada_redaccion()
	if not _pasos.is_empty():
		_pasos.pop_front().call()
		return
	if not _indices_precarga.is_empty() and _puede_hablar():
		var i: int = _indices_precarga.pop_front()
		_frases_precarga.append(str(_guion_de(i)["texto"]))
		Voz.revision.preparar(_frases_precarga)


## Las flechas izquierda y derecha del teclado pasan jugadas siempre, tambien con un boton enfocado (por haber usado
## antes el mando o el tabulador): si no, el boton se quedaba la flecha para mover el foco y la jugada no cambiaba.
## En un campo de texto, una lista o un deslizador las flechas siguen siendo suyas.
func _input(evento: InputEvent) -> void:
	if not (evento is InputEventKey and evento.is_pressed()) or _capa_tarjeta != null:
		return
	var paso: int = -1 if evento.is_action("ui_left") else (1 if evento.is_action("ui_right") else 0)
	var dueno: Control = get_viewport().gui_get_focus_owner()
	if paso == 0 or not (dueno is Button) or dueno is OptionButton or not is_ancestor_of(dueno):
		return
	var antes: int = _actual
	_mostrar(_actual + paso)
	# Si no habia mas jugadas hacia ese lado no cambia nada: el boton conserva el foco (Intro lo sigue activando).
	if _actual != antes:
		dueno.release_focus()
	get_viewport().set_input_as_handled()


func _unhandled_input(evento: InputEvent) -> void:
	if _capa_tarjeta != null:
		if evento.is_action_pressed("ui_cancel"):
			cerrar_tarjeta()
		return
	if evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		salir.emit()
		return
	# Si nada tiene el foco (se venia jugando con raton), el primer toque de la cruceta del mando lo pone en los botones:
	# sin eso, con mando no se llegaba a ninguno. Las flechas del teclado no: siguen pasando jugadas.
	var cruceta: bool = evento is InputEventJoypadButton and evento.is_pressed() and (evento as InputEventJoypadButton).button_index in [
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
	if cruceta and get_viewport().gui_get_focus_owner() == null and _boton_de_partida != null:
		_boton_de_partida.grab_focus()
		get_viewport().set_input_as_handled()
		return
	# Con el mando, los gatillos de arriba (L1 y R1) pasan las jugadas: la cruceta se queda para moverse por los botones.
	var gatillo: int = (evento as InputEventJoypadButton).button_index if evento is InputEventJoypadButton and evento.is_pressed() else -1
	if evento.is_action_pressed("ui_left") or gatillo == JOY_BUTTON_LEFT_SHOULDER:
		_mostrar(_actual - 1)
		get_viewport().set_input_as_handled()
	elif evento.is_action_pressed("ui_right") or gatillo == JOY_BUTTON_RIGHT_SHOULDER:
		_mostrar(_actual + 1)
		get_viewport().set_input_as_handled()


func _texto_vista() -> String:
	return tr("VISTA_2D") if bool(Ajustes.leer("vista_3d")) else tr("VISTA_3D")


func _al_cambiar_ajuste(clave: String) -> void:
	if clave == "vista_3d":
		_boton_vista.text = _texto_vista()
		_cambiar_de_vista()
	elif clave in ["calidad_3d", "camara_3d", "tablero", "coordenadas"]:
		tablero.aplicar_ajustes()


## Si una pieza esta a medio viaje (ahora las jugadas se animan), el cambio de vista espera a que llegue: el tablero
## no se puede reemplazar a medias y, sin esperar, el boton quedaria diciendo una vista y mostrando la otra.
func _cambiar_de_vista() -> void:
	while is_inside_tree() and tablero.ocupado_del_todo():
		await get_tree().process_frame
	if is_inside_tree() and Tablero3D.es_3d(tablero) != bool(Ajustes.leer("vista_3d")):
		tablero = Tablero3D.reemplazar(tablero, bool(Ajustes.leer("vista_3d")))
		_acomodar()


## Lleva el tablero a la posicion "p" (la de despues de la jugada _actual) viniendo de la jugada "antes". Un paso
## adelante o atras se anima; un salto, o un paso que llega con la pieza anterior todavia en viaje (tecla sostenida,
## toques seguidos), corta lo que hubiera y pone la posicion de golpe: nunca se hace cola de animaciones.
## Vale igual para botones, teclado, mando y clic en la lista o la grafica: lo que decide es la distancia (el pedido de
## la 0.7.2 nombra el clic en la lista entre lo que se anima); elegir ahi la jugada de al lado tambien viaja.
func _llevar_tablero(antes: int, p: Posicion, ultima: int) -> void:
	var paso: int = _actual - antes
	var quieto: bool = is_inside_tree() and tablero.posicion != null and not tablero.ocupado_del_todo()
	if quieto and paso == 1 and tablero.posicion.es_legal(ultima) and _misma(tablero.posicion, p, ultima):
		tablero.animar(ultima)
	elif quieto and paso == -1 and tablero.posicion.clave() == _posicion_despues(antes).clave():
		tablero.desandar(partida.jugadas[antes], p, ultima)
	else:
		tablero.poner(p, ultima)


## ¿Hacer "j" en "desde" lleva a "hasta"? (El tablero puede no estar donde la revision cree: recien abierto, o tras
## cambiar de vista.)
func _misma(desde: Posicion, hasta: Posicion, j: int) -> bool:
	var prueba: Posicion = desde.copia()
	prueba.hacer(j)
	return prueba.clave() == hasta.clave()


## Puede quedar pendiente al salir de revision. El metodo diferido se descarta si se libera la pantalla.
func _ajustar_grafica() -> void:
	if is_inside_tree():
		var alto: float = size.y if size.y > 0.0 else get_viewport_rect().size.y
		_grafica.custom_minimum_size.y = clampf(alto * 0.13, 70.0, 130.0)


func _acomodar() -> void:
	var disponible: Vector2 = Tablero.hueco_de(_marco, size)
	var lado: float = maxf(240.0, floorf(minf(disponible.x, disponible.y) * 0.86 / 8.0) * 8.0)
	## cambiar_lado encuadra la camara con el recorte visible en ese instante.
	## Centrar despues dejaba el primer cuadro con la posicion del marco vacio.
	tablero.position = ((disponible - Vector2.ONE * lado) * 0.5).floor()
	tablero.cambiar_lado(lado)


func _al_terminar(informe: Dictionary) -> void:
	_informe = informe
	_barra.visible = false
	var precision: PackedFloat64Array = informe["precision"]
	_precision.text = tr("PRECISION") % [precision[0], precision[1]]
	_lista.clear()
	var jugadas: Array = informe["jugadas"]
	for i: int in jugadas.size():
		var dato: Dictionary = jugadas[i]
		var numero: String = ("%d. " % (i / 2 + 1)) if int(dato["color"]) == 0 else "    "
		_lista.add_item("%s%s  %s" % [numero, Estilo.san_visible(str(dato["san"])), tr("CLASE_" + Medida.CLAVES[int(dato["clase"])])])
		_lista.set_item_custom_fg_color(i, Estilo.COLOR_CLASE[int(dato["clase"])])
	_momentos = Momentos.de_informe(informe)
	_claves_precarga = _momentos.duplicate()
	_boton_momento.disabled = _momentos.is_empty()
	esperar_guardados()
	## La lista y el tablero ya ocupan el cuadro de entrega del análisis. La explicación, la tarjeta y
	## los errores se preparan en cuadros separados para que el tablero siga respondiendo.
	_pasos.append(_crear_tarjeta)
	_boton_reproducir.disabled = jugadas.is_empty()
	_grafica.queue_redraw()
	_mostrar(_actual if _actual >= 0 else (0 if explicacion_forzada else jugadas.size() - 1), false)
	_explicacion_inicial_pendiente = _actual >= 0 and _automatica()
	var color_jugador: int = Errores.color_del_jugador(partida)
	if color_jugador >= 0:
		_pasos.append(func() -> void: guardar_errores(color_jugador))
	else:
		_fila_errores.visible = true
	analisis_listo.emit(informe)


## La tarjeta de la partida queda en el album en cuanto hay analisis.
func _crear_tarjeta() -> void:
	var apertura: Dictionary = Aperturas.de_partida(partida)
	if not apertura.is_empty():
		apertura = {"eco": str(apertura["eco"]), "nombre": Aperturas.nombre_visible(str(apertura["nombre"]))}
	var sans: PackedStringArray = PackedStringArray()
	for san: String in partida.sans:
		sans.append(Estilo.san_visible(san))
	_tarjeta = Tarjeta.crear(partida, _informe, _momentos, apertura, sans)
	## Escribir el album (leerlo entero y reescribirlo) costaba unos 8 ms: va a un hilo con su propia copia.
	var copia: Dictionary = _tarjeta.duplicate(true)
	_tarea_album = WorkerThreadPool.add_task(func() -> void: Album.guardar(copia))
	_boton_tarjeta.disabled = false


## Termina lo que quedo pendiente tras el analisis (pasos por cuadro y escrituras en hilos).
func esperar_guardados() -> void:
	while not _pasos.is_empty():
		_pasos.pop_front().call()
	if _tarea_album != -1:
		WorkerThreadPool.wait_for_task_completion(_tarea_album)
		_tarea_album = -1
	_esperar_progreso()


func _esperar_progreso() -> void:
	if _tarea_progreso != -1:
		WorkerThreadPool.wait_for_task_completion(_tarea_progreso)
		_tarea_progreso = -1


## Pasa a "Tus errores" las jugadas flojas de ese color, para practicarlas despues como ejercicios.
func guardar_errores(color: int) -> int:
	if _informe.is_empty():
		return 0
	var nuevos: int = 0
	var hoy: int = Repaso.hoy()
	for error: Dictionary in Errores.de_informe(partida, _informe, color):
		if Progreso.agregar_error(error, hoy):
			nuevos += 1
	if nuevos > 0:
		## La escritura (con su relectura de comprobacion) va a un hilo con una copia de los datos.
		_esperar_progreso()
		var copia: Dictionary = Progreso.datos().duplicate(true)
		var ruta: String = Progreso.ruta
		_tarea_progreso = WorkerThreadPool.add_task(func() -> void: Guardado.escribir_json(ruta, copia))
	_nota_errores.text = tr("REV_ERRORES_GUARDADOS") % nuevos
	_nota_errores.visible = nuevos > 0 or _fila_errores.visible
	return nuevos


## La tarjeta de esta partida ({} mientras no haya analisis).
func tarjeta() -> Dictionary:
	return _tarjeta


## Abre la tarjeta encima de la revision, con la cronica del narrador y los botones para exportar.
func abrir_tarjeta() -> void:
	if _tarjeta.is_empty() or _capa_tarjeta != null:
		return
	_capa_tarjeta = Control.new()
	_capa_tarjeta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Las piezas del tablero de la revision se dibujan por encima de la interfaz: la capa va mas arriba todavia.
	_capa_tarjeta.z_index = 100
	add_child(_capa_tarjeta)
	var velo: ColorRect = ColorRect.new()
	velo.color = Color(0, 0, 0, 0.78)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_capa_tarjeta.add_child(velo)
	var centro: CenterContainer = CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_capa_tarjeta.add_child(centro)
	var columna: VBoxContainer = VBoxContainer.new()
	columna.add_theme_constant_override("separation", 14)
	centro.add_child(columna)
	# La tarjeta tiene tamano fijo; si la ventana es chica se encoge entera.
	var escala: float = clampf(minf((size.x - 80.0) / TarjetaVista.TAMANO.x, (size.y - 250.0) / TarjetaVista.TAMANO.y), 0.45, 1.0)
	var hueco: Control = Control.new()
	hueco.custom_minimum_size = TarjetaVista.TAMANO * escala
	columna.add_child(hueco)
	var vista: TarjetaVista = TarjetaVista.new()
	vista.scale = Vector2(escala, escala)
	vista.mostrar(_tarjeta)
	hueco.add_child(vista)
	var cronica: Label = Label.new()
	cronica.text = str(_tarjeta.get("cronica", ""))
	cronica.add_theme_font_override("font", Estilo.serif())
	cronica.add_theme_font_size_override("font_size", 19)
	cronica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cronica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cronica.custom_minimum_size.x = hueco.custom_minimum_size.x
	cronica.visible = not cronica.text.is_empty() and Hablar.texto("narrador")
	columna.add_child(cronica)
	if cronica.visible:
		Hablar.decir("narrador", cronica.text)
	var botones: HBoxContainer = HBoxContainer.new()
	botones.add_theme_constant_override("separation", 10)
	botones.alignment = BoxContainer.ALIGNMENT_CENTER
	columna.add_child(botones)
	var imagen: Button = Estilo.boton_principal(tr("TAR_GUARDAR_IMAGEN"), func() -> void: exportar_imagen())
	var gif: Button = Estilo.boton(tr("TAR_EXPORTAR_GIF"), func() -> void: exportar_gif())
	gif.disabled = Tarjeta.mejor_momento(partida, _informe, _momentos) < 0
	_botones_exportar = [imagen, gif]
	var cerrar: Button = Estilo.boton(tr("TAR_CERRAR"), cerrar_tarjeta)
	for boton: Button in [imagen, gif, Estilo.boton(tr("TAR_ABRIR_CARPETA"), func() -> void:
			DirAccess.make_dir_recursive_absolute(Exportar.carpeta())
			OS.shell_open(Exportar.carpeta())), cerrar]:
		botones.add_child(boton)
	_estado_tarjeta = Label.new()
	_estado_tarjeta.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	_estado_tarjeta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_estado_tarjeta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado_tarjeta.custom_minimum_size = Vector2(hueco.custom_minimum_size.x, 26)
	_estado_tarjeta.text = tr("TAR_EN_ALBUM")
	columna.add_child(_estado_tarjeta)
	Estilo.enfocar(cerrar)


func cerrar_tarjeta() -> void:
	if _capa_tarjeta == null:
		return
	# Si se estaba grabando, el grabador se borra con la capa y la grabacion se corta sola.
	_capa_tarjeta.queue_free()
	_capa_tarjeta = null
	_estado_tarjeta = null
	_grabador = null
	_botones_exportar = []
	_exportando = false


func _ocupar(ocupado: bool) -> void:
	_exportando = ocupado
	for boton: Button in _botones_exportar:
		boton.disabled = ocupado
	if not ocupado and _botones_exportar.size() > 1:
		_botones_exportar[1].disabled = Tarjeta.mejor_momento(partida, _informe, _momentos) < 0


## Guarda la tarjeta como imagen PNG. Devuelve la ruta, o "" si no se pudo.
func exportar_imagen() -> String:
	if _capa_tarjeta == null or _exportando:
		return ""
	var capa: Control = _capa_tarjeta
	_ocupar(true)
	var imagen: Image = await Exportar.foto_de_tarjeta(capa, _tarjeta)
	if capa != _capa_tarjeta or not is_instance_valid(capa):
		return ""
	var ruta: String = ""
	if imagen != null:
		ruta = Exportar.guardar(imagen.save_png_to_buffer(), Tarjeta.nombre_de_archivo(_tarjeta) + ".png")
	_estado_tarjeta.text = tr("TAR_GUARDADO_EN") % ruta if not ruta.is_empty() else tr("TAR_NO_SE_PUDO")
	_ocupar(false)
	return ruta


## Graba el mejor momento de la partida como GIF animado. Devuelve la ruta, o "" si no se pudo.
func exportar_gif() -> String:
	var indice: int = Tarjeta.mejor_momento(partida, _informe, _momentos)
	if _capa_tarjeta == null or _exportando or indice < 0:
		return ""
	var capa: Control = _capa_tarjeta
	var estado: Label = _estado_tarjeta
	_ocupar(true)
	estado.text = tr("TAR_GRABANDO")
	_grabador = Grabador.new()
	capa.add_child(_grabador)
	_grabador.avance.connect(func(fraccion: float) -> void: estado.text = tr("TAR_PREPARANDO_GIF") % roundi(fraccion * 100.0))
	var dato: Dictionary = (_informe["jugadas"] as Array)[indice]
	var clase: int = int(dato["clase"])
	var pie: String = "%s %s  —  %s" % [Narrador.numero_de(partida, indice), Estilo.san_visible(str(dato["san"])),
		tr("CLASE_" + Medida.CLAVES[clase])]
	var titulo: String = "%s — %s" % [str(_tarjeta.get("blancas", "")), str(_tarjeta.get("negras", ""))]
	var datos: PackedByteArray = await _grabador.grabar(partida, indice, titulo, pie, Estilo.COLOR_CLASE[clase])
	if capa != _capa_tarjeta or not is_instance_valid(capa):
		return ""
	_grabador.queue_free()
	_grabador = null
	var ruta: String = Exportar.guardar(datos, Tarjeta.nombre_de_archivo(_tarjeta) + ".gif")
	estado.text = tr("TAR_GUARDADO_EN") % ruta if not ruta.is_empty() else tr("TAR_NO_SE_PUDO")
	_ocupar(false)
	return ruta


## Salta al siguiente momento clave (donde mas cambio la partida) y lo explica.
func siguiente_momento() -> void:
	var i: int = Momentos.siguiente(_momentos, _actual)
	if i < 0:
		return
	_mostrar(i)
	if not _automatica():
		por_que()


## La partida que se abriria al rejugar: contra el bot, sin reloj, con el bando al que le toca mover.
## {} si en esa posicion ya no hay nada que jugar.
func config_para_rejugar() -> Dictionary:
	var p: Posicion = partida.posicion_inicial()
	for n: int in _actual + 1:
		p.hacer(partida.jugadas[n])
	if p.legales().is_empty():
		return {}
	var config: Dictionary = {"modo": "bot", "nivel": 5, "color": p.turno, "ritmo": "sin", "fen": p.fen()}
	# Una partida de Chess960 se rejuega como Chess960 (la posicion 518 no se distingue por su FEN).
	if partida.posicion.ajedrez960:
		config["es_960"] = true
	return config


## Explica con palabras la jugada que se esta mirando. Sale solo de hechos del analisis.
func por_que() -> void:
	if _actual < 0 or _informe.is_empty():
		return
	_cancelar_explicacion()
	_solicitado_en = Time.get_ticks_msec()
	var guion: Dictionary = _guion_de(_actual)
	_explicacion = str(guion["texto"])
	_hechos_porque = guion["hechos"]
	if _explicacion.is_empty():
		return
	_pintar_explicacion(_explicacion)
	var con_voz: bool = _puede_hablar()
	_voz_pendiente = con_voz
	if _voz_pendiente and Voz.revision.tiene_audio(_explicacion):
		_decir(_explicacion)
	if Redactor.disponible() and not _hechos_porque.is_empty():
		_pregunta.visible = true
		if not con_voz or _voz_pendiente:
			_espera_redactor = true
			_redaccion_hasta = _solicitado_en + ESPERA_REDACCION_MS
			## Con voz, elegimos antes para dejar margen al servicio de audio. El subtítulo sigue esa misma elección.
			_voz_hasta = _solicitado_en + ESPERA_VOZ_MS if con_voz else 0
			_temporizador.start(ESPERA_REDACCION_MS / 1000.0)
			_redactor.pedir(_hechos_porque, _explicacion)
	else:
		_decir(_explicacion)
	if _puede_hablar():
		_programar_precarga()


func _guion_de(i: int) -> Dictionary:
	if not _guion.has(i):
		var jugadas: Array = _informe["jugadas"]
		var jugada: Dictionary = jugadas[i]
		var floja: bool = int(jugada["clase"]) >= Medida.Clase.IMPRECISION
		if jugada.has("hechos"):
			_guion[i] = Errores.guion_de_hechos(jugada["hechos"], floja)
		else:
			_guion[i] = Errores.guion(_posicion_despues(i - 1), jugadas, i, floja, Estilo.letras())
	return _guion[i]


## Se prepara una posicion por cuadro, con las dos vecinas primero.
func _programar_precarga() -> void:
	var indices: Array[int] = [_actual + 1, _actual - 1]
	for i: int in _claves_precarga:
		indices.append(i)
	for i: int in indices:
		if i >= 0 and i < partida.jugadas.size() and i != _actual and i not in _indices_precarga:
			_indices_precarga.append(i)


func _puede_hablar() -> bool:
	return Hablar.voz("por_que") and not bool(Ajustes.leer("revision_silenciada"))


func _automatica() -> bool:
	return explicacion_forzada or bool(Ajustes.leer("revision_automatica"))


func _cancelar_explicacion() -> void:
	_explicacion_inicial_pendiente = false
	_indices_precarga.clear()
	_frases_precarga.clear()
	_temporizador.stop()
	_espera_redactor = false
	_voz_pendiente = false
	_voz_hasta = 0
	_redactor.cancelar()
	## Lo que aun no empezo a precargarse se olvida: si no, la plantilla de esta jugada podria sintetizarse a la vez
	## que su redaccion y se pagarian dos audios.
	Voz.revision.preparar([] as Array[String])
	Voz.revision.aplazar()


func _decir(texto: String) -> void:
	if _voz_pendiente and _puede_hablar():
		Voz.revision.narrar(texto, _solicitado_en)
	_voz_pendiente = false


func _agotada_redaccion() -> void:
	_espera_redactor = false
	_temporizador.stop()
	_redactor.cancelar()
	_decir(_explicacion)


func _avisar_respaldo(disponible: bool) -> void:
	_voz_aviso.text = tr("REV_VOZ_LOCAL" if disponible else "REV_VOZ_TEXTO")
	_voz_aviso.show()


func _alternar_reproduccion() -> void:
	if not _reproduccion.is_stopped():
		_pausar_reproduccion()
		return
	if _actual >= partida.jugadas.size() - 1:
		_mostrar(0)
	_boton_reproducir.text = tr("REV_PAUSAR")
	_reproduccion.start()


func _pausar_reproduccion() -> void:
	_reproduccion.stop()
	_boton_reproducir.text = tr("REV_REPRODUCIR")


func _avanzar_reproduccion() -> void:
	if _actual >= partida.jugadas.size() - 1:
		_pausar_reproduccion()
	else:
		_mostrar(_actual + 1)


## Pregunta libre sobre la jugada que se mira. El redactor responde solo con los hechos de esa jugada.
func preguntar(texto: String) -> void:
	var limpio: String = texto.strip_edges()
	if limpio.is_empty() or _explicacion.is_empty() or _hechos_porque.is_empty() or not Redactor.disponible():
		return
	_pregunta.clear()
	_cancelar_explicacion()
	_solicitado_en = Time.get_ticks_msec()
	_voz_pendiente = _puede_hablar()
	_pintar_explicacion(tr("ENT_PENSANDO"))
	_espera_redactor = true
	_redaccion_hasta = 0
	_redactor.pedir(_hechos_porque, _explicacion, limpio)


func _al_redactar(texto: String, _pedido: int) -> void:
	if not _espera_redactor:
		return
	var ahora: int = Time.get_ticks_msec()
	if (_redaccion_hasta != 0 and ahora >= _redaccion_hasta) or (_voz_hasta != 0 and ahora >= _voz_hasta):
		_agotada_redaccion()
		return
	_espera_redactor = false
	_temporizador.stop()
	_pintar_explicacion(texto)
	_decir(texto)


func _pintar_explicacion(texto: String) -> void:
	_detalle.text = "%s\n[color=#%s]%s[/color]" % [_base_detalle, Estilo.TEXTO.to_html(false), texto]


## Muestra el tablero despues de la media jugada i (-1 = posicion inicial).
func _posicion_despues(i: int) -> Posicion:
	var inicio: int = (i + 1) / 8 * 8
	while inicio > 0 and not _posiciones.has(inicio):
		inicio -= 8
	var p: Posicion = (_posiciones[inicio] as Posicion).copia() if inicio > 0 else partida.posicion_inicial()
	for n: int in range(inicio, i + 1):
		p.hacer(partida.jugadas[n])
		if (n + 1) % 8 == 0 and not _posiciones.has(n + 1):
			_posiciones[n + 1] = p.copia()
	return p


func _mostrar(i: int, explicar: bool = true) -> void:
	var antes: int = _actual
	_actual = clampi(i, -1, partida.jugadas.size() - 1)
	var p: Posicion = _posicion_despues(_actual)
	_llevar_tablero(antes, p, partida.jugadas[_actual] if _actual >= 0 else 0)
	_boton_rejugar.disabled = p.legales().is_empty()
	if not _momentos.is_empty():
		var puesto: int = _momentos.find(_actual)
		_boton_momento.text = tr("REV_MOMENTO") % [puesto + 1, _momentos.size()] if puesto >= 0 else tr("REV_MOMENTOS") % _momentos.size()
	else:
		_boton_momento.text = tr("REV_MOMENTO_NINGUNO")
	_grafica.queue_redraw()
	# Al cambiar de jugada, la explicacion y la pregunta de la anterior ya no valen.
	_cancelar_explicacion()
	_explicacion = ""
	_hechos_porque = []
	_base_detalle = ""
	if _pregunta != null:
		_pregunta.visible = false
	if _actual < 0 or _informe.is_empty():
		_detalle.text = ""
		return
	_lista.select(_actual)
	_lista.ensure_current_is_visible()
	var dato: Dictionary = (_informe["jugadas"] as Array)[_actual]
	var clase: int = int(dato["clase"])
	var texto: String = "[b][color=#%s]%s — %s[/color][/b]\n" % [Estilo.COLOR_CLASE[clase].to_html(false),
		Estilo.san_visible(str(dato["san"])), tr("CLASE_" + Medida.CLAVES[clase])]
	texto += tr("DETALLE_GANAR") % [float(dato["ganar_antes"]), float(dato["ganar_despues"])]
	if clase >= Medida.Clase.IMPRECISION and not str(dato["mejor_san"]).is_empty():
		texto += "\n" + tr("ERA_MEJOR") % Estilo.san_visible(str(dato["mejor_san"]))
	if Hablar.texto("narrador"):
		var comentario: String = Narrador.de_jugada(dato, _actual, Estilo.san_visible(str(dato["san"])))
		if not comentario.is_empty():
			texto += "\n[color=#%s]%s[/color]" % [Estilo.ORO.to_html(false), comentario]
	_base_detalle = texto
	_detalle.text = texto
	if explicar and _automatica():
		por_que()


func _dibujar_grafica() -> void:
	var area: Vector2 = _grafica.size
	_grafica.draw_rect(Rect2(Vector2.ZERO, area), Color("3a332c"))
	if _informe.is_empty():
		return
	var curva: PackedFloat64Array = _informe["curva_blancas"]
	if curva.size() < 2:
		return
	# Zona blanca desde abajo: cuanto mas alta, mejor van las blancas.
	var puntos: PackedVector2Array = PackedVector2Array([Vector2(0, area.y)])
	for i: int in curva.size():
		puntos.append(Vector2(area.x * i / (curva.size() - 1), area.y * (1.0 - curva[i] / 100.0)))
	puntos.append(Vector2(area.x, area.y))
	_grafica.draw_colored_polygon(puntos, Color("e9e1d0"))
	_grafica.draw_line(Vector2(0, area.y * 0.5), Vector2(area.x, area.y * 0.5), Color(Estilo.ORO, 0.6), 1.0)
	var jugadas: Array = _informe["jugadas"]
	for i: int in jugadas.size():
		var clase: int = int((jugadas[i] as Dictionary)["clase"])
		if clase >= Medida.Clase.ERROR:
			_grafica.draw_circle(puntos[i + 2], 4.0, Estilo.COLOR_CLASE[clase])
	# Los momentos clave llevan un anillo dorado.
	for i: int in _momentos:
		if i + 2 < puntos.size():
			_grafica.draw_arc(puntos[i + 2], 7.0, 0.0, TAU, 20, Estilo.ORO, 2.0, true)
	if _actual >= 0:
		var x: float = area.x * (_actual + 1) / (curva.size() - 1)
		_grafica.draw_line(Vector2(x, 0), Vector2(x, area.y), Estilo.ROJO, 2.0)


func _al_tocar_grafica(evento: InputEvent) -> void:
	if evento is InputEventMouseButton and (evento as InputEventMouseButton).pressed and not _informe.is_empty():
		var fraccion: float = (evento as InputEventMouseButton).position.x / maxf(1.0, _grafica.size.x)
		_mostrar(int(round(fraccion * partida.jugadas.size())) - 1)
