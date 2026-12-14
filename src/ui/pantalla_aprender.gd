class_name PantallaAprender
extends Control
## Portada de "Aprender": de un vistazo la racha, el nivel y los logros, y una tarjeta por cada forma de entrenar.

signal salir
signal abrir(que: String)

var _primero: Button
var _seguir: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hoy: int = Repaso.hoy()
	var margen: MarginContainer = MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado: String in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 36)
	add_child(margen)
	var todo: VBoxContainer = VBoxContainer.new()
	todo.add_theme_constant_override("separation", 18)
	margen.add_child(todo)
	var cabecera: HBoxContainer = HBoxContainer.new()
	cabecera.add_theme_constant_override("separation", 18)
	todo.add_child(cabecera)
	var volver: Button = Estilo.boton("←  " + tr("VOLVER"), func() -> void: salir.emit())
	cabecera.add_child(volver)
	cabecera.add_child(Estilo.titulo(tr("APRENDER"), 36, Estilo.ORO))
	var resumen: Label = Label.new()
	resumen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resumen.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	resumen.add_theme_font_size_override("font_size", 20)
	resumen.text = "%s      %s" % [tr("APR_RACHA") % [Progreso.racha_viva(hoy), Progreso.numero("mejor_racha")],
		tr("APR_NIVEL") % Progreso.numero("nivel")]
	cabecera.add_child(resumen)
	todo.add_child(_panel_ruta(hoy))
	var fila: HBoxContainer = HBoxContainer.new()
	fila.add_theme_constant_override("separation", 22)
	fila.size_flags_vertical = Control.SIZE_EXPAND_FILL
	todo.add_child(fila)
	var rejilla: GridContainer = GridContainer.new()
	rejilla.columns = 2
	rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rejilla.add_theme_constant_override("h_separation", 18)
	rejilla.add_theme_constant_override("v_separation", 18)
	fila.add_child(rejilla)
	var pendientes: int = Progreso.vencidas("ap:", hoy).size()
	_tarjeta(rejilla, "diario", tr("APR_DIARIO_T"), tr("APR_DIARIO_D"),
		tr("APR_DIARIO_HECHO") if Progreso.diario_hecho(hoy) else tr("APR_DIARIO_PENDIENTE"), not Progreso.diario_hecho(hoy))
	_tarjeta(rejilla, "puzzles", tr("APR_PUZZLES_T"), tr("APR_PUZZLES_D"), tr("APR_RESUELTOS") % Progreso.numero("resueltos"), false)
	_tarjeta(rejilla, "aperturas", tr("APR_APERTURAS_T"), tr("APR_APERTURAS_D") % AperturasIdeas.LISTA.size(),
		tr("APR_PARA_HOY") % pendientes if pendientes > 0 else tr("APR_APRENDIDAS") % Progreso.aprendidas("ap:"), pendientes > 0)
	var errores_hoy: int = Progreso.errores_de_hoy(hoy).size()
	_tarjeta(rejilla, "errores", tr("APR_ERRORES_T"), tr("APR_ERRORES_D"), tr("APR_PARA_HOY") % errores_hoy, errores_hoy > 0)
	_tarjeta(rejilla, "lecciones", tr("APR_LECCIONES_T"), tr("APR_LECCIONES_D"),
		tr("APR_DE") % [Progreso.cuantos("lecciones"), Lecciones.LISTA.size()], false)
	_tarjeta(rejilla, "finales", tr("APR_FINALES_T"), tr("APR_FINALES_D"),
		tr("APR_DE") % [Progreso.cuantos("finales"), Finales.LISTA.size()], false)
	fila.add_child(_panel_logros())
	Estilo.enfocar(_seguir if _seguir != null else (_primero if _primero != null else volver))


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		salir.emit()


