class_name PantallaPartida
extends Control
## La partida en vivo: tablero, relojes, lista de jugadas y botones. Contra el bot o con un amigo en el mismo PC.
## La partida a medias se guarda tras cada jugada (user://en_curso.json): cerrar el programa no la pierde.

signal salir
signal revisar(partida: Partida)
signal partida_terminada(partida: Partida, color: int)

const VALOR: Array[int] = [0, 1, 3, 3, 5, 9, 0]
## Figuras de contorno: las rellenas (♟) Windows las pinta como emoji de colores.
const FIGURAS: String = " ♙♘♗♖♕"

## Tiempo minimo con que sigue quien deshace una jugada despues de perder por tiempo (solo partidas amistosas).
const TIEMPO_TRAS_DESHACER_MS: int = 30000
var config: Dictionary = {"modo": "bot", "nivel": 3, "color": 0, "ritmo": "10+0"}
## Si trae datos (los de en_curso.json), la partida sigue donde se dejo en vez de empezar de cero.
var reanudar: Dictionary = {}
## El programa se esta cerrando (lo pone la raiz justo antes de cerrar el motor): ya no se revive nada.
var cerrando: bool = false
var _tarea_guardado: int = -1
var _datos_guardado: Dictionary = {}
var _guardado_correcto: bool = true
var motor: MotorUci
var partida: Partida
var reloj: Reloj
var tablero: Tablero
var _marco: Control
var _relojes: Array[Label] = [null, null]
var _nombres: Array[Label] = [null, null]
var _capturas: Array[Label] = [null, null]
var _lista: RichTextLabel
var _estado: Label
var _apertura: Label
var _apertura_en: int = -1
var _entrada: LineEdit
var _boton_tablas: Button
var _boton_deshacer: Button
var _boton_rendirse: Button
var _final: PanelContainer
var _texto_final: Label
var _detalle_final: Label
var _dialogo: PanelContainer
var _texto_dialogo: Label
var _botones_dialogo: HBoxContainer
var _candidatas: Dictionary = {}
## Lo ultimo que el bot penso de su propia posicion: {"cp"} o {"mate"}. Decide si acepta tablas.
var _juicio_bot: Dictionary = {}
var _oferta_en: int = -100
var _aviso: String = ""
var _turno_bot: int = 0
var _pensando_desde: int = 0
var _latido: float = 0.0
var _azar: RandomNumberGenerator = RandomNumberGenerator.new()
var _narrador: Narrador = Narrador.new()
var _comentario: Label
var _comentario_en: int = -100
var _redactor: Redactor
## Si se espera la frase del redactor (el redactor ya descarta por su cuenta las de pedidos viejos).
var _espera_redactor: bool = false
## El entrenador (avisa la calidad de cada jugada). Solo existe en partidas de practica con la ayuda encendida.
var _entrenador: Entrenador
var _ayuda: Label
var _juicio: Label
var _boton_hablar: Button
var _boton_vista: Button
## El rival de la escalera (vacio contra el bot generico): su motor propio si juega con Maia, lo que la red opina
## de cada jugada, su retrato y lo ultimo que dijo.
var _rival: Dictionary = {}
var _motor_rival: MotorUci
## Cuantas veces se ha vuelto a arrancar Stockfish en esta partida, y si ya se dio por perdido.
var _arranques_motor: int = 0
var _motor_perdido: bool = false
## Fraccion de milisegundo que todavia no se le ha descontado al reloj.
var _resto_reloj: float = 0.0
## El perfil de "Bot Juan" cuando el rival es el (vacio con cualquier otro).
var _perfil_juan: Dictionary = {}
## Mano y cerebro: el recuadro donde el cerebro dice la pieza, y si se espera a que el motor (el cerebro) conteste.
var _rotulo_modo: Label
var _caja_cerebro: PanelContainer
var _texto_cerebro: Label
var _botones_cerebro: Array[Button] = []
var _esperando_cerebro: bool = false
var _politica: Dictionary = {}
var _caja_rival: PanelContainer
var _retratos: Array[Retrato] = [null, null]
var _retrato: Retrato
var _frase: Label
var _presentacion: PanelContainer
var _retrato_presentacion: Retrato
var _nombre_presentacion: Label
var _nivel_presentacion: Label
var _frase_presentacion: Label
var _tiempo_presentacion: Timer
var _ultima_frase_rival: String = ""
var _animo_en: int = -100
var _sello: Label
var _anotada: bool = false
var _luz: ColorRect
var _luz_cambio: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_azar.randomize()
	_redactor = Redactor.new()
	add_child(_redactor)
	_redactor.listo.connect(_al_redactar)
	var fila: HBoxContainer = HBoxContainer.new()
	fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fila.add_theme_constant_override("separation", 0)
	add_child(fila)
	_marco = Control.new()
	_marco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marco.resized.connect(_acomodar)
	fila.add_child(_marco)
	tablero = Tablero3D.crear()
	_marco.add_child(tablero)
	tablero.jugada_elegida.connect(_al_elegir)
	# La lampara de la sala: un tinte muy tenue sobre el tablero que acompana la partida (src/ui/ambiente.gd).
	_luz = ColorRect.new()
	_luz.color = Color.TRANSPARENT
	_luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_luz.z_index = 60
	_marco.add_child(_luz)

	var lateral: PanelContainer = PanelContainer.new()
	lateral.custom_minimum_size.x = 400
	lateral.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PANEL, 0, Color.TRANSPARENT, 20))
	fila.add_child(lateral)
	var columna: VBoxContainer = VBoxContainer.new()
	columna.add_theme_constant_override("separation", 12)
	lateral.add_child(columna)
	_jugador(columna, 1)
	# La voz lleva subtitulo propio; el retrato permanece junto al reloj de su color.
	_caja_rival = PanelContainer.new()
	_caja_rival.add_theme_stylebox_override("panel", Estilo.caja(Color(Estilo.PANEL_CLARO, 0.55), 10, Color.TRANSPARENT, 10))
	_caja_rival.visible = false
	columna.add_child(_caja_rival)
	_frase = Label.new()
	_frase.add_theme_font_override("font", Estilo.serif())
	_frase.add_theme_font_size_override("font_size", 17)
	_frase.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_frase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frase.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_frase.custom_minimum_size.y = 25
	_caja_rival.add_child(_frase)
	# Partida que cuenta para el nivel: se dice arriba, igual que la ayuda (y nunca van juntas).
	_sello = Label.new()
	_sello.text = tr("PARTIDA_CLASIFICADA")
	_sello.add_theme_font_size_override("font_size", 14)
	_sello.add_theme_color_override("font_color", Estilo.ORO)
	_sello.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sello.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sello.visible = false
	columna.add_child(_sello)
	# El modo de juego, cuando no es la partida clasica (Chess960, Armagedon, ventaja...).
	_rotulo_modo = Label.new()
	_rotulo_modo.add_theme_font_size_override("font_size", 14)
	_rotulo_modo.add_theme_color_override("font_color", Estilo.ORO)
	_rotulo_modo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo_modo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rotulo_modo.visible = false
	columna.add_child(_rotulo_modo)
	# Mano y cerebro: lo que dice el cerebro y, entre dos personas, los botones para decirlo.
	_caja_cerebro = PanelContainer.new()
	_caja_cerebro.add_theme_stylebox_override("panel", Estilo.caja(Color(Estilo.PANEL_CLARO, 0.55), 10, Color(Estilo.ORO, 0.35), 10))
	_caja_cerebro.visible = false
	columna.add_child(_caja_cerebro)
	var columna_cerebro: VBoxContainer = VBoxContainer.new()
	columna_cerebro.add_theme_constant_override("separation", 8)
	_caja_cerebro.add_child(columna_cerebro)
	_texto_cerebro = Label.new()
	_texto_cerebro.add_theme_font_override("font", Estilo.serif())
	_texto_cerebro.add_theme_font_size_override("font_size", 19)
	_texto_cerebro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_cerebro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna_cerebro.add_child(_texto_cerebro)
	var fila_cerebro: GridContainer = GridContainer.new()
	fila_cerebro.columns = 3
	fila_cerebro.add_theme_constant_override("h_separation", 6)
	fila_cerebro.add_theme_constant_override("v_separation", 6)
	columna_cerebro.add_child(fila_cerebro)
	for tipo: int in range(1, 7):
		var boton_pieza: Button = Estilo.boton(tr("PIEZA_%d" % tipo), _decir_pieza.bind(tipo))
		boton_pieza.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton_pieza.add_theme_font_size_override("font_size", 15)
		fila_cerebro.add_child(boton_pieza)
		_botones_cerebro.append(boton_pieza)
	# Cuando hay ayuda en la partida se dice con todas las letras, arriba y todo el tiempo.
	_ayuda = Label.new()
	_ayuda.text = tr("AYUDA_ACTIVA")
	_ayuda.add_theme_font_size_override("font_size", 14)
	_ayuda.add_theme_color_override("font_color", Color("1a130d"))
	_ayuda.add_theme_stylebox_override("normal", Estilo.caja(Estilo.ORO, 6, Color.TRANSPARENT, 6))
	_ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ayuda.visible = false
	columna.add_child(_ayuda)
	_juicio = Label.new()
	_juicio.add_theme_font_size_override("font_size", 17)
	_juicio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_juicio.visible = false
	columna.add_child(_juicio)
	_estado = Label.new()
	_estado.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado.custom_minimum_size.y = 26
	columna.add_child(_estado)
	_apertura = Label.new()
	_apertura.add_theme_color_override("font_color", Color(Estilo.ORO, 0.85))
	_apertura.add_theme_font_size_override("font_size", 15)
	_apertura.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apertura.custom_minimum_size.y = 22
	columna.add_child(_apertura)
	# El narrador: una frase de vez en cuando, en la letra del titulo. Reserva su alto para que nada salte.
	_comentario = Label.new()
	_comentario.add_theme_font_override("font", Estilo.serif())
	_comentario.add_theme_font_size_override("font_size", 18)
	_comentario.add_theme_color_override("font_color", Estilo.TEXTO)
	_comentario.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_comentario.custom_minimum_size.y = 50
	_comentario.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	columna.add_child(_comentario)
	_lista = RichTextLabel.new()
	_lista.bbcode_enabled = true
	_lista.scroll_following = true
	_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista.focus_mode = Control.FOCUS_NONE
	## Al menos dos renglones de jugadas, tambien en una ventana de 720 de alto.
	_lista.custom_minimum_size.y = 48
	columna.add_child(_lista)
	_entrada = LineEdit.new()
	_entrada.placeholder_text = tr("ESCRIBE_JUGADA")
	_entrada.tooltip_text = tr("ESCRIBE_JUGADA_AYUDA")
	_entrada.max_length = 8
	_entrada.text_submitted.connect(_al_escribir)
	columna.add_child(_entrada)
	var botones: GridContainer = GridContainer.new()
	botones.columns = 2
	botones.add_theme_constant_override("h_separation", 8)
	botones.add_theme_constant_override("v_separation", 8)
	columna.add_child(botones)
	_boton_deshacer = Estilo.boton(tr("DESHACER"), _deshacer)
	_boton_tablas = Estilo.boton(tr("OFRECER_TABLAS"), _tablas)
	_boton_rendirse = Estilo.boton(tr("RENDIRSE"), _pedir_rendicion)
	for boton: Button in [_boton_deshacer, _boton_tablas, Estilo.boton(tr("GIRAR"), _girar), _boton_rendirse]:
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		botones.add_child(boton)
	# Boton rapido de la voz: voz y texto, solo texto o silencio total, sin salir de la partida.
	var pie: HBoxContainer = HBoxContainer.new()
	pie.add_theme_constant_override("separation", 8)
	columna.add_child(pie)
	_boton_hablar = Estilo.boton("", func() -> void:
		Hablar.siguiente_general()
		_aplicar_hablar())
	_boton_hablar.tooltip_text = tr("HABLAR_AYUDA")
	var menu: Button = Estilo.boton(tr("MENU"), func() -> void: salir.emit())
	# 2D o 3D sin salir de la partida: el ajuste es el mismo de la pantalla de ajustes.
	_boton_vista = Estilo.boton(_texto_vista(), func() -> void: Ajustes.poner("vista_3d", not bool(Ajustes.leer("vista_3d"))))
	_boton_vista.tooltip_text = tr("VISTA_AYUDA")
	for boton: Button in [_boton_hablar, _boton_vista, menu]:
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pie.add_child(boton)
	_jugador(columna, 0)
	_crear_presentacion()
	_crear_final()
	_crear_dialogo()
	Voz.voz_iniciada.connect(_al_hablar_rival)
	Voz.voz_solo_texto.connect(_al_faltar_voz_rival)
	Ajustes.cambiado.connect(_al_cambiar_ajuste)
	empezar(config, reanudar)


