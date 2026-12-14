class_name PantallaPartidas
extends Control
## "Mis partidas": las partidas guardadas (las jugadas aqui y las importadas de lichess o chess.com), con el
## tablero mostrando como acabo cada una. Desde aqui se mandan a revisar.

signal salir
signal revisar(partida: Partida)
## Pide abrir el album de tarjetas.
signal album

const CARPETA: String = "user://partidas"
const MAXIMO: int = 300

var tablero: Tablero
var partidas: Array[Partida] = []
var _marco: Control
var _lista: ItemList
var _ficha: Label
var _aviso: Label
var _boton_revisar: Button
var _dialogo: FileDialog
var _fila_lichess: HBoxContainer
var _campo_lichess: LineEdit
var _http: HTTPRequest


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
	var titulo: Label = Estilo.titulo(tr("MIS_PARTIDAS"), 36, Estilo.ORO)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(titulo)
	cabecera.add_child(Estilo.boton(tr("ALBUM") + "  →", func() -> void: album.emit()))
	var fila: HBoxContainer = HBoxContainer.new()
	fila.add_theme_constant_override("separation", 28)
	fila.size_flags_vertical = Control.SIZE_EXPAND_FILL
	todo.add_child(fila)
	var izquierda: VBoxContainer = VBoxContainer.new()
	izquierda.custom_minimum_size.x = 640
	izquierda.add_theme_constant_override("separation", 12)
	fila.add_child(izquierda)
	_lista = ItemList.new()
	_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista.item_selected.connect(_mostrar)
	_lista.item_activated.connect(func(_i: int) -> void: _revisar())
	izquierda.add_child(_lista)
	_aviso = Label.new()
	_aviso.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	izquierda.add_child(_aviso)
	var botones: HBoxContainer = HBoxContainer.new()
	botones.add_theme_constant_override("separation", 10)
	izquierda.add_child(botones)
	_boton_revisar = Estilo.boton_principal(tr("REVISAR_PARTIDA"), _revisar)
	botones.add_child(_boton_revisar)
	botones.add_child(Estilo.boton(tr("MP_IMPORTAR"), _pedir_archivo))
	botones.add_child(Estilo.boton(tr("MP_ABRIR_CARPETA"), func() -> void:
		DirAccess.make_dir_recursive_absolute(CARPETA)
		OS.shell_open(ProjectSettings.globalize_path(CARPETA))))
	botones.add_child(Estilo.boton(tr("MP_LICHESS"), _mostrar_lichess))
	# Traer de lichess: se abre al pedirlo, para no llenar la pantalla.
	_fila_lichess = HBoxContainer.new()
	_fila_lichess.add_theme_constant_override("separation", 10)
	_fila_lichess.visible = false
	izquierda.add_child(_fila_lichess)
	_campo_lichess = LineEdit.new()
	_campo_lichess.placeholder_text = tr("MP_LICHESS_PISTA")
	_campo_lichess.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campo_lichess.text_submitted.connect(func(_texto: String) -> void: traer_de_lichess())
	_fila_lichess.add_child(_campo_lichess)
	_fila_lichess.add_child(Estilo.boton_principal(tr("MP_LICHESS_TRAER"), traer_de_lichess))
	_http = HTTPRequest.new()
	_http.timeout = 30.0
	_http.body_size_limit = 20 * 1024 * 1024
	_http.request_completed.connect(_al_llegar_de_lichess)
	add_child(_http)
	var derecha: VBoxContainer = VBoxContainer.new()
	derecha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(derecha)
	_ficha = Estilo.titulo("", 22)
	_ficha.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ficha.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	derecha.add_child(_ficha)
	_marco = Control.new()
	_marco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marco.resized.connect(_acomodar)
	derecha.add_child(_marco)
	tablero = Tablero.new()
	tablero.interactivo = false
	tablero.mudo = true
	_marco.add_child(tablero)
	cargar()
	_acomodar()
	Estilo.enfocar(volver)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		salir.emit()


func _mostrar_lichess() -> void:
	_fila_lichess.visible = not _fila_lichess.visible
	if _fila_lichess.visible:
		_aviso.text = tr("MP_LICHESS_NOTA")
		_campo_lichess.grab_focus()


## Pide a lichess lo que diga el campo (enlace de estudio o de partida, o un usuario). Devuelve si se pudo pedir.
func traer_de_lichess() -> bool:
	var pedido: Dictionary = Lichess.pedido(_campo_lichess.text)
	if pedido.is_empty():
		_aviso.text = tr("MP_LICHESS_NO_ENTIENDO")
		return false
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return false
	if _http.request(str(pedido["url"]), Lichess.CABECERAS) != OK:
		_aviso.text = tr("MP_LICHESS_FALLO") % 0
		return false
	_aviso.text = tr("MP_LICHESS_BUSCANDO")
	return true


func _al_llegar_de_lichess(resultado: int, codigo: int, _cabeceras: PackedStringArray, cuerpo: PackedByteArray) -> void:
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo != 200:
		# 429: lichess pide ir mas despacio (una peticion a la vez y esperar un minuto).
		_aviso.text = tr("MP_LICHESS_ESPERA") if codigo == 429 else tr("MP_LICHESS_FALLO") % codigo
		return
	if importar(cuerpo.get_string_from_utf8()) > 0:
		_campo_lichess.clear()
		_fila_lichess.visible = false


