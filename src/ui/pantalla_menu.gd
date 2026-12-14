class_name PantallaMenu
extends Control
## Menu principal. A la izquierda el nombre y las opciones; a la derecha un tablero de adorno con el tablero y las
## piezas que el jugador eligio. Cuando nadie toca nada unos segundos, ese tablero juega solo una partida clasica
## (src/ui/exhibicion.gd) a ritmo de persona, con sus animaciones y sus sonidos bajitos; al mover el raton o tocar
## el mando se detiene, y la proxima vez empieza otra partida.

signal jugar(config: Dictionary)
signal continuar
signal abrir(que: String)
signal salir

const RITMOS: Array[String] = ["sin", "1+0", "2+1", "3+0", "3+2", "5+0", "5+3", "10+0", "10+5", "15+10", "30+0", "30+20"]
## Segundos sin tocar nada antes de que empiece la exhibicion, y lo que dura cada cosa en ella.
const ESPERA_QUIETO: float = 5.0
const RITMO: float = 2.6
const PAUSA_GOLPE: float = 1.1
const PAUSA_FINAL: float = 7.0
const SUAVIDAD_DB: float = -13.0

## Se enciende cuando existe la pantalla de aprender (Fase 2): un boton que no lleva a nada no se muestra.
static var con_aprender: bool = true

var tablero: Tablero
var _zona: VBoxContainer
## Para que el menu quepa en ventanas bajas (1280x720, o la minima de 1100x700): margenes, cabecera y su hueco.
var _margen: MarginContainer
var _cabecera: Control
var _hueco_cabecera: Control
var _marca: Marca
var _titulo: Label
var _lema: Label
var _version: Label
var _marco: Control
var _modo: String = "bot"
var _nivel: int = 3
var _color: int = 0
var _ritmo: String = "10+0"
var _texto_nivel: Label
var _fila_nivel: Control
var _entrenador: CheckButton
var _variante: String = ""
var _ventaja: String = ""
var _reloj_modo: String = ""
var _fila_ritmo: Control
var _fila_ventaja: Control
var _fila_reloj: Control
var _nota_modo: Label
var _jugadas_demo: PackedInt32Array = PackedInt32Array()
var _paso_demo: int = 0
var _partida_demo: int = -1
var _exhibiendo: bool = false
var _quieto: float = 0.0
var _espera: float = 0.0
var _rotulo: Label
var _polvo: Polvo
var _entrada_hecha: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_nivel = int(Ajustes.leer("nivel"))
	_color = int(Ajustes.leer("color"))
	_ritmo = str(Ajustes.leer("ritmo"))
	if Polvo.hace_falta():
		_polvo = Polvo.new()
		add_child(_polvo)
		_polvo.ajustar(size)
		resized.connect(func() -> void: _polvo.ajustar(size))
	var margen: MarginContainer = MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado: String in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 56)
	add_child(margen)
	_margen = margen
	var fila: HBoxContainer = HBoxContainer.new()
	fila.add_theme_constant_override("separation", 40)
	margen.add_child(fila)

	var izquierda: VBoxContainer = VBoxContainer.new()
	izquierda.custom_minimum_size.x = 470
	izquierda.add_theme_constant_override("separation", 10)
	fila.add_child(izquierda)
	var cabecera: HBoxContainer = HBoxContainer.new()
	cabecera.add_theme_constant_override("separation", 14)
	izquierda.add_child(cabecera)
	_cabecera = cabecera
	_marca = Marca.new(104.0)
	cabecera.add_child(_marca)
	var nombre: VBoxContainer = VBoxContainer.new()
	nombre.add_theme_constant_override("separation", -4)
	nombre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cabecera.add_child(nombre)
	var titulo: Label = Estilo.titulo("OCTAVA", 64, Estilo.ORO)
	titulo.add_theme_font_override("font", Estilo.titular(7))
	nombre.add_child(titulo)
	_titulo = titulo
	_lema = Estilo.titulo(tr("LEMA"), 20, Estilo.TEXTO_SUAVE)
	nombre.add_child(_lema)
	_hueco_cabecera = _espacio(18)
	izquierda.add_child(_hueco_cabecera)
	## Si aun asi no cabe (textos largos, interfaz agrandada), las opciones se deslizan: ninguna queda fuera de alcance.
	var deslizable: ScrollContainer = ScrollContainer.new()
	deslizable.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	deslizable.follow_focus = true
	deslizable.size_flags_vertical = Control.SIZE_EXPAND_FILL
	izquierda.add_child(deslizable)
	_zona = VBoxContainer.new()
	_zona.add_theme_constant_override("separation", 10)
	_zona.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deslizable.add_child(_zona)
	# Las opciones cambian de alto al acomodarse (renglones que se parten, filas que aparecen segun el modo).
	_zona.minimum_size_changed.connect(_compactar, CONNECT_DEFERRED)
	var version: Label = Label.new()
	version.text = "v" + str(ProjectSettings.get_setting("application/config/version", ""))
	version.add_theme_color_override("font_color", Color(Estilo.TEXTO_SUAVE, 0.6))
	version.add_theme_font_size_override("font_size", 14)
	izquierda.add_child(version)
	_version = version
	resized.connect(_compactar)

	_marco = Control.new()
	_marco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marco.resized.connect(_acomodar)
	fila.add_child(_marco)
	tablero = Tablero3D.crear()
	tablero.interactivo = false
	tablero.mudo = true
	tablero.suavidad_db = SUAVIDAD_DB
	_marco.add_child(tablero)
	_rotulo = Label.new()
	_rotulo.add_theme_font_override("font", Estilo.serif())
	_rotulo.add_theme_font_size_override("font_size", 19)
	_rotulo.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rotulo.modulate.a = 0.0
	_marco.add_child(_rotulo)
	_partida_demo = randi() % Exhibicion.cuantas()
	Ajustes.cambiado.connect(_al_cambiar_ajuste)
	_mostrar_principal()
	_acomodar()


