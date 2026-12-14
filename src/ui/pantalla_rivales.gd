class_name PantallaRivales
extends Control
## La escalera de rivales, como un mapa: doce paradas que suben. A la izquierda, el nivel del jugador y el rival
## elegido; a la derecha, el camino. Se puede jugar contra cualquiera: lo que se desbloquea al ganar son sellos y
## tableros (solo aspecto), nunca ventajas. El mapa propone un rival parejo y otro que es un reto.

signal salir
signal jugar(config: Dictionary)

const RITMOS: Array[String] = ["3+2", "5+3", "10+0", "10+5", "15+10", "30+0", "sin"]
const POR_FILA: int = 4

var elegido: String = ""
var _ritmo: String = "10+0"
var _hoy: int = 0
var _mapa: Control
var _paradas: Dictionary = {}
var _detalle: VBoxContainer
var _nivel: VBoxContainer
var _boton_juan: Button
var _dialogo: FileDialog
var _aviso_juan: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hoy = Repaso.hoy()
	_ritmo = str(Ajustes.leer("ritmo"))
	if not _ritmo in RITMOS:
		_ritmo = "10+0"
	var margen: MarginContainer = MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado: String in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 40)
	add_child(margen)
	var fila: HBoxContainer = HBoxContainer.new()
	fila.add_theme_constant_override("separation", 32)
	margen.add_child(fila)

	var izquierda: VBoxContainer = VBoxContainer.new()
	izquierda.custom_minimum_size.x = 430
	izquierda.add_theme_constant_override("separation", 12)
	fila.add_child(izquierda)
	izquierda.add_child(Estilo.titulo(tr("RIV_TITULO"), 40, Estilo.ORO))
	var lema: Label = Label.new()
	lema.text = tr("RIV_LEMA")
	lema.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	lema.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	izquierda.add_child(lema)
	# Bot Juan no es un escalon de la escalera: es el propio jugador, hecho con sus partidas.
	_boton_juan = Estilo.boton(tr("BJ_BOTON"), func() -> void: elegir(BotJuan.ID))
	_boton_juan.name = "BotJuan"
	_boton_juan.toggle_mode = true
	_boton_juan.tooltip_text = tr("BJ_DESC")
	izquierda.add_child(_boton_juan)
	var caja_nivel: PanelContainer = PanelContainer.new()
	caja_nivel.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PANEL, 12, Color.TRANSPARENT, 16))
	izquierda.add_child(caja_nivel)
	_nivel = VBoxContainer.new()
	_nivel.add_theme_constant_override("separation", 6)
	caja_nivel.add_child(_nivel)
	var caja_detalle: PanelContainer = PanelContainer.new()
	caja_detalle.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PANEL, 12, Color.TRANSPARENT, 16))
	caja_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	izquierda.add_child(caja_detalle)
	# Con ventana pequena la ficha se desplaza por dentro en vez de empujar el resto de la pantalla.
	var rollo: ScrollContainer = ScrollContainer.new()
	rollo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rollo.follow_focus = true
	caja_detalle.add_child(rollo)
	_detalle = VBoxContainer.new()
	_detalle.add_theme_constant_override("separation", 8)
	_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rollo.add_child(_detalle)
	izquierda.add_child(Estilo.boton(tr("VOLVER"), func() -> void: salir.emit()))

	_mapa = Control.new()
	_mapa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mapa.draw.connect(_pintar_camino)
	_mapa.resized.connect(_acomodar)
	fila.add_child(_mapa)
	for rival: Dictionary in Rivales.LISTA:
		_mapa.add_child(_crear_parada(rival))
	if elegido != BotJuan.ID and (elegido.is_empty() or Rivales.por_id(elegido).is_empty()):
		elegido = str(Rivales.recomendados(_puntos())["igual"])
	_refrescar()
	_acomodar()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		salir.emit()


func ritmo_de_nivel() -> String:
	return MiNivel.ritmo_de(_ritmo)


func _puntos() -> float:
	return float(MiNivel.nivel(ritmo_de_nivel(), _hoy)["puntos"])