func _al_cambiar_ajuste(clave: String) -> void:
	if clave == "vista_3d":
		_cambiar_vista()
		return
	tablero.aplicar_ajustes()
	if clave.begins_with("hablar"):
		_aplicar_hablar()
	_refrescar()


## El boton rapido muestra como esta el mando general; al bajar a solo texto o a silencio se calla lo que sonaba.
func _aplicar_hablar() -> void:
	_boton_hablar.text = tr("HABLAR_%d" % Hablar.general())
	if not Hablar.texto("narrador"):
		_comentario.text = ""
		_espera_redactor = false
	if _juicio != null and not Hablar.texto("calidad"):
		_juicio.visible = false
	if _frase != null and not Hablar.texto("rival"):
		_frase.text = ""
		_frase_presentacion.text = ""
	if _retrato != null and not Hablar.voz("rival"):
		_retrato.resplandecer(0.0)
		_retrato_presentacion.resplandecer(0.0)
	_caja_rival.visible = not _frase.text.is_empty()


func _exit_tree() -> void:
	guardar_en_curso()
	Voz.callar()
	_soltar_entrenador()
	_turno_bot += 1
	_soltar_motor_rival()
	Musica.animar(0.0)
	if motor != null:
		motor.detener()
	Engine.time_scale = 1.0


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		if _dialogo.visible:
			_cerrar_dialogo()
		else:
			# Escape (o el boton de cancelar del mando) devuelve el foco al tablero: las flechas vuelven a mover el cursor.
			tablero.tomar_foco()


func _jugador(padre: Control, color: int) -> void:
	var caja: PanelContainer = PanelContainer.new()
	caja.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PANEL_CLARO, 10, Color.TRANSPARENT, 14))
	padre.add_child(caja)
	var fila: HBoxContainer = HBoxContainer.new()
	caja.add_child(fila)
	var retrato: Retrato = Retrato.new(52.0)
	retrato.name = "retrato_rival"
	retrato.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	retrato.hide()
	fila.add_child(retrato)
	_retratos[color] = retrato
	var datos: VBoxContainer = VBoxContainer.new()
	datos.add_theme_constant_override("separation", 0)
	datos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(datos)
	var nombre: Label = Estilo.titulo("", 22)
	nombre.clip_text = true
	datos.add_child(nombre)
	var capturas: Label = Label.new()
	capturas.add_theme_font_size_override("font_size", 25)
	capturas.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	capturas.custom_minimum_size.y = 24
	datos.add_child(capturas)
	var tiempo: Label = Label.new()
	tiempo.add_theme_font_override("font", Estilo.numeros())
	tiempo.add_theme_font_size_override("font_size", 34)
	fila.add_child(tiempo)
	_nombres[color] = nombre
	_relojes[color] = tiempo
	_capturas[color] = capturas
	caja.set_meta("color", color)
	caja.name = "jugador%d" % color


## La presentacion se ve al empezar y no roba foco ni interrumpe los relojes o las jugadas.
func _crear_presentacion() -> void:
	_presentacion = PanelContainer.new()
	_presentacion.name = "presentacion_rival"
	_presentacion.z_index = 65
	_presentacion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_presentacion.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PANEL, 12, Color(Estilo.ORO, 0.6), 16))
	_presentacion.hide()
	_marco.add_child(_presentacion)
	var fila: HBoxContainer = HBoxContainer.new()
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_theme_constant_override("separation", 16)
	_presentacion.add_child(fila)
	_retrato_presentacion = Retrato.new(118.0)
	_retrato_presentacion.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_retrato_presentacion.destacado = true
	fila.add_child(_retrato_presentacion)
	var textos: VBoxContainer = VBoxContainer.new()
	textos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	textos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(textos)
	_nombre_presentacion = Estilo.titulo("", 27)
	textos.add_child(_nombre_presentacion)
	_nivel_presentacion = Label.new()
	_nivel_presentacion.add_theme_color_override("font_color", Estilo.ORO)
	textos.add_child(_nivel_presentacion)
	_frase_presentacion = Label.new()
	_frase_presentacion.add_theme_font_override("font", Estilo.serif())
	_frase_presentacion.add_theme_font_size_override("font_size", 18)
	_frase_presentacion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_frase_presentacion.custom_minimum_size.x = 220.0
	textos.add_child(_frase_presentacion)
	_tiempo_presentacion = Timer.new()
	_tiempo_presentacion.one_shot = true
	_tiempo_presentacion.ignore_time_scale = true
	_tiempo_presentacion.timeout.connect(_presentacion.hide)
	_presentacion.add_child(_tiempo_presentacion)


func _cartel() -> PanelContainer:
	var cartel: PanelContainer = PanelContainer.new()
	cartel.visible = false
	# Las piezas usan z_index: el cartel va por encima de todas.
	cartel.z_index = 100
	cartel.add_theme_stylebox_override("panel", Estilo.caja(Color(Estilo.PANEL, 0.97), 14, Estilo.ORO, 28))
	_marco.add_child(cartel)
	return cartel


var _boton_revisar: Button


func _crear_final() -> void:
	_final = _cartel()
	var columna: VBoxContainer = VBoxContainer.new()
	columna.add_theme_constant_override("separation", 12)
	_final.add_child(columna)
	_texto_final = Estilo.titulo("", 40, Estilo.ORO)
	_texto_final.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(_texto_final)
	_detalle_final = Label.new()
	_detalle_final.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(_detalle_final)
	var fila: HBoxContainer = HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 10)
	columna.add_child(fila)
	_boton_revisar = Estilo.boton_principal(tr("REVISAR_PARTIDA"), func() -> void: revisar.emit(partida))
	fila.add_child(_boton_revisar)
	fila.add_child(Estilo.boton(tr("REVANCHA"), func() -> void: empezar(config)))
	fila.add_child(Estilo.boton(tr("MENU"), func() -> void: salir.emit()))
	_encadenar_foco(fila, false)