## La ruta: en que tramo va, cuanto lleva y el paso que sigue, con un boton que lleva directo a el.
func _panel_ruta(hoy: int) -> PanelContainer:
	var estado: Dictionary = Ruta.estado(hoy)
	var tramo: int = int(estado["tramo"])
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PANEL, 10, Color(Estilo.ORO, 0.4), 16))
	var fila: HBoxContainer = HBoxContainer.new()
	fila.add_theme_constant_override("separation", 22)
	panel.add_child(fila)
	var columna: VBoxContainer = VBoxContainer.new()
	columna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna.add_theme_constant_override("separation", 6)
	fila.add_child(columna)
	var cabeza: HBoxContainer = HBoxContainer.new()
	cabeza.add_theme_constant_override("separation", 14)
	columna.add_child(cabeza)
	cabeza.add_child(Estilo.titulo("%s  ·  %s" % [tr("RUTA_T"), Ruta.nombre_tramo(tramo)], 25, Estilo.ORO))
	var nivel: Label = Label.new()
	nivel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nivel.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	nivel.text = tr("RUTA_NIVEL_" + str(estado["de"]).to_upper()) % int(estado["puntos"])
	if tramo < Ruta.TRAMOS.size() - 1:
		nivel.text += "  " + tr("RUTA_SUBE") % [int(Ruta.TRAMOS[tramo]["hasta"]), Ruta.nombre_tramo(tramo + 1)]
	nivel.clip_text = true
	cabeza.add_child(nivel)
	var avance: HBoxContainer = HBoxContainer.new()
	avance.add_theme_constant_override("separation", 12)
	columna.add_child(avance)
	var barra: ProgressBar = ProgressBar.new()
	barra.max_value = int(estado["total"])
	barra.value = int(estado["hechos"])
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(260, 10)
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avance.add_child(barra)
	var cuenta: Label = Label.new()
	cuenta.text = tr("RUTA_AVANCE") % [int(estado["hechos"]), int(estado["total"])]
	cuenta.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	avance.add_child(cuenta)
	# Los pasos en orden: hechos con su marca, el que sigue resaltado.
	var fichas: HFlowContainer = HFlowContainer.new()
	fichas.add_theme_constant_override("h_separation", 8)
	fichas.add_theme_constant_override("v_separation", 6)
	columna.add_child(fichas)
	var siguiente: Dictionary = estado["siguiente"]
	var todos: Array[Dictionary] = []
	todos.append_array(estado["personales"])
	todos.append_array(estado["pasos"])
	for paso: Dictionary in todos:
		var es_siguiente: bool = paso == siguiente
		var ficha: Label = Label.new()
		ficha.text = ("✓ " if bool(paso["hecho"]) else ("▸ " if es_siguiente else "")) + Ruta.nombre(paso)
		if str(paso["tipo"]) == "puzzles" and not bool(paso["hecho"]):
			ficha.text += "  %d/%d" % [int(paso["avance"]), int(paso["meta"])]
		ficha.add_theme_font_size_override("font_size", 15)
		ficha.add_theme_color_override("font_color", Estilo.ORO if es_siguiente else (Estilo.TEXTO_SUAVE if bool(paso["hecho"])
			else Estilo.TEXTO))
		ficha.add_theme_stylebox_override("normal", Estilo.caja(Color(Estilo.ORO, 0.16) if es_siguiente else Color(1, 1, 1, 0.04), 12,
			Color(Estilo.ORO, 0.7) if es_siguiente else Color.TRANSPARENT, 7))
		fichas.add_child(ficha)
	var derecha: VBoxContainer = VBoxContainer.new()
	derecha.alignment = BoxContainer.ALIGNMENT_CENTER
	derecha.add_theme_constant_override("separation", 6)
	derecha.custom_minimum_size.x = 400
	fila.add_child(derecha)
	var rotulo: Label = Label.new()
	rotulo.text = tr("RUTA_COMPLETA") if str(siguiente["tipo"]) == "libre" else tr("RUTA_SIGUE")
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rotulo.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	derecha.add_child(rotulo)
	_seguir = Estilo.boton_principal(Ruta.titulo(siguiente), func() -> void: abrir.emit(Ruta.destino(siguiente)))
	_seguir.name = "SeguirRuta"
	_seguir.custom_minimum_size.y = 52
	_seguir.clip_text = true
	_seguir.add_theme_font_override("font", Estilo.serif())
	_seguir.add_theme_font_size_override("font_size", 21)
	derecha.add_child(_seguir)
	var objetivo: Label = Label.new()
	objetivo.text = Ruta.objetivo(siguiente)
	objetivo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objetivo.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	derecha.add_child(objetivo)
	return panel