func _crear_parada(rival: Dictionary) -> Button:
	var id: String = str(rival["id"])
	var parada: Button = Button.new()
	parada.custom_minimum_size = Vector2(150, 168)
	parada.toggle_mode = true
	parada.focus_mode = Control.FOCUS_ALL
	parada.tooltip_text = Rivales.frase(rival, "DESC")
	parada.add_theme_stylebox_override("normal", Estilo.caja(Color(Estilo.PANEL, 0.9), 14, Color.TRANSPARENT, 8))
	parada.add_theme_stylebox_override("hover", Estilo.caja(Estilo.PANEL_CLARO, 14, Color(Estilo.ORO, 0.5), 8))
	parada.add_theme_stylebox_override("pressed", Estilo.caja(Estilo.PANEL_CLARO, 14, Estilo.ORO, 8))
	parada.add_theme_stylebox_override("focus", Estilo.caja(Color.TRANSPARENT, 14, Color.WHITE, 8))
	parada.pressed.connect(func() -> void:
		Sonido.tocar("ui_clic")
		elegir(id))
	var columna: VBoxContainer = VBoxContainer.new()
	columna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	columna.add_theme_constant_override("separation", 0)
	columna.alignment = BoxContainer.ALIGNMENT_CENTER
	columna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parada.add_child(columna)
	var retrato: Retrato = Retrato.new(84.0)
	retrato.rival = rival
	retrato.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	columna.add_child(retrato)
	var nombre: Label = Estilo.titulo(str(rival["nombre"]), 17)
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nombre.clip_text = true
	nombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columna.add_child(nombre)
	var fuerza: Label = Label.new()
	fuerza.text = str(Rivales.elo_de(rival))
	fuerza.add_theme_font_override("font", Estilo.numeros())
	fuerza.add_theme_font_size_override("font_size", 15)
	fuerza.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	fuerza.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(fuerza)
	var marca: Label = Label.new()
	marca.add_theme_font_size_override("font_size", 13)
	marca.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	marca.custom_minimum_size.y = 20
	columna.add_child(marca)
	_paradas[id] = {"boton": parada, "retrato": retrato, "marca": marca}
	return parada


## Donde va cada parada: filas de cuatro que suben en zigzag, como un sendero.
func _centro(i: int) -> Vector2:
	var filas: int = ceili(float(Rivales.cuantos()) / float(POR_FILA))
	var fila: int = i / POR_FILA
	var columna: int = i % POR_FILA
	if fila % 2 == 1:
		columna = POR_FILA - 1 - columna
	var ancho: float = maxf(_mapa.size.x, 640.0)
	var alto: float = maxf(_mapa.size.y, 560.0)
	var x: float = ancho * (float(columna) + 0.5) / float(POR_FILA)
	var y: float = alto * (float(filas - 1 - fila) + 0.5) / float(filas)
	return Vector2(x, y + (12.0 if columna % 2 == 0 else -12.0))


func _acomodar() -> void:
	for i: int in Rivales.cuantos():
		var parada: Button = (_paradas[str(Rivales.LISTA[i]["id"])] as Dictionary)["boton"]
		parada.size = parada.custom_minimum_size
		parada.position = (_centro(i) - parada.size * 0.5).floor()
	_mapa.queue_redraw()


## El sendero: puntos dorados de una parada a la siguiente (mas vivos hasta donde el jugador ya gano).
func _pintar_camino() -> void:
	for i: int in Rivales.cuantos() - 1:
		var desde: Vector2 = _centro(i)
		var hasta: Vector2 = _centro(i + 1)
		var hecho: bool = MiNivel.vencido(str(Rivales.LISTA[i]["id"]))
		var pasos: int = maxi(2, int(desde.distance_to(hasta) / 16.0))
		for paso: int in range(1, pasos):
			_mapa.draw_circle(desde.lerp(hasta, float(paso) / float(pasos)), 3.0 if hecho else 2.2,
				Color(Estilo.ORO, 0.85 if hecho else 0.28))


func elegir(id: String) -> void:
	elegido = id
	_refrescar()


func _texto(texto: String, tamano: int = 16, color: Color = Estilo.TEXTO) -> Label:
	var etiqueta: Label = Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.add_theme_color_override("font_color", color)
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return etiqueta