func _crear_dialogo() -> void:
	_dialogo = _cartel()
	var columna: VBoxContainer = VBoxContainer.new()
	columna.add_theme_constant_override("separation", 16)
	_dialogo.add_child(columna)
	_texto_dialogo = Estilo.titulo("", 26)
	_texto_dialogo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(_texto_dialogo)
	_botones_dialogo = HBoxContainer.new()
	_botones_dialogo.alignment = BoxContainer.ALIGNMENT_CENTER
	_botones_dialogo.add_theme_constant_override("separation", 10)
	columna.add_child(_botones_dialogo)


## Los botones de un cartel van sobre el tablero, y el tablero (que tambien recibe el foco, para jugar con teclado o
## mando) los envuelve: al buscar «el de la izquierda», el motor elegia el tablero y no el boton de al lado, y con
## mando no se llegaba de «Seguir jugando» a «Si, me rindo». Aqui se dice a mano quien esta junto a quien.
## "cerrado": el foco no sale de la fila (una pregunta que hay que contestar).
func _encadenar_foco(fila: Container, cerrado: bool) -> void:
	var botones: Array[Control] = []
	for hijo: Node in fila.get_children():
		if hijo is Control and (hijo as Control).focus_mode != Control.FOCUS_NONE and not hijo.is_queued_for_deletion():
			botones.append(hijo)
	for i: int in botones.size():
		var boton: Control = botones[i]
		var yo: NodePath = boton.get_path_to(boton)
		if i > 0:
			boton.focus_neighbor_left = boton.get_path_to(botones[i - 1])
		elif cerrado:
			boton.focus_neighbor_left = yo
		if i < botones.size() - 1:
			boton.focus_neighbor_right = boton.get_path_to(botones[i + 1])
		elif cerrado:
			boton.focus_neighbor_right = yo
		if cerrado:
			boton.focus_neighbor_top = yo
			boton.focus_neighbor_bottom = yo
			boton.focus_previous = boton.get_path_to(botones[posmod(i - 1, botones.size())])
			boton.focus_next = boton.get_path_to(botones[(i + 1) % botones.size()])


## Pregunta de si o no sobre el tablero. Mientras esta abierta no se puede mover.
func _preguntar(texto: String, texto_si: String, texto_no: String, al_si: Callable, al_no: Callable = Callable()) -> void:
	_texto_dialogo.text = texto
	Estilo.vaciar(_botones_dialogo)
	var si: Button = Estilo.boton_principal(texto_si, func() -> void:
		_cerrar_dialogo()
		al_si.call())
	var no: Button = Estilo.boton(texto_no, func() -> void:
		_cerrar_dialogo()
		if al_no.is_valid():
			al_no.call())
	_botones_dialogo.add_child(si)
	_botones_dialogo.add_child(no)
	_encadenar_foco(_botones_dialogo, true)
	_dialogo.visible = true
	tablero.interactivo = false
	_acomodar()
	Estilo.enfocar(no)


func _cerrar_dialogo() -> void:
	_dialogo.visible = false
	tablero.interactivo = not partida.terminada()


func _texto_vista() -> String:
	return tr("VISTA_2D") if bool(Ajustes.leer("vista_3d")) else tr("VISTA_3D")


## Cambia el tablero por el de la otra vista con la partida tal cual. Si se esta animando una jugada (o cae el rey),
## espera a que acabe: el tablero viejo no se suelta a medias.
func _cambiar_vista() -> void:
	if _boton_vista != null:
		_boton_vista.text = _texto_vista()
	while is_inside_tree() and tablero.ocupado_del_todo():
		await get_tree().process_frame
	var quiere: bool = bool(Ajustes.leer("vista_3d"))
	if not is_inside_tree() or Tablero3D.es_3d(tablero) == quiere:
		return
	tablero = Tablero3D.reemplazar(tablero, quiere)
	_acomodar()
	if partida != null:
		_ambientar()


func _acomodar() -> void:
	var disponible: Vector2 = Tablero.hueco_de(_marco, size)
	var lado: float = floorf(minf(disponible.x, disponible.y) * 0.86 / 8.0) * 8.0
	tablero.cambiar_lado(maxf(240.0, lado))
	tablero.position = ((disponible - Vector2(tablero.lado, tablero.lado)) * 0.5).floor()
	if _luz != null:
		_luz.position = tablero.position
		_luz.size = Vector2(tablero.lado, tablero.lado)
		# En 3D el tinte no va encima (se veria su rectangulo): lo lleva la lampara de la escena.
		_luz.visible = not Tablero3D.es_3d(tablero)
	for cartel: PanelContainer in [_final, _dialogo]:
		cartel.reset_size()
		cartel.position = Vector2((disponible.x - cartel.size.x) * 0.5, tablero.position.y + tablero.lado * 0.62).floor()
	if _presentacion != null:
		_presentacion.reset_size()
		_presentacion.position = Vector2((disponible.x - _presentacion.size.x) * 0.5, maxf(10.0, tablero.position.y - 20.0)).floor()


# --- Empezar y terminar ---------------------------------------------------------------------------------------------

func empezar(nueva: Dictionary, guardada: Dictionary = {}) -> void:
	config = nueva
	# Una partida nueva (o la revancha) empieza con motor: la marca solo vale para la partida en que se perdio.
	if guardada.is_empty():
		config.erase("sin_motor")
	_turno_bot += 1
	Engine.time_scale = 1.0
	var salida: Dictionary = Modos.salida(config)
	partida = Partida.nueva(str(salida["fen"]), bool(salida["es_960"]))
	_esperando_cerebro = false
	_arranques_motor = 0
	# Una partida que ya quedo como tablero libre se reanuda igual: el bot no vuelve a media partida.
	_motor_perdido = bool(config.get("sin_motor", false))
	if partida == null:
		# Una posicion de arranque mal escrita no puede tumbar la pantalla: se empieza la clasica.
		partida = Partida.nueva()
	var contra_bot: bool = config["modo"] == "bot"
	var color_humano: int = int(config["color"])
	var fecha: Dictionary = Time.get_datetime_dict_from_system()
	_rival = Rivales.por_id(str(config.get("rival", ""))) if contra_bot else {}
	_perfil_juan = {}
	if contra_bot and str(config.get("rival", "")) == BotJuan.ID:
		# Bot Juan: su nivel es el del dueno hoy y juega con el perfil de sus partidas.
		_rival = BotJuan.rival(str(config["ritmo"]), Repaso.hoy())
		_perfil_juan = BotJuan.perfil()
		config["nivel"] = int(_rival["nivel"])
	_anotada = false
	if not _rival.is_empty():
		config["nivel"] = int(_rival["nivel"])
	var nombre_bot: String = str(_rival["nombre"]) if not _rival.is_empty() else tr("BOT_NIVEL") % int(config["nivel"])
	partida.etiquetas = {
		"Event": "OCTAVA", "Site": "OCTAVA", "Round": "-",
		"Date": "%04d.%02d.%02d" % [fecha["year"], fecha["month"], fecha["day"]],
		"White": tr("JUGADOR") if not contra_bot or color_humano == 0 else nombre_bot,
		"Black": tr("JUGADOR_2") if not contra_bot else (tr("JUGADOR") if color_humano == 1 else nombre_bot),
	}
	if Modos.es_armagedon(config):
		partida.etiquetas["Event"] = "OCTAVA (Armageddon)"
	if bool(config.get("sin_motor", false)):
		_sin_rival_en_el_pgn()
	reloj = Modos.reloj(config)
	_rotulo_modo.text = _texto_del_modo()
	_rotulo_modo.visible = not _rotulo_modo.text.is_empty()
	if reloj.modo != Reloj.Modo.SIN_RELOJ:
		partida.etiquetas["TimeControl"] = "%d+%d" % [reloj.restante_ms[0] / 1000, reloj.incremento_ms[0] / 1000]
	_aviso = ""
	_oferta_en = -100
	Voz.callar()
	_callar()
	if not guardada.is_empty():
		_restaurar(guardada)
	_preparar_ayuda()
	_nombres[0].text = str(partida.etiquetas["White"])
	_nombres[1].text = str(partida.etiquetas["Black"])
	tablero.mueve_humano = [not contra_bot or color_humano == 0, not contra_bot or color_humano == 1]
	if _motor_perdido:
		tablero.mueve_humano = [true, true]
	tablero.orientacion = color_humano if contra_bot else 0
	if not contra_bot and bool(Ajustes.leer("giro_auto")):
		tablero.orientacion = partida.turno()
	tablero.interactivo = true
	tablero.poner(partida.posicion, partida.jugadas[partida.jugadas.size() - 1] if not partida.jugadas.is_empty() else 0)
	tablero.tomar_foco()
	_final.visible = false
	_dialogo.visible = false
	_candidatas.clear()
	_juicio_bot = {}
	_preparar_rival(guardada.is_empty())
	if contra_bot and _motor_rival == null:
		_usar_stockfish()
	_sello.visible = clasificada()
	_aplicar_hablar()
	Sonido.tocar("inicio")
	if guardada.is_empty():
		Guardado.borrar(_ruta_en_curso())
	_refrescar()
	_acomodar()
	get_viewport().gui_release_focus.call_deferred()
	_si_toca_bot()