## Lee la carpeta de partidas, de la mas nueva a la mas vieja.
func cargar() -> void:
	partidas.clear()
	_lista.clear()
	var archivos: Array[String] = []
	for archivo: String in DirAccess.get_files_at(CARPETA):
		if archivo.ends_with(".pgn"):
			archivos.append(archivo)
	archivos.sort()
	archivos.reverse()
	for archivo: String in archivos.slice(0, MAXIMO):
		var leido: Dictionary = Pgn.importar(FileAccess.get_file_as_string(CARPETA.path_join(archivo)))
		for partida: Partida in leido["partidas"]:
			if partida.jugadas.is_empty():
				continue
			partidas.append(partida)
			_lista.add_item("%s   %s   %s   %s" % [str(partida.etiquetas.get("Date", "????.??.??")), _quienes(partida),
				partida.resultado, tr("MP_JUGADAS") % ((partida.jugadas.size() + 1) / 2)])
	_boton_revisar.disabled = partidas.is_empty()
	if partidas.is_empty():
		_aviso.text = tr("MP_VACIO")
		_ficha.text = ""
		tablero.poner(Posicion.inicial())
	else:
		_lista.select(0)
		_mostrar(0)


func _mostrar(i: int) -> void:
	if i < 0 or i >= partidas.size():
		return
	var partida: Partida = partidas[i]
	_ficha.text = "%s   ·   %s" % [_quienes(partida), partida.resultado]
	tablero.poner(partida.posicion, partida.jugadas[partida.jugadas.size() - 1])


## "Blancas — Negras"; en los capitulos de un estudio no hay jugadores y se muestra el nombre del capitulo.
static func _quienes(partida: Partida) -> String:
	var blancas: String = str(partida.etiquetas.get("White", "?"))
	var negras: String = str(partida.etiquetas.get("Black", "?"))
	var evento: String = str(partida.etiquetas.get("Event", ""))
	if blancas in ["?", ""] and negras in ["?", ""] and not evento in ["?", ""]:
		return evento
	return "%s — %s" % [blancas, negras]


func _revisar() -> void:
	var elegidas: PackedInt32Array = _lista.get_selected_items()
	if not elegidas.is_empty() and elegidas[0] < partidas.size():
		revisar.emit(partidas[elegidas[0]])


func _pedir_archivo() -> void:
	if _dialogo == null:
		_dialogo = FileDialog.new()
		_dialogo.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_dialogo.access = FileDialog.ACCESS_FILESYSTEM
		_dialogo.use_native_dialog = true
		_dialogo.filters = PackedStringArray(["*.pgn ; PGN"])
		_dialogo.file_selected.connect(func(ruta: String) -> void: importar(FileAccess.get_file_as_string(ruta)))
		add_child(_dialogo)
	_dialogo.popup_centered_ratio(0.6)


## Guarda en la carpeta cada partida de un PGN (de lichess, chess.com u otro programa). Devuelve cuantas entraron.
func importar(texto: String) -> int:
	var hecho: Dictionary = guardar_pgn(texto, CARPETA)
	var buenas: int = int(hecho["buenas"])
	cargar()
	var errores: int = int(hecho["errores"])
	_aviso.text = tr("MP_IMPORTADAS") % buenas if errores == 0 else tr("MP_IMPORTADAS_CON_ERRORES") % [buenas, errores]
	return buenas


## Guarda cada partida de ese PGN como un archivo de la carpeta. Devuelve {"buenas", "errores"}. Tambien la usa
## la ficha de Bot Juan para traer las partidas del dueno.
static func guardar_pgn(texto: String, carpeta: String) -> Dictionary:
	var leido: Dictionary = Pgn.importar(texto)
	var buenas: int = 0
	DirAccess.make_dir_recursive_absolute(carpeta)
	var sello: String = Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	for partida: Partida in leido["partidas"]:
		if partida.jugadas.is_empty():
			continue
		var ruta: String = "%s/%s_importada_%03d.pgn" % [carpeta, sello, buenas]
		var intento: int = 0
		while FileAccess.file_exists(ruta):
			intento += 1
			ruta = "%s/%s_importada_%03d_%d.pgn" % [carpeta, sello, buenas, intento]
		var archivo: FileAccess = FileAccess.open(ruta, FileAccess.WRITE)
		if archivo != null:
			archivo.store_string(Pgn.exportar(partida))
			buenas += 1
	return {"buenas": buenas, "errores": (leido["errores"] as PackedStringArray).size()}


func _acomodar() -> void:
	var disponible: Vector2 = Tablero.hueco_de(_marco, size)
	var lado: float = floorf(minf(disponible.x, disponible.y) * 0.84 / 8.0) * 8.0
	tablero.cambiar_lado(maxf(240.0, lado))
	tablero.position = ((disponible - Vector2(tablero.lado, tablero.lado)) * 0.5).floor()