func _refrescar() -> void:
	var ritmo: String = ritmo_de_nivel()
	var recomendados: Dictionary = Rivales.recomendados(_puntos())
	var en_ubicacion: bool = MiNivel.en_ubicacion(ritmo)
	for rival: Dictionary in Rivales.LISTA:
		var id: String = str(rival["id"])
		var parada: Dictionary = _paradas[id]
		var marca: Label = parada["marca"]
		(parada["boton"] as Button).set_pressed_no_signal(id == elegido)
		(parada["retrato"] as Retrato).destacado = id == elegido
		marca.text = ""
		if id == str(recomendados["igual"]):
			marca.text = tr("RIV_A_TU_NIVEL")
			marca.add_theme_color_override("font_color", Estilo.VERDE)
		elif id == str(recomendados["reto"]) and not en_ubicacion:
			marca.text = tr("RIV_RETO")
			marca.add_theme_color_override("font_color", Estilo.ORO)
		elif MiNivel.vencido(id):
			marca.text = tr("RIV_VENCIDO")
			marca.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	_mapa.queue_redraw()

	Estilo.vaciar(_nivel)
	var ritmos: OptionButton = OptionButton.new()
	for opcion: String in RITMOS:
		ritmos.add_item(tr("SIN_RELOJ") if opcion == "sin" else "%s  ·  %s" % [opcion, tr("RITMO_" + MiNivel.ritmo_de(opcion).to_upper())])
	ritmos.select(RITMOS.find(_ritmo))
	ritmos.item_selected.connect(func(i: int) -> void:
		_ritmo = RITMOS[i]
		Ajustes.poner("ritmo", _ritmo)
		_refrescar.call_deferred())
	_nivel.add_child(Estilo.fila(tr("RITMO"), ritmos, 230))
	var fila_nivel: HBoxContainer = HBoxContainer.new()
	fila_nivel.add_theme_constant_override("separation", 12)
	_nivel.add_child(fila_nivel)
	var titulo_nivel: Label = _texto(tr("RIV_MI_NIVEL") % tr("RITMO_" + ritmo.to_upper()), 16, Estilo.TEXTO_SUAVE)
	titulo_nivel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo_nivel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila_nivel.add_child(titulo_nivel)
	var numero: Label = Label.new()
	numero.text = MiNivel.texto(ritmo, _hoy)
	numero.add_theme_font_override("font", Estilo.numeros())
	numero.add_theme_font_size_override("font_size", 28)
	numero.add_theme_color_override("font_color", Estilo.ORO)
	fila_nivel.add_child(numero)
	var jugadas: int = MiNivel.partidas(ritmo)
	var estado: String
	if en_ubicacion:
		estado = tr("RIV_UBICACION") % [jugadas + 1, MiNivel.UBICACION]
	elif MiNivel.provisional(ritmo, _hoy):
		estado = tr("RIV_PROVISIONAL") % jugadas
	else:
		estado = tr("RIV_PARTIDAS") % jugadas
	_nivel.add_child(_texto(estado, 14, Estilo.TEXTO_SUAVE))

	Estilo.vaciar(_detalle)
	_boton_juan.set_pressed_no_signal(elegido == BotJuan.ID)
	if elegido == BotJuan.ID:
		_ficha_de_juan()
		return
	var rival: Dictionary = Rivales.por_id(elegido)
	var cabecera: HBoxContainer = HBoxContainer.new()
	cabecera.add_theme_constant_override("separation", 16)
	_detalle.add_child(cabecera)
	var retrato: Retrato = Retrato.new(112.0)
	retrato.rival = rival
	retrato.destacado = true
	retrato.animo = Retrato.Animo.CONTENTO
	cabecera.add_child(retrato)
	var datos: VBoxContainer = VBoxContainer.new()
	datos.add_theme_constant_override("separation", 2)
	datos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	datos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cabecera.add_child(datos)
	var nombre: Label = Estilo.titulo(str(rival["nombre"]), 28)
	nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	datos.add_child(nombre)
	var medida: Dictionary = Calibracion.de_rival(elegido)
	if medida.is_empty():
		datos.add_child(_texto(tr("RIV_NIVEL_APROX") % int(rival["elo"]), 16, Estilo.ORO))
	else:
		# Medido en el torneo de calibracion: se dice con su margen y en que escala esta.
		var medido: Label = _texto(tr("RIV_NIVEL_MEDIDO") % Calibracion.texto(medida), 16, Estilo.ORO)
		medido.name = "NivelMedido"
		medido.tooltip_text = tr("RIV_NIVEL_MEDIDO_AYUDA") % int(medida["partidas"])
		medido.mouse_filter = Control.MOUSE_FILTER_STOP
		datos.add_child(medido)
	var ficha: Dictionary = MiNivel.encuentros(elegido)
	if MiNivel.se_conocen(elegido):
		datos.add_child(_texto(tr("RIV_MARCADOR") % [int(ficha["ganadas"]), int(ficha["perdidas"]), int(ficha["tablas"])], 14,
			Estilo.TEXTO_SUAVE))
	else:
		datos.add_child(_texto(tr("RIV_SIN_PARTIDAS"), 14, Estilo.TEXTO_SUAVE))
	_detalle.add_child(_texto(Rivales.frase(rival, "DESC")))
	var premio: String = Rivales.premio_de(elegido)
	if not premio.is_empty():
		var nombre_premio: String = tr("TABLERO_" + premio.to_upper())
		_detalle.add_child(_texto(tr("RIV_PREMIO_TUYO" if MiNivel.vencido(elegido) else "RIV_PREMIO") % nombre_premio, 14, Estilo.ORO))
	var hueco: Control = Control.new()
	hueco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detalle.add_child(hueco)
	_detalle.add_child(_texto(tr("RIV_NOTA_CLASIFICADA"), 14, Estilo.TEXTO_SUAVE))
	var por_nivel: Button = Estilo.boton_principal(tr("RIV_JUGAR_CLASIFICADA"), func() -> void: lanzar(true))
	por_nivel.custom_minimum_size.y = 52
	_detalle.add_child(por_nivel)
	_detalle.add_child(Estilo.boton(tr("RIV_JUGAR_AMISTOSA"), func() -> void: lanzar(false)))
	Estilo.enfocar(por_nivel)