func _tarjeta(rejilla: GridContainer, que: String, titulo_tarjeta: String, descripcion: String, estado: String,
		destacada: bool) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PANEL, 10,
		Color(Estilo.ORO, 0.55) if destacada else Color(1, 1, 1, 0.06), 18))
	rejilla.add_child(panel)
	var columna: VBoxContainer = VBoxContainer.new()
	columna.add_theme_constant_override("separation", 6)
	panel.add_child(columna)
	columna.add_child(Estilo.titulo(titulo_tarjeta, 25, Estilo.ORO))
	var texto_descripcion: Label = Label.new()
	texto_descripcion.text = descripcion
	texto_descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto_descripcion.size_flags_vertical = Control.SIZE_EXPAND_FILL
	texto_descripcion.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	columna.add_child(texto_descripcion)
	var pie: HBoxContainer = HBoxContainer.new()
	columna.add_child(pie)
	var texto_estado: Label = Label.new()
	texto_estado.text = estado
	texto_estado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texto_estado.add_theme_color_override("font_color", Estilo.TEXTO if destacada else Estilo.TEXTO_SUAVE)
	pie.add_child(texto_estado)
	var boton: Button = Estilo.boton_principal(tr("APR_ABRIR"), func() -> void: abrir.emit(que)) if destacada \
		else Estilo.boton(tr("APR_ABRIR"), func() -> void: abrir.emit(que))
	boton.custom_minimum_size.x = 120
	boton.tooltip_text = titulo_tarjeta
	pie.add_child(boton)
	if _primero == null or (destacada and not _primero.has_meta("destacada")):
		_primero = boton
		if destacada:
			boton.set_meta("destacada", true)


func _panel_logros() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size.x = 400
	panel.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PANEL, 10, Color(1, 1, 1, 0.06), 18))
	var columna: VBoxContainer = VBoxContainer.new()
	columna.add_theme_constant_override("separation", 10)
	panel.add_child(columna)
	columna.add_child(Estilo.titulo(tr("APR_LOGROS") % [Logros.cuantos_ganados(), Logros.LISTA.size()], 25, Estilo.ORO))
	var rollo: ScrollContainer = ScrollContainer.new()
	rollo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rollo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columna.add_child(rollo)
	var lista: VBoxContainer = VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 10)
	rollo.add_child(lista)
	# Primero los ganados.
	for ganados: bool in [true, false]:
		for logro: Dictionary in Logros.LISTA:
			var clave: String = logro["clave"]
			if Logros.ganado(clave) != ganados:
				continue
			var renglon: VBoxContainer = VBoxContainer.new()
			renglon.add_theme_constant_override("separation", 0)
			lista.add_child(renglon)
			var nombre: Label = Label.new()
			nombre.text = ("★  " if ganados else "☆  ") + TranslationServer.translate("LOGRO_%s_N" % clave.to_upper())
			nombre.add_theme_font_size_override("font_size", 19)
			nombre.add_theme_color_override("font_color", Estilo.ORO if ganados else Estilo.TEXTO_SUAVE)
			renglon.add_child(nombre)
			var como: Label = Label.new()
			como.text = TranslationServer.translate("LOGRO_%s_D" % clave.to_upper())
			if not ganados and Logros.minimo(logro) > 1 and str(logro["mide"]) != "nivel":
				como.text += "  (%d/%d)" % [mini(Logros.medida(str(logro["mide"])), Logros.minimo(logro)), Logros.minimo(logro)]
			como.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			como.add_theme_font_size_override("font_size", 15)
			como.add_theme_color_override("font_color", Color(Estilo.TEXTO_SUAVE, 0.85 if ganados else 0.6))
			renglon.add_child(como)
	return panel