## Si la partida cuenta para el nivel del jugador: sin deshacer y sin ninguna ayuda.
func clasificada() -> bool:
	return config["modo"] == "bot" and bool(config.get("clasificada", false)) and str(config.get("rival", "")) != BotJuan.ID \
		and not bool(config.get("sin_motor", false))


## Si de verdad hay un bot al otro lado: la partida es contra el bot y no se quedo sin motor (entonces es un
## tablero libre: rendirse, tablas y deshacer valen como entre dos personas).
func hay_bot() -> bool:
	return config["modo"] == "bot" and not _motor_perdido


## El motor que mueve por el rival: el suyo (Maia) si lo tiene; si no, el Stockfish comun.
func _motor_bot() -> MotorUci:
	return _motor_rival if _motor_rival != null else motor


func _usar_stockfish() -> void:
	if motor == null:
		return
	if not motor.info.is_connected(_al_info):
		motor.info.connect(_al_info)
		motor.mejor_jugada.connect(_al_mejor)
	Nivel.configurar(motor, int(config["nivel"]))
	# Siempre se dice: tras una partida de Chess960 el motor tiene que volver a las reglas clasicas del enroque.
	motor.opcion("UCI_Chess960", partida.posicion.ajedrez960)
	motor.nueva_partida()


## Stockfish se cerro a media partida: se arranca de nuevo (como mucho dos veces por partida) y se deja como estaba.
func _levantar_motor() -> bool:
	if motor == null or _arranques_motor >= 2:
		return false
	_arranques_motor += 1
	motor.cerrar()
	if not motor.iniciar(Motores.stockfish()):
		return false
	@warning_ignore("integer_division")
	motor.opcion("Threads", clampi(OS.get_processor_count() / 2, 1, 8))
	motor.opcion("Hash", 128)
	_usar_stockfish()
	return true


func _soltar_motor_rival() -> void:
	if _motor_rival != null:
		_motor_rival.cerrar()
		_motor_rival = null


## Deja listo al rival de la escalera: su retrato, su saludo y, si juega con Maia, su propio motor (Lc0 con la
## red de su nivel, programa aparte). Si Lc0 no arranca, juega con Stockfish limitado.
func _preparar_rival(saluda: bool) -> void:
	_soltar_motor_rival()
	_politica.clear()
	_presentacion.hide()
	_tiempo_presentacion.stop()
	_caja_rival.hide()
	_frase.text = ""
	_ultima_frase_rival = ""
	_animo_en = -100
	for retrato: Retrato in _retratos:
		retrato.hide()
		retrato.resplandecer(0.0)
	if _rival.is_empty() or _motor_perdido:
		return
	_retrato = _retratos[1 - int(config["color"])]
	_retrato.rival = _rival
	_retrato.animo = Retrato.Animo.NEUTRO
	_retrato.show()
	# En Chess960 el rival juega con Stockfish limitado: las redes Maia aprendieron solo de partidas clasicas.
	if Rivales.usa_maia(_rival) and not partida.posicion.ajedrez960:
		_motor_rival = MotorUci.new()
		if _motor_rival.iniciar(Motores.lc0(), PackedStringArray(["--weights=" + Motores.red_maia(int(_rival["maia"]))])):
			_motor_rival.opcion("Threads", 1)
			_motor_rival.opcion("VerboseMoveStats", true)
			_motor_rival.info.connect(_al_info)
			_motor_rival.mejor_jugada.connect(_al_mejor)
			_motor_rival.aviso.connect(_al_aviso)
			_motor_rival.caido.connect(_al_caer_rival)
			_motor_rival.nueva_partida()
		else:
			_motor_rival = null
	if saluda:
		_retrato_presentacion.rival = _rival
		_retrato_presentacion.resplandecer(0.0)
		_nombre_presentacion.text = str(_rival["nombre"])
		_nivel_presentacion.text = tr("RIVAL_PRESENTACION_NIVEL") % int(_rival["nivel"])
		_frase_presentacion.text = ""
		_presentacion.show()
		_tiempo_presentacion.start(4.0)
		_decir_rival("OTRA_VEZ" if MiNivel.se_conocen(str(_rival["id"])) else "SALUDO")


## Lc0 cuenta, jugada por jugada, cuanto la jugaria una persona de ese nivel.
func _al_aviso(texto: String) -> void:
	var dato: Dictionary = Rivales.leer_politica(texto)
	if not dato.is_empty():
		_politica[str(dato["uci"])] = float(dato["p"])


## Si el motor del rival se cae a media partida, sigue Stockfish en su nivel: la partida no se pierde.
func _al_caer_rival() -> void:
	_motor_rival = null
	_usar_stockfish()
	_si_toca_bot()


func es_bot_juan() -> bool:
	return str(_rival.get("id", "")) == BotJuan.ID


## El rival dice algo. Solo lo disparan cosas que se ven (el saludo, un jaque, una captura, el final).
func _decir_rival(momento: String) -> void:
	if _rival.is_empty() or _motor_perdido or not Hablar.texto("rival"):
		return
	var frase: String = Rivales.frase(_rival, momento, _ultima_frase_rival)
	if frase.is_empty() or frase == _ultima_frase_rival:
		return
	_ultima_frase_rival = frase
	# Bot Juan habla como su propio personaje: es el unico que puede llegar a usar la voz del dueno.
	if not Hablar.decir("rival", frase, str(_rival["id"]), str(_rival["voz"])):
		_mostrar_subtitulo_rival(frase)


func _mostrar_subtitulo_rival(frase: String) -> void:
	_frase.text = frase
	_caja_rival.show()
	if _presentacion.visible:
		_frase_presentacion.text = frase


func _al_faltar_voz_rival(texto: String, personaje: String) -> void:
	if not _motor_perdido and personaje == str(_rival.get("id", "")) and Hablar.texto("rival"):
		_mostrar_subtitulo_rival(texto)


func _al_hablar_rival(texto: String, personaje: String, duracion: float) -> void:
	if _rival.is_empty() or _motor_perdido or _retrato == null:
		return
	if personaje != str(_rival["id"]) or not Hablar.voz("rival"):
		_retrato.resplandecer(0.0)
		_retrato_presentacion.resplandecer(0.0)
		return
	_mostrar_subtitulo_rival(texto)
	_retrato.resplandecer(duracion)
	if _presentacion.visible:
		_retrato_presentacion.resplandecer(duracion)


## La cara del rival y sus frases tras una jugada. Mira solo la jugada hecha: si fue captura o jaque y de quien.
func _reaccionar(antes: Posicion, j: int, color: int) -> void:
	if _rival.is_empty() or _motor_perdido or partida.terminada():
		return
	# Ya movio: deja la cara de pensar.
	if _retrato.animo == Retrato.Animo.PENSANDO:
		_retrato.animo = Retrato.Animo.NEUTRO
	var n: int = partida.medias_jugadas()
	# En el enroque la jugada "va" a la casilla de la torre propia: eso no es una captura.
	var capturada: int = 0 if Posicion.es_enroque(j) else Posicion.tipo_de(antes.pieza(Posicion.hacia_de(j)))
	var jaque: bool = partida.posicion.en_jaque(partida.turno())
	if not jaque and capturada < Posicion.CABALLO:
		if n - _animo_en >= 4:
			_retrato.animo = Retrato.Animo.NEUTRO
		return
	var del_rival: bool = not tablero.mueve_humano[color]
	_retrato.animo = Retrato.Animo.CONTENTO if del_rival else (Retrato.Animo.SORPRENDIDO if capturada == Posicion.DAMA else Retrato.Animo.SERIO)
	# No habla en cada jugada: deja pasar unas cuantas entre frase y frase.
	if del_rival and n - _animo_en >= 6:
		_decir_rival("JAQUE" if jaque else "CAPTURA")
		_animo_en = n
	elif n - _animo_en >= 4:
		_animo_en = n - 2


## Al acabar contra un rival de la escalera: su memoria y, si la partida contaba, el nivel del jugador.
## Devuelve lo que se anade al cartel del final.
func _anotar_rival(ganador: int) -> String:
	if _rival.is_empty() or _anotada:
		return ""
	# Si el motor se perdio a media partida, el resto lo movio la persona: no es un resultado contra ese rival.
	if bool(config.get("sin_motor", false)):
		return ""
	_anotada = true
	var id: String = str(_rival["id"])
	var resultado: float = 0.5 if ganador < 0 else (1.0 if ganador == int(config["color"]) else 0.0)
	var ya_vencido: bool = MiNivel.vencido(id)
	MiNivel.anotar_encuentro(id, resultado, clasificada())
	_retrato.animo = Retrato.Animo.NEUTRO if ganador < 0 else (Retrato.Animo.SERIO if resultado >= 1.0 else Retrato.Animo.CONTENTO)
	_decir_rival("TABLAS" if ganador < 0 else ("PIERDE" if resultado >= 1.0 else "GANA"))
	if not clasificada():
		return ""
	var cambio: Dictionary = MiNivel.anotar(MiNivel.ritmo_de(str(config["ritmo"])), id, float(Rivales.elo_de(_rival)), Rivales.desviacion_de(_rival),
		resultado, Repaso.hoy())
	var diferencia: int = int(cambio["despues"]) - int(cambio["antes"])
	var texto: String = tr("NIVEL_CAMBIO") % [int(cambio["antes"]), int(cambio["despues"]),
		("+%d" % diferencia) if diferencia >= 0 else ("−%d" % -diferencia)]
	var premio: String = Rivales.premio_de(id)
	if resultado >= 1.0 and not ya_vencido and not premio.is_empty():
		texto += "\n" + tr("RIV_PREMIO_GANADO") % tr("TABLERO_" + premio.to_upper())
	return texto