## La ficha de Bot Juan: cuantas partidas del dueno lleva, que tan fiable es el parecido, lo que ha contado de su
## juego y como traerle mas partidas. Contra el solo hay amistosas: su nivel sale del nivel del propio jugador.
func _ficha_de_juan() -> void:
	var rival: Dictionary = BotJuan.rival(_ritmo, _hoy)
	var perfil: Dictionary = BotJuan.perfil()
	var cabecera: HBoxContainer = HBoxContainer.new()
	cabecera.add_theme_constant_override("separation", 16)
	_detalle.add_child(cabecera)
	var retrato: Retrato = Retrato.new(80.0)
	retrato.rival = rival
	retrato.destacado = true
	retrato.animo = Retrato.Animo.CONTENTO
	cabecera.add_child(retrato)
	var datos: VBoxContainer = VBoxContainer.new()
	datos.add_theme_constant_override("separation", 2)
	datos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	datos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cabecera.add_child(datos)
	datos.add_child(Estilo.titulo(str(rival["nombre"]), 26))
	datos.add_child(_texto(tr("RIV_NIVEL_APROX") % int(rival["elo"]), 15, Estilo.ORO))
	var cuantas: int = int(perfil.get("partidas", 0))
	datos.add_child(_texto(tr("BJ_LLEVA") % [cuantas, int(round(BotJuan.fiabilidad(perfil) * 100.0))], 14, Estilo.TEXTO_SUAVE))
	_detalle.add_child(_texto(tr("BJ_POCAS") % BotJuan.MINIMO_FIABLE if cuantas < BotJuan.MINIMO_FIABLE else tr("BJ_FIABLE"), 14))
	var rasgos: Array[String] = BotJuan.rasgos(perfil)
	if not rasgos.is_empty():
		var parrafo: Label = _texto(". ".join(rasgos) + ".", 13, Estilo.TEXTO_SUAVE)
		parrafo.name = "Rasgos"
		_detalle.add_child(parrafo)
	# Para saber cuales partidas importadas son suyas hace falta su nombre de usuario en esos sitios.
	var usuarios: LineEdit = LineEdit.new()
	usuarios.name = "MisUsuarios"
	usuarios.text = str(Ajustes.leer("mis_usuarios"))
	usuarios.placeholder_text = tr("BJ_USUARIOS")
	usuarios.tooltip_text = tr("BJ_USUARIOS_AYUDA")
	usuarios.max_length = 120
	usuarios.text_submitted.connect(func(texto: String) -> void:
		Ajustes.poner("mis_usuarios", texto.strip_edges())
		_refrescar.call_deferred())
	usuarios.focus_exited.connect(func() -> void:
		if usuarios.text.strip_edges() != str(Ajustes.leer("mis_usuarios")):
			Ajustes.poner("mis_usuarios", usuarios.text.strip_edges()))
	_detalle.add_child(usuarios)
	var fila_juan: HBoxContainer = HBoxContainer.new()
	fila_juan.add_theme_constant_override("separation", 8)
	_detalle.add_child(fila_juan)
	var traer: Button = Estilo.boton(tr("BJ_TRAER"), _pedir_pgn)
	traer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_juan.add_child(traer)
	var exigente: CheckButton = CheckButton.new()
	exigente.text = tr("BJ_EXIGENTE")
	exigente.tooltip_text = tr("BJ_EXIGENTE_AYUDA")
	exigente.button_pressed = bool(Ajustes.leer("bot_juan_exigente"))
	exigente.toggled.connect(func(activo: bool) -> void:
		Ajustes.poner("bot_juan_exigente", activo)
		_refrescar.call_deferred())
	fila_juan.add_child(exigente)
	if not _aviso_juan.is_empty():
		_detalle.add_child(_texto(_aviso_juan, 14, Estilo.ORO))
	var hueco: Control = Control.new()
	hueco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detalle.add_child(hueco)
	var jugar_ya: Button = Estilo.boton_principal(tr("BJ_JUGAR"), func() -> void: lanzar(false))
	jugar_ya.custom_minimum_size.y = 52
	_detalle.add_child(jugar_ya)
	Estilo.enfocar(jugar_ya)