func _al_cambiar_ajuste(clave: String) -> void:
	if clave == "vista_3d":
		_cambiar_vista()
		return
	tablero.aplicar_ajustes()


## La exhibicion sigue en la otra vista donde iba; se espera a que acabe la jugada que se esta animando.
func _cambiar_vista() -> void:
	while is_inside_tree() and tablero.ocupado_del_todo():
		await get_tree().process_frame
	var quiere: bool = bool(Ajustes.leer("vista_3d"))
	if not is_inside_tree() or Tablero3D.es_3d(tablero) == quiere:
		return
	tablero = Tablero3D.reemplazar(tablero, quiere)
	_acomodar()


## En una ventana baja lo que se achica es el adorno (margenes, marca), nunca las opciones: con la cabecera grande,
## a 1280x720 el formulario de partida nueva dejaba «Empezar» cortado y «Volver» fuera de la ventana. Se prueba la
## cabecera grande, luego la pequena, y si ni asi caben las opciones se quita.
func _compactar() -> void:
	if _zona == null or _version == null:
		return
	var baja: bool = size.y < 860.0
	var borde: int = 20 if baja else 56
	for lado: String in ["left", "right", "top", "bottom"]:
		_margen.add_theme_constant_override("margin_" + lado, borde)
	var libre: float = size.y - borde * 2.0 - _version.get_combined_minimum_size().y - 10.0
	var opciones: float = _zona.get_combined_minimum_size().y
	_cabecera.visible = true
	_hueco_cabecera.visible = true
	for grande: bool in [true, false]:
		_marca.custom_minimum_size = Vector2(104.0, 104.0) if grande else Vector2(60.0, 60.0)
		_titulo.add_theme_font_size_override("font_size", 64 if grande else 40)
		_lema.visible = grande
		if _cabecera.get_combined_minimum_size().y + 18.0 + 20.0 + opciones <= libre:
			return
	_cabecera.visible = false
	_hueco_cabecera.visible = false


func _espacio(alto: int) -> Control:
	var hueco: Control = Control.new()
	hueco.custom_minimum_size.y = alto
	return hueco


