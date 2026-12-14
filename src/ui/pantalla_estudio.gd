class_name PantallaEstudio
extends Control
## Base de las pantallas de "Aprender" que tienen tablero: cabecera con "volver", una columna de texto y
## botones a la izquierda y el tablero a la derecha. Cada pantalla llena la columna a su manera.

signal salir

## Con que se abre la pantalla (clave de una leccion, un final o una apertura): la ruta de aprendizaje manda aqui.
var destino: String = ""
var tablero: Tablero
var _columna: VBoxContainer
var _marco: Control
var _aviso_logro: Label
var _boton_volver: Button
## Sube cada vez que se cambia de ejercicio: lo que estaba esperando una animacion del anterior se da cuenta y no sigue.
var _ficha: int = 0


func armar(titulo_pantalla: String, ancho: int = 540) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margen: MarginContainer = MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado: String in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 32)
	add_child(margen)
	var todo: VBoxContainer = VBoxContainer.new()
	todo.add_theme_constant_override("separation", 14)
	margen.add_child(todo)
	var cabecera: HBoxContainer = HBoxContainer.new()
	cabecera.add_theme_constant_override("separation", 18)
	todo.add_child(cabecera)
	_boton_volver = Estilo.boton("←  " + tr("VOLVER"), func() -> void: _atras())
	cabecera.add_child(_boton_volver)
	cabecera.add_child(Estilo.titulo(titulo_pantalla, 34, Estilo.ORO))
	_aviso_logro = Label.new()
	_aviso_logro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_aviso_logro.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_aviso_logro.add_theme_color_override("font_color", Estilo.ORO)
	_aviso_logro.add_theme_font_size_override("font_size", 20)
	cabecera.add_child(_aviso_logro)
	var fila: HBoxContainer = HBoxContainer.new()
	fila.add_theme_constant_override("separation", 24)
	fila.size_flags_vertical = Control.SIZE_EXPAND_FILL
	todo.add_child(fila)
	var lateral: PanelContainer = PanelContainer.new()
	lateral.custom_minimum_size.x = ancho
	lateral.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PANEL, 10, Color.TRANSPARENT, 20))
	fila.add_child(lateral)
	_columna = VBoxContainer.new()
	_columna.add_theme_constant_override("separation", 12)
	lateral.add_child(_columna)
	_marco = Control.new()
	_marco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marco.resized.connect(_acomodar)
	fila.add_child(_marco)
	tablero = Tablero.new()
	tablero.interactivo = false
	_marco.add_child(tablero)
	_acomodar()
	Estilo.enfocar(_boton_volver)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		_atras()


func _atras() -> void:
	salir.emit()


func _acomodar() -> void:
	var disponible: Vector2 = Tablero.hueco_de(_marco, size)
	var lado: float = floorf(minf(disponible.x, disponible.y) * 0.86 / 8.0) * 8.0
	tablero.cambiar_lado(maxf(240.0, lado))
	tablero.position = ((disponible - Vector2(tablero.lado, tablero.lado)) * 0.5).floor()


## Un parrafo que se parte en renglones.
func parrafo(tamano: int = 18, color: Color = Estilo.TEXTO) -> Label:
	var etiqueta: Label = Label.new()
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.add_theme_color_override("font_color", color)
	return etiqueta


## Pausa corta entre animaciones (nada si las animaciones estan apagadas).
func esperar(segundos: float) -> void:
	var velocidad: float = float(Ajustes.leer("velocidad"))
	var espera: Tween = create_tween()
	espera.tween_interval(0.01 if velocidad <= 0.0 else segundos / velocidad)
	await espera.finished


func decir(etiqueta: Label, texto_nuevo: String, color: Color = Estilo.TEXTO) -> void:
	etiqueta.text = texto_nuevo
	etiqueta.add_theme_color_override("font_color", color)


func letras() -> String:
	return Estilo.letras()


## Guarda el progreso y, si con lo ultimo se gano algun logro, lo anuncia arriba a la derecha.
func cerrar_ejercicio() -> void:
	var nuevos: Array[String] = Logros.revisar(Repaso.hoy())
	Progreso.guardar()
	if nuevos.is_empty():
		return
	var nombres: PackedStringArray = PackedStringArray()
	for clave: String in nuevos:
		nombres.append(TranslationServer.translate("LOGRO_%s_N" % clave.to_upper()))
	_aviso_logro.text = tr("LOGRO_GANADO") % ", ".join(nombres)
	Sonido.tocar("logro")
