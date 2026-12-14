class_name PantallaAlbum
extends Control
## El album: las tarjetas de las partidas revisadas. Se elige una a la izquierda y se ve a la derecha, con su
## cronica; desde aqui se guarda como imagen o se quita.

signal salir

var _tarjetas: Array[Dictionary] = []
var _lista: ItemList
var _hueco: Control
var _vista: TarjetaVista
var _cronica: Label
var _estado: Label
var _botones: Array[Button] = []
var _ocupado: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margen: MarginContainer = MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado: String in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 40)
	add_child(margen)
	var todo: VBoxContainer = VBoxContainer.new()
	todo.add_theme_constant_override("separation", 16)
	margen.add_child(todo)
	var cabecera: HBoxContainer = HBoxContainer.new()
	cabecera.add_theme_constant_override("separation", 18)
	todo.add_child(cabecera)
	var volver: Button = Estilo.boton("←  " + tr("VOLVER"), func() -> void: salir.emit())
	cabecera.add_child(volver)
	cabecera.add_child(Estilo.titulo(tr("ALBUM"), 36, Estilo.ORO))
	var fila: HBoxContainer = HBoxContainer.new()
	fila.add_theme_constant_override("separation", 28)
	fila.size_flags_vertical = Control.SIZE_EXPAND_FILL
	todo.add_child(fila)
	_lista = ItemList.new()
	_lista.custom_minimum_size.x = 400
	_lista.item_selected.connect(_mostrar)
	fila.add_child(_lista)
	var derecha: VBoxContainer = VBoxContainer.new()
	derecha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	derecha.add_theme_constant_override("separation", 14)
	fila.add_child(derecha)
	_hueco = Control.new()
	_hueco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hueco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hueco.resized.connect(_acomodar)
	derecha.add_child(_hueco)
	_vista = TarjetaVista.new()
	_hueco.add_child(_vista)
	_cronica = Label.new()
	_cronica.add_theme_font_override("font", Estilo.serif())
	_cronica.add_theme_font_size_override("font_size", 19)
	_cronica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cronica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cronica.custom_minimum_size.y = 52
	derecha.add_child(_cronica)
	var botones: HBoxContainer = HBoxContainer.new()
	botones.add_theme_constant_override("separation", 10)
	botones.alignment = BoxContainer.ALIGNMENT_CENTER
	derecha.add_child(botones)
	_botones = [Estilo.boton_principal(tr("TAR_GUARDAR_IMAGEN"), func() -> void: exportar_imagen()),
		Estilo.boton(tr("TAR_ABRIR_CARPETA"), func() -> void:
			DirAccess.make_dir_recursive_absolute(Exportar.carpeta())
			OS.shell_open(Exportar.carpeta())),
		Estilo.boton(tr("ALBUM_QUITAR"), quitar)]
	for boton: Button in _botones:
		botones.add_child(boton)
	_estado = Label.new()
	_estado.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado.custom_minimum_size.y = 26
	derecha.add_child(_estado)
	cargar()
	_acomodar()
	Estilo.enfocar(volver)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		salir.emit()


func cuantas() -> int:
	return _tarjetas.size()


func cargar(elegir: int = 0) -> void:
	_tarjetas = Album.leer()
	_lista.clear()
	for tarjeta: Dictionary in _tarjetas:
		_lista.add_item("%s   %s — %s   %s" % [str(tarjeta.get("fecha", "")), str(tarjeta.get("blancas", "?")),
			str(tarjeta.get("negras", "?")), str(tarjeta.get("resultado", "*"))])
	var hay: bool = not _tarjetas.is_empty()
	_vista.visible = hay
	_botones[0].disabled = not hay
	_botones[2].disabled = not hay
	if hay:
		var i: int = clampi(elegir, 0, _tarjetas.size() - 1)
		_lista.select(i)
		_mostrar(i)
	else:
		_cronica.text = tr("ALBUM_VACIO")
		_estado.text = ""


func _mostrar(i: int) -> void:
	if i < 0 or i >= _tarjetas.size():
		return
	_vista.mostrar(_tarjetas[i])
	_cronica.text = str(_tarjetas[i].get("cronica", ""))
	_estado.text = ""


func _elegida() -> int:
	var elegidas: PackedInt32Array = _lista.get_selected_items()
	return elegidas[0] if not elegidas.is_empty() and elegidas[0] < _tarjetas.size() else -1


## Quita del album la tarjeta elegida (la partida sigue en "Mis partidas"; al revisarla de nuevo, vuelve).
func quitar() -> void:
	var i: int = _elegida()
	if i < 0:
		return
	Album.borrar(str(_tarjetas[i].get("id", "")))
	cargar(i)


func exportar_imagen() -> String:
	var i: int = _elegida()
	if i < 0 or _ocupado:
		return ""
	_ocupado = true
	var tarjeta: Dictionary = _tarjetas[i]
	var imagen: Image = await Exportar.foto_de_tarjeta(self, tarjeta)
	var ruta: String = ""
	if imagen != null:
		ruta = Exportar.guardar(imagen.save_png_to_buffer(), Tarjeta.nombre_de_archivo(tarjeta) + ".png")
	_estado.text = tr("TAR_GUARDADO_EN") % ruta if not ruta.is_empty() else tr("TAR_NO_SE_PUDO")
	_ocupado = false
	return ruta


## La tarjeta tiene tamano fijo: se encoge entera para caber y se centra.
func _acomodar() -> void:
	var disponible: Vector2 = _hueco.size
	var escala: float = clampf(minf(disponible.x / TarjetaVista.TAMANO.x, disponible.y / TarjetaVista.TAMANO.y), 0.3, 1.0)
	_vista.scale = Vector2(escala, escala)
	_vista.position = ((disponible - TarjetaVista.TAMANO * escala) * 0.5).floor()