func _acomodar() -> void:
	var disponible: Vector2 = Tablero.hueco_de(_marco, size)
	var lado: float = floorf(minf(disponible.x, disponible.y) * 0.84 / 8.0) * 8.0
	tablero.cambiar_lado(maxf(240.0, lado))
	tablero.position = ((disponible - Vector2(tablero.lado, tablero.lado)) * 0.5).floor()
	if _rotulo != null:
		_ajustar_rotulo()
		_rotulo.size = Vector2(disponible.x, 28.0)
		_rotulo.position = Vector2(0.0, tablero.position.y + tablero.lado + tablero.lado / 8.0 * 0.5).floor()


# --- La partida de exhibicion ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_quieto += delta
	if not _exhibiendo:
		if _quieto >= ESPERA_QUIETO:
			_empezar_exhibicion()
		return
	if tablero.ocupado:
		return
	_espera -= delta
	if _espera <= 0.0:
		_avanzar_demo()


## Cualquier gesto del jugador (raton que se mueve, tecla, boton o palanca del mando) detiene la exhibicion.
func _input(evento: InputEvent) -> void:
	var gesto: bool = evento is InputEventMouseButton or evento is InputEventKey or evento is InputEventJoypadButton
	if evento is InputEventMouseMotion:
		gesto = (evento as InputEventMouseMotion).relative.length_squared() > 2.0
	elif evento is InputEventJoypadMotion:
		gesto = absf((evento as InputEventJoypadMotion).axis_value) > 0.5
	if not gesto:
		return
	_quieto = 0.0
	if _exhibiendo:
		_detener_exhibicion()


func _empezar_exhibicion() -> void:
	_partida_demo = (_partida_demo + 1) % Exhibicion.cuantas()
	_jugadas_demo = Exhibicion.jugadas(_partida_demo)
	_paso_demo = 0
	_espera = 1.4
	_exhibiendo = true
	tablero.mudo = false
	tablero.poner(Posicion.inicial())
	_rotulo.text = tr("EXH_" + Exhibicion.clave(_partida_demo).to_upper())
	_ajustar_rotulo()
	_mostrar_rotulo(1.0)


## El tablero se queda como iba; la proxima exhibicion empieza otra partida desde el principio.
func _detener_exhibicion() -> void:
	_exhibiendo = false
	tablero.mudo = true
	_mostrar_rotulo(0.0)


func exhibiendo() -> bool:
	return _exhibiendo