func _pedir_pgn() -> void:
	if _dialogo == null:
		_dialogo = FileDialog.new()
		_dialogo.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_dialogo.access = FileDialog.ACCESS_FILESYSTEM
		_dialogo.use_native_dialog = true
		_dialogo.filters = PackedStringArray(["*.pgn ; PGN"])
		_dialogo.file_selected.connect(func(ruta: String) -> void: traer_pgn(FileAccess.get_file_as_string(ruta)))
		add_child(_dialogo)
	_dialogo.popup_centered_ratio(0.6)


## Guarda las partidas de ese PGN junto a las demas y dice cuantas son del dueno (las que alimentan a Bot Juan).
func traer_pgn(texto: String) -> int:
	var antes: int = int(BotJuan.perfil().get("partidas", 0))
	var hecho: Dictionary = PantallaPartidas.guardar_pgn(texto, BotJuan.carpeta)
	var suyas: int = int(BotJuan.perfil().get("partidas", 0)) - antes
	_aviso_juan = tr("BJ_TRAIDAS") % [int(hecho["buenas"]), suyas]
	if int(hecho["buenas"]) > 0 and suyas == 0:
		_aviso_juan += " " + tr("BJ_FALTA_USUARIO")
	_refrescar()
	return suyas


## La partida contra el rival elegido. Con clasificacion el color lo decide el azar, como en un torneo; en la
## amistosa vale el color de siempre del jugador.
func configuracion(con_clasificacion: bool) -> Dictionary:
	var color: int = int(Ajustes.leer("color"))
	if con_clasificacion or color == 2:
		color = randi() % 2
	var rival: Dictionary = BotJuan.rival(_ritmo, _hoy) if elegido == BotJuan.ID else Rivales.por_id(elegido)
	var config: Dictionary = {"modo": "bot", "rival": elegido, "nivel": int(rival["nivel"]), "color": color, "ritmo": _ritmo}
	# Contra Bot Juan no hay partidas por el nivel: su fuerza sale del nivel del propio jugador.
	if con_clasificacion and elegido != BotJuan.ID:
		config["clasificada"] = true
	return config


func lanzar(con_clasificacion: bool) -> void:
	jugar.emit(configuracion(con_clasificacion))