## La luz de la sala y el empuje de la musica siguen lo que se ve en el tablero y en el reloj (nunca la evaluacion).
func _ambientar() -> void:
	var restante: int = -1
	if reloj.modo != Reloj.Modo.SIN_RELOJ and reloj.activo >= 0:
		restante = reloj.restante_ms[reloj.activo]
	var ambiente: Dictionary = Ambiente.de(partida, restante)
	var color: Color = Ambiente.luz(ambiente)
	var quieto: bool = bool(Ajustes.leer("sobrio"))
	if quieto:
		color = Color.TRANSPARENT
	Musica.animar(0.0 if quieto else float(ambiente["tension"]))
	tablero.ambientar(color)
	if _luz_cambio != null:
		_luz_cambio.kill()
	if quieto or float(Ajustes.leer("velocidad")) <= 0.0:
		_luz.color = color
		return
	_luz_cambio = create_tween()
	_luz_cambio.tween_property(_luz, "color", color, 1.2).set_trans(Tween.TRANS_SINE)


## Si esta partida lleva ayuda del entrenador: solo contra el bot, solo si NO cuenta para el nivel y solo si el
## jugador encendio los avisos de calidad en Ajustes. En cualquier otra partida no hay ninguna ayuda.
func con_ayuda() -> bool:
	return config["modo"] == "bot" and not clasificada() and Hablar.nivel("calidad") >= Hablar.Nivel.TEXTO


func _preparar_ayuda() -> void:
	_soltar_entrenador()
	_juicio.visible = false
	_ayuda.visible = false
	if not con_ayuda():
		return
	_entrenador = Entrenador.new()
	if not _entrenador.iniciar(Motores.stockfish()):
		_entrenador = null
		return
	_ayuda.visible = true
	_entrenador.juicio.connect(_al_juzgar)
	_entrenador.nueva(partida.fen_inicial, partida.posicion.ajedrez960)
	_entrenador.mirar(_ucis(), false)


func _soltar_entrenador() -> void:
	if _entrenador != null:
		_entrenador.cerrar()
		_entrenador = null


func _ucis() -> PackedStringArray:
	var ucis: PackedStringArray = PackedStringArray()
	var p: Posicion = partida.posicion_inicial()
	for j: int in partida.jugadas:
		ucis.append(Notacion.uci(p, j))
		p.hacer(j)
	return ucis


## El entrenador ya sabe que tan buena fue la jugada de la persona: lo escribe y, si toca, lo dice.
func _al_juzgar(media_jugada: int, clase: int) -> void:
	if media_jugada < 0 or media_jugada >= partida.sans.size() or not Hablar.texto("calidad"):
		return
	var frase: String = Entrenador.frase(clase, Estilo.san_visible(partida.sans[media_jugada]))
	_juicio.text = frase
	_juicio.add_theme_color_override("font_color", Entrenador.color(clase))
	_juicio.visible = true
	Hablar.decir("calidad", frase, "entrenador")


## Vuelve a poner las jugadas, los relojes y los datos de una partida que quedo a medias.
func _restaurar(guardada: Dictionary) -> void:
	for uci: Variant in guardada.get("ucis", []):
		if not partida.jugar_uci(str(uci)):
			break
	var tiempos: Variant = guardada.get("reloj", [])
	if tiempos is Array and (tiempos as Array).size() == 2 and reloj.modo != Reloj.Modo.SIN_RELOJ:
		reloj.restante_ms[0] = int((tiempos as Array)[0])
		reloj.restante_ms[1] = int((tiempos as Array)[1])
		if not partida.jugadas.is_empty() and not partida.terminada():
			## Las partidas guardadas antes de registrar el extra empiezan con el extra completo.
			var extra: Variant = guardada.get("reloj_extra_usado_ms", 0)
			reloj.iniciar(partida.turno(), int(extra) if extra is int or extra is float else 0)
	var comentarios: Variant = guardada.get("comentarios", {})
	if comentarios is Dictionary:
		for clave: Variant in comentarios:
			partida.comentarios[int(str(clave))] = str((comentarios as Dictionary)[clave])
	var fecha: String = str(guardada.get("fecha", ""))
	if not fecha.is_empty():
		partida.etiquetas["Date"] = fecha
	# La espera entre dos ofertas de tablas tambien se conserva: cerrar y abrir no sirve para insistir.
	_oferta_en = int(guardada.get("oferta_en", -100))
	_aviso = tr("PARTIDA_REANUDADA")


## Deja en disco la partida a medias (o borra el archivo si ya no hay nada que continuar).
## Devuelve falso si el disco no dejo escribir (lleno, sin permiso): quien llama se lo dice al jugador.
func guardar_en_curso() -> bool:
	_esperar_guardado()
	_datos_guardado = {}
	if partida == null:
		return true
	if partida.terminada() and bool(config.get("guia", false)):
		return true
	if partida.terminada() or partida.jugadas.is_empty():
		Guardado.borrar(_ruta_en_curso())
		return true
	return Guardado.escribir_json(_ruta_en_curso(), _captura_guardado())


func _captura_guardado() -> Dictionary:
	var comentarios: Dictionary = {}
	for clave: Variant in partida.comentarios:
		comentarios[str(clave)] = partida.comentarios[clave]
	return {
		"version": 1,
		"oferta_en": _oferta_en,
		"config": config.duplicate(true),
		"ucis": Array(_ucis()),
		"reloj": [reloj.restante_ms[0], reloj.restante_ms[1]],
		"reloj_extra_usado_ms": reloj.extra_usado(),
		"comentarios": comentarios,
		"fecha": str(partida.etiquetas.get("Date", "")),
	}


## Solo un escritor por partida. Si llegan varias jugadas, se conserva la captura mas reciente.
func _guardar_al_mover() -> void:
	if partida.terminada():
		return
	_datos_guardado = _captura_guardado()
	_revisar_guardado()


func _revisar_guardado() -> void:
	if _tarea_guardado != -1:
		if not WorkerThreadPool.is_task_completed(_tarea_guardado):
			return
		_esperar_guardado()
		if not _guardado_correcto:
			_aviso = tr("NO_SE_PUDO_GUARDAR")
			_refrescar()
	if not _datos_guardado.is_empty():
		_tarea_guardado = WorkerThreadPool.add_task(_escribir_guardado.bind(_ruta_en_curso(), _datos_guardado))
		_datos_guardado = {}


func _escribir_guardado(ruta: String, datos: Dictionary) -> void:
	_guardado_correcto = Guardado.escribir_json(ruta, datos)


func _esperar_guardado() -> void:
	if _tarea_guardado != -1:
		WorkerThreadPool.wait_for_task_completion(_tarea_guardado)
		_tarea_guardado = -1


func _ruta_en_curso() -> String:
	return GuiaInicio.EN_CURSO if bool(config.get("guia", false)) else Guardado.EN_CURSO


## El renglon que recuerda en que modo se juega ("" en la partida clasica).
func _texto_del_modo() -> String:
	var partes: PackedStringArray = PackedStringArray()
	match Modos.variante(config):
		"960":
			partes.append(tr("ROTULO_960") % int(config.get("numero960", 518)))
		"cerebro":
			partes.append(tr("MODO_CEREBRO"))
		"armagedon":
			partes.append(tr("ROTULO_ARMAGEDON"))
	var ventaja: String = Modos.ventaja(config)
	if not ventaja.is_empty():
		partes.append(tr("ROTULO_VENTAJA") % tr("VENTAJA_" + ventaja.to_upper()))
	match str(config.get("reloj_modo", "")) if reloj.modo != Reloj.Modo.SIN_RELOJ else "":
		"bronstein":
			partes.append(tr("RELOJ_BRONSTEIN"))
		"retraso":
			partes.append(tr("RELOJ_RETRASO"))
	return "  ·  ".join(partes)


# --- Mano y cerebro ------------------------------------------------------------------------------------------------