## El rotulo de la exhibicion cabe en su hueco: si el nombre de la partida es largo para esa ventana, la letra baja
## (a 1280x720 «Paris 1858» se salia por la derecha).
func _ajustar_rotulo() -> void:
	var hueco: float = Tablero.hueco_de(_marco, size).x - 16.0
	var ancho: float = Estilo.serif().get_string_size(_rotulo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	var letra: int = 19 if ancho <= hueco or hueco <= 0.0 else clampi(floori(19.0 * hueco / ancho), 12, 19)
	_rotulo.add_theme_font_size_override("font_size", letra)


func _mostrar_rotulo(destino: float) -> void:
	var cambio: Tween = _rotulo.create_tween()
	cambio.tween_property(_rotulo, "modulate:a", destino, 0.6)


## Una jugada de la exhibicion. Tras una captura o un jaque se espera un poco mas, para que se vea; al final el rey
## cae, la posicion se queda un rato y empieza otra partida.
func _avanzar_demo() -> void:
	if _paso_demo >= _jugadas_demo.size():
		_empezar_exhibicion()
		return
	var j: int = _jugadas_demo[_paso_demo]
	_paso_demo += 1
	var antes: Posicion = tablero.posicion
	var golpe: bool = antes.pieza(Posicion.hacia_de(j)) != 0 and not Posicion.es_enroque(j)
	var despues: Posicion = antes.copia()
	despues.hacer(j)
	var jaque: bool = despues.en_jaque(despues.turno)
	_espera = RITMO + (PAUSA_GOLPE if golpe or jaque else 0.0)
	var ultima: bool = _paso_demo >= _jugadas_demo.size()
	if ultima:
		_espera = PAUSA_FINAL
	await tablero.animar(j)
	if ultima and _exhibiendo and jaque and despues.legales().is_empty():
		tablero.caer_rey(despues.turno, false)


func _boton_menu(texto: String, al_pulsar: Callable, principal: bool = false) -> Button:
	var b: Button = Estilo.boton_principal(texto, al_pulsar) if principal else Estilo.boton(texto, al_pulsar)
	b.custom_minimum_size.y = 58
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", Estilo.serif())
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_constant_override("h_separation", 12)
	return b


func _mostrar_principal() -> void:
	Estilo.vaciar(_zona)
	var primero: Button
	if Guardado.hay_partida_en_curso():
		primero = _boton_menu(tr("CONTINUAR_PARTIDA"), func() -> void: continuar.emit(), true)
		_zona.add_child(primero)
		_zona.add_child(_boton_menu(tr("PARTIDA_NUEVA"), _mostrar_nueva))
	else:
		primero = _boton_menu(tr("JUGAR"), _mostrar_nueva, true)
		_zona.add_child(primero)
	_zona.add_child(_boton_menu(tr("RIVALES"), func() -> void: abrir.emit("rivales")))
	if con_aprender:
		_zona.add_child(_boton_menu(tr("APRENDER"), func() -> void: abrir.emit("aprender")))
		# Debajo, el paso que sigue en la ruta de aprendizaje: un toque y se esta en el.
		var sigue: Dictionary = Ruta.estado(Repaso.hoy())["siguiente"]
		var atajo: Button = Estilo.boton(tr("RUTA_MENU") % Ruta.titulo(sigue), func() -> void:
			abrir.emit("estudio:" + Ruta.destino(sigue)))
		atajo.name = "AtajoRuta"
		atajo.alignment = HORIZONTAL_ALIGNMENT_LEFT
		atajo.clip_text = true
		atajo.add_theme_font_size_override("font_size", 16)
		atajo.add_theme_color_override("font_color", Estilo.ORO)
		atajo.add_theme_stylebox_override("normal", Estilo.caja(Color.TRANSPARENT, 8, Color.TRANSPARENT, 10))
		_zona.add_child(atajo)
	_zona.add_child(_boton_menu(tr("MIS_PARTIDAS"), func() -> void: abrir.emit("partidas")))
	_zona.add_child(_boton_menu(tr("AJUSTES"), func() -> void: abrir.emit("ajustes")))
	_zona.add_child(_boton_menu(tr("SALIR"), func() -> void: salir.emit()))
	_compactar()
	Estilo.enfocar(primero)
	# La primera vez las opciones entran una tras otra.
	if not _entrada_hecha and Polvo.hace_falta():
		var turno: int = 0
		for boton: Node in _zona.get_children():
			(boton as Control).modulate.a = 0.0
			var entrada: Tween = boton.create_tween()
			entrada.tween_interval(0.18 + 0.07 * turno)
			entrada.tween_property(boton, "modulate:a", 1.0, 0.32).set_ease(Tween.EASE_OUT)
			turno += 1
	_entrada_hecha = true


func _mostrar_nueva() -> void:
	Estilo.vaciar(_zona)
	var partes: Array = Estilo.seccion(tr("PARTIDA_NUEVA"))
	var columna: VBoxContainer = partes[1]
	_zona.add_child(partes[0])
	columna.add_child(Estilo.selector([tr("CONTRA_EL_BOT"), tr("CON_UN_AMIGO")], 0 if _modo == "bot" else 1,
		func(i: int) -> void:
			_modo = "bot" if i == 0 else "amigo"
			_refrescar()))
	_fila_nivel = VBoxContainer.new()
	columna.add_child(_fila_nivel)
	_texto_nivel = Label.new()
	_texto_nivel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fila_nivel.add_child(_texto_nivel)
	var nivel: HSlider = HSlider.new()
	nivel.min_value = 1
	nivel.max_value = Nivel.cuantos()
	nivel.step = 1
	nivel.value = _nivel
	nivel.value_changed.connect(func(v: float) -> void:
		_nivel = int(v)
		_refrescar())
	_fila_nivel.add_child(nivel)
	var etiqueta_color: Label = Label.new()
	etiqueta_color.text = tr("JUEGO_CON")
	columna.add_child(etiqueta_color)
	columna.add_child(Estilo.selector([tr("BLANCAS"), tr("NEGRAS"), tr("AL_AZAR")], _color,
		func(i: int) -> void: _color = i))
	var ritmos: OptionButton = OptionButton.new()
	for ritmo: String in RITMOS:
		ritmos.add_item(tr("SIN_RELOJ") if ritmo == "sin" else "%s  ·  %s" % [ritmo, tr(_categoria(ritmo))])
	ritmos.select(maxi(0, RITMOS.find(_ritmo)))
	ritmos.item_selected.connect(func(i: int) -> void:
		_ritmo = RITMOS[i]
		_refrescar())
	_fila_ritmo = Estilo.fila(tr("RITMO"), ritmos, 230)
	columna.add_child(_fila_ritmo)
	# Como suma tiempo el reloj: solo tiene sentido en los ritmos con segundos por jugada.
	_fila_reloj = _fila_de_opciones(columna, tr("RELOJ_SUMA"), ["RELOJ_FISCHER", "RELOJ_BRONSTEIN", "RELOJ_RETRASO"],
		Modos.RELOJES.find(_reloj_modo), func(i: int) -> void: _reloj_modo = Modos.RELOJES[i])
	# Otros modos de juego y, contra el bot, partidas con ventaja.
	_fila_de_opciones(columna, tr("MODO_JUEGO"), ["MODO_CLASICO", "MODO_960", "MODO_CEREBRO", "MODO_ARMAGEDON"],
		Modos.VARIANTES.find(_variante), func(i: int) -> void: _variante = Modos.VARIANTES[i])
	_fila_ventaja = _fila_de_opciones(columna, tr("VENTAJA"), ["VENTAJA_NINGUNA", "VENTAJA_PEON", "VENTAJA_CABALLO",
		"VENTAJA_TORRE", "VENTAJA_DAMA", "VENTAJA_TIEMPO"], Modos.VENTAJAS.find(_ventaja),
		func(i: int) -> void: _ventaja = Modos.VENTAJAS[i])
	_nota_modo = Label.new()
	_nota_modo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_nota_modo.add_theme_font_size_override("font_size", 14)
	_nota_modo.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	columna.add_child(_nota_modo)
	# El entrenador es ayuda: se ve aqui, antes de empezar, si esta encendido (es el mismo ajuste de Ajustes).
	_entrenador = CheckButton.new()
	_entrenador.text = tr("MENU_ENTRENADOR")
	_entrenador.tooltip_text = tr("AJ_HABLAR_CALIDAD_NOTA")
	_entrenador.button_pressed = int(Ajustes.leer("hablar_calidad")) > 0
	_entrenador.toggled.connect(func(activo: bool) -> void:
		Sonido.tocar("ui_clic")
		Ajustes.poner("hablar_calidad", 2 if activo else 0))
	columna.add_child(_entrenador)
	var empezar: Button = Estilo.boton_principal(tr("EMPEZAR"), func() -> void: _lanzar(_modo))
	empezar.custom_minimum_size.y = 54
	columna.add_child(empezar)
	_zona.add_child(Estilo.boton(tr("VOLVER"), _mostrar_principal))
	_refrescar()
	_compactar()
	Estilo.enfocar(empezar)


## Una fila con su nombre y un desplegable; al elegir avisa con el indice y se repinta lo que dependa de ello.
func _fila_de_opciones(columna: VBoxContainer, nombre: String, claves: Array[String], elegida: int, al_elegir: Callable) -> Control:
	var opciones: OptionButton = OptionButton.new()
	for clave: String in claves:
		opciones.add_item(tr(clave))
	opciones.select(maxi(0, elegida))
	opciones.item_selected.connect(func(i: int) -> void:
		al_elegir.call(i)
		_refrescar())
	var fila: Control = Estilo.fila(nombre, opciones, 230)
	columna.add_child(fila)
	return fila


## Lo que se manda a la partida con lo elegido en "Partida nueva".
func configuracion(modo: String, color: int) -> Dictionary:
	var config: Dictionary = {"modo": modo, "nivel": _nivel, "color": color, "ritmo": _ritmo}
	if not _variante.is_empty():
		config["variante"] = _variante
	if _variante == "960":
		config["numero960"] = randi() % 960
	if not _reloj_modo.is_empty() and _fila_reloj.visible:
		config["reloj_modo"] = _reloj_modo
	if not _ventaja.is_empty() and _fila_ventaja.visible:
		config["ventaja"] = _ventaja
	return config


## Bala, relampago, rapida o clasica segun lo que dura la partida (inicial + 40 jugadas de incremento).
static func _categoria(ritmo: String) -> String:
	var partes: PackedStringArray = ritmo.split("+")
	var segundos: int = partes[0].to_int() * 60 + 40 * partes[1].to_int()
	if segundos < 180:
		return "RITMO_BALA"
	if segundos < 480:
		return "RITMO_RELAMPAGO"
	if segundos < 1500:
		return "RITMO_RAPIDA"
	return "RITMO_CLASICA"


func _refrescar() -> void:
	if _texto_nivel == null or not is_instance_valid(_texto_nivel):
		return
	_fila_nivel.visible = _modo == "bot"
	_entrenador.visible = _modo == "bot"
	# El Armagedon trae su propio reloj; la forma de sumar tiempo solo cuenta si el ritmo suma algo.
	_fila_ritmo.visible = _variante != "armagedon"
	_fila_reloj.visible = _variante != "armagedon" and "+" in _ritmo and _ritmo.get_slice("+", 1).to_int() > 0
	_fila_ventaja.visible = _modo == "bot" and not _variante in ["960", "armagedon"]
	var nota: String = ""
	match _variante:
		"960":
			nota = tr("MODO_NOTA_960")
		"cerebro":
			nota = tr("MODO_NOTA_CEREBRO_BOT") if _modo == "bot" else tr("MODO_NOTA_CEREBRO_AMIGO")
		"armagedon":
			nota = tr("MODO_NOTA_ARMAGEDON")
	if nota.is_empty() and _fila_reloj.visible and not _reloj_modo.is_empty():
		nota = tr("RELOJ_NOTA_" + _reloj_modo.to_upper())
	_nota_modo.text = nota
	_nota_modo.visible = not nota.is_empty()
	var tramo: String = "TRAMO_1" if _nivel <= 3 else ("TRAMO_2" if _nivel <= 6 else ("TRAMO_3" if _nivel <= 8 else "TRAMO_4"))
	_texto_nivel.text = "%s  ·  %s" % [tr("NIVEL_DEL_BOT") % [_nivel, Nivel.cuantos()], tr(tramo)]
	# La fuerza medida de ese nivel en el torneo de calibracion, con su margen (el 10 queda fuera de la escala).
	var medida: Dictionary = Calibracion.de_nivel(_nivel)
	if not medida.is_empty():
		_texto_nivel.text += "\n" + tr("NIVEL_MEDIDO") % Calibracion.texto(medida)
	elif _nivel == Nivel.cuantos() and Calibracion.hay():
		_texto_nivel.text += "\n" + tr("NIVEL_SIN_MEDIDA")
	_texto_nivel.tooltip_text = tr("NIVEL_MEDIDO_AYUDA")
	_texto_nivel.mouse_filter = Control.MOUSE_FILTER_STOP


func _lanzar(modo: String) -> void:
	Ajustes.poner("nivel", _nivel)
	Ajustes.poner("ritmo", _ritmo)
	Ajustes.poner("color", _color)
	var color: int = _color
	if color == 2:
		color = randi() % 2
	jugar.emit(configuracion(modo, color))