## Al empezar cada turno de una persona en una partida de mano y cerebro: primero el cerebro dice la pieza (otra
## persona con los botones, o el motor) y hasta entonces no se puede mover nada.
func _si_toca_cerebro() -> void:
	# Sin motor no hay cerebro que diga la pieza: se juega libre lo que quede de partida.
	var quien: String = "" if _motor_perdido else Modos.cerebro(config)
	_caja_cerebro.visible = not quien.is_empty()
	_esperando_cerebro = false
	if quien.is_empty():
		tablero.solo_tipo = 0
		return
	for boton: Button in _botones_cerebro:
		boton.visible = quien == "amigo"
		boton.disabled = true
	if partida.terminada() or not tablero.mueve_humano[partida.turno()]:
		tablero.solo_tipo = 0
		_texto_cerebro.text = "" if partida.terminada() else tr("CEREBRO_ESPERA")
		_caja_cerebro.visible = not partida.terminada()
		return
	tablero.solo_tipo = -1
	if quien == "amigo":
		_texto_cerebro.text = tr("CEREBRO_ELIGE_BLANCAS") if partida.turno() == 0 else tr("CEREBRO_ELIGE_NEGRAS")
		var tipos: Array[int] = Modos.tipos_con_jugada(partida.posicion)
		var primero: Button
		for tipo: int in range(1, 7):
			_botones_cerebro[tipo - 1].disabled = not tipos.has(tipo)
			if primero == null and tipos.has(tipo):
				primero = _botones_cerebro[tipo - 1]
		if Tablero.con_teclas:
			Estilo.enfocar(primero)
		return
	if motor == null or not motor.vivo():
		# Sin motor no hay cerebro: se juega libre.
		tablero.solo_tipo = 0
		_caja_cerebro.visible = false
		return
	_texto_cerebro.text = tr("CEREBRO_PENSANDO")
	_esperando_cerebro = true
	_candidatas.clear()
	motor.buscar(partida.fen_inicial, _ucis(), Nivel.limites(int(config["nivel"])))


## El cerebro dijo la pieza: desde ahora solo se mueven las de ese tipo.
func _decir_pieza(tipo: int) -> void:
	if partida.terminada() or not Modos.tipos_con_jugada(partida.posicion).has(tipo):
		return
	tablero.solo_tipo = tipo
	_texto_cerebro.text = tr("CEREBRO_DICE") % tr("PIEZA_%d" % tipo)
	for boton: Button in _botones_cerebro:
		boton.disabled = true
	tablero.tomar_foco()


## Lo que contesto el motor cuando hace de cerebro: de su jugada solo se dice el tipo de pieza.
func _al_pensar_el_cerebro(uci: String) -> void:
	_esperando_cerebro = false
	if partida.terminada() or not tablero.mueve_humano[partida.turno()]:
		return
	var datos: Dictionary = Nivel.datos(int(config["nivel"]))
	var elegida: String = uci
	if datos.has("candidatas") and _candidatas.size() > 1:
		var lista: Array[Dictionary] = []
		for clave: Variant in _candidatas:
			lista.append(_candidatas[clave])
		elegida = Nivel.elegir(lista, int(datos["ruido_cp"]), _azar)
	var j: int = Notacion.de_uci(partida.posicion, elegida)
	if j == Posicion.JUGADA_NULA:
		j = Notacion.de_uci(partida.posicion, uci)
	var tipos: Array[int] = Modos.tipos_con_jugada(partida.posicion)
	var tipo: int = Posicion.tipo_de(partida.posicion.pieza(Posicion.desde_de(j))) if j != Posicion.JUGADA_NULA else 0
	if not tipos.has(tipo) and not tipos.is_empty():
		tipo = tipos[0]
	if tipo > 0:
		_decir_pieza(tipo)


func _process(delta: float) -> void:
	_revisar_guardado()
	if motor != null:
		motor.procesar()
	if _motor_rival != null:
		_motor_rival.procesar()
	if _entrenador != null:
		_entrenador.procesar()
	if partida == null or partida.terminada():
		return
	# Si Stockfish se cierra cuando se le espera (le toca mover, o elige la pieza como cerebro), se vuelve a arrancar
	# y se le pregunta otra vez. Si no arranca, se dice y el tablero no queda bloqueado esperando.
	# Se mira en toda partida contra el bot que mueve con Stockfish, le toque a quien le toque: asi una partida sin
	# rival no llega a contar (por ejemplo, rindiendose antes de que al bot le toque mover).
	var se_espera_al_motor: bool = _esperando_cerebro or (config["modo"] == "bot" and _motor_rival == null)
	# Tambien vale si el programa arranco sin Stockfish (motor nulo): no hay a quien esperar.
	# (Una pantalla que ya se esta cerrando no revive nada: el motor lo acaba de cerrar quien la cierra.)
	if se_espera_al_motor and not _motor_perdido and not cerrando and not is_queued_for_deletion() and (motor == null or not motor.vivo()):
		if _levantar_motor():
			_si_toca_bot()
		else:
			# Sin motor no hay rival: la partida sigue como tablero libre (la persona mueve los dos bandos), deja de
			# contar para el nivel y se dice. Asi nadie se queda mirando un turno que no va a llegar.
			_motor_perdido = true
			_esperando_cerebro = false
			_turno_bot += 1
			# La configuracion no se cambia (ventaja, variante y rival siguen ahi para reanudar bien): solo se marca.
			config["sin_motor"] = true
			_sin_rival_en_el_pgn()
			_presentacion.hide()
			_caja_rival.hide()
			if _retrato != null:
				_retrato.hide()
			Voz.callar()
			tablero.mueve_humano = [true, true]
			tablero.solo_tipo = 0
			_caja_cerebro.visible = false
			_sello.visible = false
			_aviso = tr("MOTOR_CAIDO")
			guardar_en_curso()
			_refrescar()
			tablero.tomar_foco()
	if reloj.activo >= 0:
		# El reloj no se detiene por tener un cartel abierto (rendirse, tablas): si no, se podria congelar a voluntad.
		# Lo que no llega a un milisegundo entero se guarda para el siguiente cuadro, para no perder tiempo por redondeo.
		_resto_reloj += delta * 1000.0
		var pasados: int = int(_resto_reloj)
		_resto_reloj -= float(pasados)
		reloj.avanzar(pasados)
		_pintar_relojes()
	# Fuera del "si corre": al caer la bandera el reloj ya no esta activo.
	if reloj.caido >= 0:
		partida.caer_bandera(reloj.caido)
		_terminar()
		return
	if reloj.activo >= 0:
		# Latido cuando al que mueve le queda poco.
		if reloj.restante_ms[reloj.activo] < 10000 and tablero.mueve_humano[reloj.activo]:
			_latido -= delta
			if _latido <= 0.0:
				_latido = 1.0
				Sonido.tocar("latido")


func _terminar(jugada_final: int = Posicion.JUGADA_NULA) -> void:
	_turno_bot += 1
	var turno: int = _turno_bot
	reloj.pausar()
	tablero.interactivo = false
	_si_toca_cerebro()
	# Armagedon: las tablas, sean por lo que sean, valen como victoria de las negras.
	var por_armagedon: bool = Modos.es_armagedon(config) and partida.ganador() < 0
	if por_armagedon:
		partida.resultado = "0-1"
	_dialogo.visible = false
	## El PGN queda escrito aunque se salga durante la animacion de la ultima jugada.
	_guardar()
	_esperar_guardado()
	_datos_guardado = {}
	## En la guia el archivo en curso lo borra principal solo despues de dejar escrita la partida en la guia: si se
	## borrara antes y fallara esa escritura, al volver se jugaria otra partida clasificada de ubicacion.
	var guiada: bool = bool(config.get("guia", false))
	if not guiada:
		Guardado.borrar(_ruta_en_curso())
	_refrescar()
	var ganador: int = partida.ganador()
	## En la guia se cuenta el resultado junto con la entrega al siguiente paso.
	var nivel: String = "" if guiada else _anotar_rival(ganador)
	if jugada_final != Posicion.JUGADA_NULA:
		await tablero.animar(jugada_final)
		if turno != _turno_bot:
			return
	if guiada:
		_anotar_rival(ganador)
		partida_terminada.emit(partida, int(config["color"]))
		return
	var motivo: String = tr("FIN_%d" % partida.fin)
	if por_armagedon:
		motivo += "\n" + tr("FIN_ARMAGEDON")
	if ganador >= 0:
		var perdedor: int = ganador ^ 1
		await tablero.caer_rey(perdedor, partida.fin == Partida.Fin.MATE)
		if turno != _turno_bot:
			return
		_texto_final.text = tr("GANAN_BLANCAS") if ganador == 0 else tr("GANAN_NEGRAS")
		var gano_humano: bool = tablero.mueve_humano[ganador]
		Sonido.tocar("victoria" if gano_humano else "derrota")
	else:
		_texto_final.text = tr("TABLAS")
		Sonido.tocar("tablas")
	_detalle_final.text = motivo if nivel.is_empty() else motivo + "\n" + nivel
	_final.visible = true
	_acomodar()
	# Con mando o teclado el cartel tiene que quedar a mano: si no, no habria como salir de la partida terminada.
	Estilo.enfocar(_boton_revisar)


## La partida se quedo sin motor y la termino la persona moviendo los dos bandos: en el PGN (y en Mis partidas) no
## puede figurar como jugada contra ese rival.
func _sin_rival_en_el_pgn() -> void:
	if config["modo"] != "bot":
		return
	partida.etiquetas["Black" if int(config["color"]) == 0 else "White"] = tr("SIN_RIVAL")


func _guardar() -> void:
	DirAccess.make_dir_recursive_absolute("user://partidas")
	var fecha: String = Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	var archivo: FileAccess = FileAccess.open("user://partidas/%s.pgn" % fecha, FileAccess.WRITE)
	if archivo != null:
		archivo.store_string(Pgn.exportar(partida))


# --- Jugadas --------------------------------------------------------------------------------------------------------

func _al_elegir(j: int) -> void:
	_jugar(j)


func _jugar(j: int) -> void:
	var color: int = partida.turno()
	var antes: Posicion = partida.posicion.copia()
	if not partida.jugar(j):
		tablero.poner(partida.posicion)
		return
	_aviso = ""
	_narrar(antes, j)
	_reaccionar(antes, j, color)
	if _entrenador != null:
		var fin: String = "" if not partida.terminada() else ("mate" if partida.fin == Partida.Fin.MATE else "tablas")
		_entrenador.mirar(_ucis(), tablero.mueve_humano[color], fin)
	if reloj.modo != Reloj.Modo.SIN_RELOJ:
		if reloj.activo < 0 and reloj.caido < 0:
			reloj.iniciar(color)
		reloj.pulsar()
		partida.comentarios[partida.medias_jugadas() - 1] = Reloj.texto_pgn(reloj.restante_ms[color])
	if partida.terminada():
		await _terminar(j)
		return
	_guardar_al_mover()
	_refrescar()
	await tablero.animar(j)
	if partida.terminada():
		return
	if config["modo"] == "amigo" and bool(Ajustes.leer("giro_auto")):
		tablero.girar(partida.turno())
	_si_toca_bot()


## Jugada escrita en el campo de texto: vale con letras espanolas (Cf3), de PGN (Nf3) o casillas (g1f3).
func _al_escribir(texto: String) -> void:
	_entrada.clear()
	var limpio: String = texto.strip_edges()
	if limpio.is_empty() or partida.terminada() or tablero.ocupado or not tablero.mueve_humano[partida.turno()] \
			or _dialogo.visible:
		return
	var j: int = Posicion.JUGADA_NULA
	if bool(Ajustes.leer("letras_es")):
		j = Notacion.de_san(partida.posicion, limpio, Notacion.LETRAS_ES)
	if j == Posicion.JUGADA_NULA:
		j = Notacion.de_san(partida.posicion, limpio)
	if j == Posicion.JUGADA_NULA:
		j = Notacion.de_uci(partida.posicion, limpio.to_lower())
	# Mano y cerebro: escrita o no, la jugada tiene que ser con la pieza que dijo el cerebro.
	if j != Posicion.JUGADA_NULA and tablero.solo_tipo != 0 \
			and Posicion.tipo_de(partida.posicion.pieza(Posicion.desde_de(j))) != tablero.solo_tipo:
		j = Posicion.JUGADA_NULA
	if j == Posicion.JUGADA_NULA:
		_aviso = tr("JUGADA_NO_VALIDA") % limpio
		Sonido.tocar("ilegal")
		_refrescar()
		return
	_jugar(j)


func _si_toca_bot() -> void:
	_si_toca_cerebro()
	if config["modo"] != "bot" or partida.terminada() or tablero.mueve_humano[partida.turno()] or _motor_bot() == null:
		return
	_turno_bot += 1
	_candidatas.clear()
	_politica.clear()
	_pensando_desde = Time.get_ticks_msec()
	# Le toca al rival: cara de pensar (si no esta todavia reaccionando a algo que paso en el tablero).
	if _retrato != null and _retrato.visible and _retrato.animo == Retrato.Animo.NEUTRO:
		_retrato.animo = Retrato.Animo.PENSANDO
	var ucis: PackedStringArray = PackedStringArray()
	var p: Posicion = partida.posicion_inicial()
	for j: int in partida.jugadas:
		ucis.append(Notacion.uci(p, j))
		p.hacer(j)
	# Sus aperturas de cabecera las juega de memoria, sin preguntarle al motor.
	if not _rival.is_empty() and partida.fen_inicial == Posicion.FEN_INICIAL:
		var de_libro: String = BotJuan.de_libro(_perfil_juan, ucis, _azar) if es_bot_juan() else Rivales.de_libro(_rival, ucis, _azar)
		if not de_libro.is_empty() and Notacion.de_uci(partida.posicion, de_libro) != Posicion.JUGADA_NULA:
			_refrescar()
			_al_mejor(de_libro)
			return
	if _motor_rival != null:
		# Maia no calcula: con mirar una sola posicion ya dice que jugaria una persona de su nivel.
		_motor_rival.buscar(partida.fen_inicial, ucis, "nodes 1")
		_refrescar()
		return
	var limites: String = Nivel.limites(int(config["nivel"]))
	if limites.begins_with("movetime") and reloj.modo != Reloj.Modo.SIN_RELOJ:
		var tope: int = maxi(50, reloj.restante_ms[partida.turno()] / 30)
		limites = "movetime %d" % mini(limites.get_slice(" ", 1).to_int(), tope)
	motor.buscar(partida.fen_inicial, ucis, limites)
	_refrescar()


func _al_info(datos: Dictionary) -> void:
	# Un renglon sin jugadas (pasa, por ejemplo, justo al arrancar el motor) no trae candidata.
	if (datos.get("pv", PackedStringArray()) as PackedStringArray).is_empty():
		return
	var candidata: Dictionary = {"uci": (datos["pv"] as PackedStringArray)[0]}
	if datos.has("mate"):
		candidata["mate"] = datos["mate"]
	else:
		candidata["cp"] = datos.get("cp", 0)
	_candidatas[datos.get("multipv", 1)] = candidata


func _esperar(segundos: float) -> void:
	var temporizador: Timer = Timer.new()
	temporizador.one_shot = true
	add_child(temporizador)
	temporizador.start(segundos)
	await temporizador.timeout
	temporizador.queue_free()


func _al_mejor(uci: String) -> void:
	if _esperando_cerebro and partida != null:
		_al_pensar_el_cerebro(uci)
		return
	if partida == null or partida.terminada() or tablero.mueve_humano[partida.turno()]:
		return
	var turno_actual: int = _turno_bot
	var datos: Dictionary = Nivel.datos(int(config["nivel"]))
	var elegida: String = uci
	if _candidatas.has(1):
		_juicio_bot = (_candidatas[1] as Dictionary).duplicate()
	if _motor_rival != null and es_bot_juan():
		elegida = BotJuan.elegir(_politica, uci, partida.posicion, _perfil_juan, partida.medias_jugadas(), _azar)
	elif _motor_rival != null:
		elegida = Rivales.elegir_maia(_politica, uci, partida.medias_jugadas(), _rival, _azar)
	elif datos.has("candidatas") and _candidatas.size() > 1:
		var lista: Array[Dictionary] = []
		for clave: Variant in _candidatas:
			lista.append(_candidatas[clave])
		elegida = Nivel.elegir(lista, int(datos["ruido_cp"]), _azar)
	# Un rival que contesta al instante no parece una persona: espera un poco, menos si hay poco reloj.
	var rango: Array = datos["pensar_ms"]
	var espera: int = int(float(_azar.randi_range(int(rango[0]), int(rango[1]))) * float(_rival.get("ritmo", 1.0)))
	if partida.medias_jugadas() < 8:
		espera = espera / 2
	if reloj.modo != Reloj.Modo.SIN_RELOJ:
		espera = mini(espera, reloj.restante_ms[partida.turno()] / 40)
	espera -= Time.get_ticks_msec() - _pensando_desde
	if espera > 30:
		await _esperar(espera / 1000.0)
	if turno_actual != _turno_bot or partida.terminada():
		return
	var j: int = Notacion.de_uci(partida.posicion, elegida)
	if j == Posicion.JUGADA_NULA:
		j = Notacion.de_uci(partida.posicion, uci)
	if j != Posicion.JUGADA_NULA:
		_jugar(j)


## Material de ese color en puntos (peon 1, caballo y alfil 3, torre 5, dama 9).
func _material(color: int) -> int:
	var valores: Array[int] = [0, 1, 3, 3, 5, 9, 0]
	var total: int = 0
	for casilla: int in 64:
		var pieza: int = partida.posicion.pieza(casilla)
		if pieza != 0 and Posicion.color_de(pieza) == color:
			total += valores[Posicion.tipo_de(pieza)]
	return total


# --- Botones --------------------------------------------------------------------------------------------------------

func _deshacer() -> void:
	# En una partida que cuenta para el nivel no se deshace.
	if partida.jugadas.is_empty() or tablero.ocupado or clasificada():
		return
	_turno_bot += 1
	if _motor_bot() != null:
		_motor_bot().detener()
	_anotada = partida.terminada() and _anotada
	partida.deshacer()
	# Contra el bot se retrocede hasta que vuelva a tocarle a la persona.
	if hay_bot() and not tablero.mueve_humano[partida.turno()] and not partida.jugadas.is_empty():
		partida.deshacer()
	_final.visible = false
	_dialogo.visible = false
	_callar()
	if _entrenador != null:
		_entrenador.rebobinar(partida.jugadas.size())
		_juicio.visible = false
	tablero.interactivo = true
	tablero.poner(partida.posicion, partida.jugadas[partida.jugadas.size() - 1] if not partida.jugadas.is_empty() else 0)
	tablero.tomar_foco()
	if reloj.modo != Reloj.Modo.SIN_RELOJ:
		# Si se deshace una derrota por tiempo, la bandera se levanta y ese bando sigue con un minimo para jugar.
		reloj.levantar_bandera(TIEMPO_TRAS_DESHACER_MS)
		reloj.iniciar(partida.turno())
	guardar_en_curso()
	_refrescar()
	_si_toca_bot()


## El mismo boton reclama (cuando el reglamento da derecho) u ofrece tablas al rival.
func _tablas() -> void:
	if partida.terminada():
		return
	if partida.puede_reclamar_tablas():
		if partida.reclamar_tablas():
			_terminar()
		return
	_oferta_en = partida.medias_jugadas()
	if hay_bot():
		if bot_acepta_tablas():
			partida.acordar_tablas()
			_terminar()
		else:
			_aviso = tr("BOT_RECHAZA_TABLAS") if _rival.is_empty() else tr("RIVAL_RECHAZA_TABLAS") % str(_rival["nombre"])
			_refrescar()
		return
	_preguntar(tr("TABLAS_OFRECEN_BLANCAS") if partida.turno() == 0 else tr("TABLAS_OFRECEN_NEGRAS"), tr("ACEPTAR"),
		tr("RECHAZAR"),
		func() -> void:
			partida.acordar_tablas()
			_terminar(),
		func() -> void:
			_aviso = tr("TABLAS_RECHAZADAS")
			_refrescar())


## El bot acepta si ya se jugo un rato y, por lo ultimo que calculo, no va mejor.
## En una partida que cuenta para el nivel no mira su calculo (aceptar o rechazar seria una pista de la evaluacion):
## decide solo por lo que se ve, material igualado y partida larga.
func bot_acepta_tablas() -> bool:
	if clasificada():
		return partida.medias_jugadas() >= 60 and _material(Posicion.BLANCO) == _material(Posicion.NEGRO)
	if partida.medias_jugadas() < 30 or _juicio_bot.is_empty():
		return false
	if _juicio_bot.has("mate"):
		return int(_juicio_bot["mate"]) < 0
	return int(_juicio_bot.get("cp", 0)) <= 15


func _pedir_rendicion() -> void:
	if partida.terminada():
		return
	if bool(Ajustes.leer("confirmar_rendicion")):
		_preguntar(tr("PREGUNTA_RENDIRSE"), tr("SI_RENDIRME"), tr("SEGUIR_JUGANDO"), _rendirse)
	else:
		_rendirse()


func _rendirse() -> void:
	if partida.terminada():
		return
	var color: int = partida.turno()
	if hay_bot():
		color = int(config["color"])
	partida.rendirse(color)
	_terminar()


func _girar() -> void:
	tablero.girar(tablero.orientacion ^ 1)


# --- Textos ---------------------------------------------------------------------------------------------------------

func _pintar_relojes() -> void:
	for color: int in 2:
		var etiqueta: Label = _relojes[color]
		if reloj.modo == Reloj.Modo.SIN_RELOJ:
			etiqueta.text = ""
			continue
		var restante: int = reloj.restante_ms[color]
		etiqueta.text = Reloj.texto(restante)
		var activo: bool = reloj.activo == color
		var tinta: Color = Estilo.TEXTO if activo else Estilo.TEXTO_SUAVE
		if restante < 10000 and activo:
			tinta = Estilo.ROJO
		etiqueta.add_theme_color_override("font_color", tinta)


## Piezas que ese color le ha comido al rival y, si va por delante, cuantos puntos de ventaja lleva.
static func texto_capturas(posicion: Posicion, color: int) -> String:
	var inicial: Array[int] = [0, 8, 2, 2, 2, 1, 0]
	var cuenta: Array = [[0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0]]
	var puntos: Array[int] = [0, 0]
	for casilla: int in 64:
		var p: int = posicion.pieza(casilla)
		if p != 0:
			cuenta[Posicion.color_de(p)][Posicion.tipo_de(p)] += 1
			puntos[Posicion.color_de(p)] += VALOR[Posicion.tipo_de(p)]
	var texto: String = ""
	for tipo: int in [Posicion.DAMA, Posicion.TORRE, Posicion.ALFIL, Posicion.CABALLO, Posicion.PEON]:
		texto += FIGURAS[tipo].repeat(maxi(0, inicial[tipo] - int(cuenta[color ^ 1][tipo])))
	var ventaja: int = puntos[color] - puntos[color ^ 1]
	if ventaja > 0:
		texto += "  +%d" % ventaja
	return texto


## El narrador comenta la jugada recien hecha si lo merece. Solo usa lo que se ve en el tablero y el libro de
## aperturas, nunca la evaluacion del motor: por eso no es una pista (regla 11).
func _narrar(antes: Posicion, j: int) -> void:
	if not Hablar.texto("narrador"):
		_callar()
		return
	var n: int = partida.jugadas.size()
	var nombre: String = ""
	var apertura: Dictionary = Aperturas.de_partida(partida)
	if not apertura.is_empty() and int(apertura.get("jugadas_de_libro", 0)) == n:
		nombre = Aperturas.nombre_visible(str(apertura["nombre"]))
	var frase: String = _narrador.comentar(antes, j, n, nombre, Estilo.letras())
	if not frase.is_empty():
		_comentario.text = frase
		_comentario_en = n
		# En vivo el narrador dice solo sus frases hechas. Antes un modelo las volvia a redactar, pero ninguna lista de
		# palabras alcanza para impedirle opinar de la jugada ("mediocre", "floja"...), y en plena partida eso seria
		# una valoracion sin respaldo. El redactor queda para la revision, donde la explicacion base ya trae el juicio.
		Hablar.decir("narrador", _narrador.ultima_voz)
		_comentario.modulate.a = 1.0
		if not bool(Ajustes.leer("sobrio")) and float(Ajustes.leer("velocidad")) > 0.0:
			_comentario.modulate.a = 0.0
			_comentario.create_tween().tween_property(_comentario, "modulate:a", 1.0, 0.3)
	elif n - _comentario_en >= Narrador.PAUSA:
		# Un comentario viejo ya no habla de lo que hay en el tablero.
		_comentario.text = ""
		_espera_redactor = false


## Llega la frase del redactor (o la hecha, si la suya no paso el validador): se muestra y se dice.
func _al_redactar(texto: String, _pedido: int) -> void:
	if not _espera_redactor or _comentario.text.is_empty():
		return
	_espera_redactor = false
	_comentario.text = texto
	Hablar.decir("narrador", texto)


func _callar() -> void:
	_espera_redactor = false
	if _redactor != null:
		_redactor.cancelar()
	_narrador.reiniciar()
	_comentario_en = -100
	if _comentario != null:
		_comentario.text = ""


## El nombre de la apertura sale de un libro de posiciones, no del motor: se puede mostrar durante la partida.
func _nombrar_apertura() -> void:
	if _apertura_en == partida.jugadas.size():
		return
	_apertura_en = partida.jugadas.size()
	var apertura: Dictionary = Aperturas.de_partida(partida)
	_apertura.text = "" if apertura.is_empty() else "%s  ·  %s" % [str(apertura["eco"]), Aperturas.nombre_visible(str(apertura["nombre"]))]


func _refrescar() -> void:
	_pintar_relojes()
	_nombrar_apertura()
	var texto: String = ""
	var p: Posicion = partida.posicion_inicial()
	var numero: int = p.numero
	var negras: bool = p.turno == Posicion.NEGRO
	for i: int in partida.sans.size():
		if not negras:
			texto += "[color=#a89a84]%d.[/color] " % numero
		elif i == 0:
			texto += "[color=#a89a84]%d...[/color] " % numero
		var san: String = Estilo.san_visible(partida.sans[i])
		texto += ("[b][color=#c9a24a]%s[/color][/b]" % san) if i == partida.sans.size() - 1 else san
		texto += "  " if not negras else "\n"
		if negras:
			numero += 1
		negras = not negras
	_lista.text = texto
	for color: int in 2:
		_capturas[color].text = texto_capturas(partida.posicion, color)
	var en_juego: bool = not partida.terminada()
	var reclama: bool = partida.puede_reclamar_tablas()
	_boton_tablas.text = tr("RECLAMAR_TABLAS") if reclama else tr("OFRECER_TABLAS")
	# Se puede volver a ofrecer tablas cuando hayan pasado unas jugadas desde la ultima oferta.
	_boton_tablas.disabled = not en_juego or (not reclama and (partida.medias_jugadas() - _oferta_en < 10
		or not tablero.mueve_humano[partida.turno()]))
	_boton_deshacer.disabled = partida.jugadas.is_empty() or clasificada()
	_boton_deshacer.tooltip_text = tr("SIN_DESHACER") if clasificada() else ""
	_ambientar()
	_boton_rendirse.disabled = not en_juego
	_entrada.editable = en_juego
	if not en_juego:
		_estado.text = ""
	elif not _aviso.is_empty():
		_estado.text = _aviso
	elif hay_bot() and not tablero.mueve_humano[partida.turno()]:
		_estado.text = tr("BOT_PIENSA") if _rival.is_empty() else tr("RIVAL_PIENSA") % str(_rival["nombre"])
	else:
		_estado.text = tr("MUEVEN_BLANCAS") if partida.turno() == 0 else tr("MUEVEN_NEGRAS")
