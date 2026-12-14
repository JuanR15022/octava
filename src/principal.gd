extends Control
## Raiz del programa: fondo, cambio de pantallas con transicion, musica de cada una y dueno del motor (que se
## cierra siempre al salir). Para las capturas automaticas: -- --captura=<carpeta> recorre las pantallas y guarda
## una imagen de cada una. Para la prueba de humo del programa exportado: -- --humo=<carpeta>.

var motor: MotorUci
var _pantalla: Control
var _capturando: bool = false
var _pintura_fondo: ShaderMaterial
var _telon_vivo: bool = false
var _foco_puesto: Rect2 = Rect2()
var _pantalla_puesta: Vector2 = Vector2.ZERO
var _imagen_puesta: Texture2D = null
## Midiendo la vista 3D (tools/medir_3d.sh): la ventana no baja a 30 fps aunque pierda el foco.
var _midiendo: bool = false
var _guia: GuiaInicio


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Estilo.tema()
	get_tree().auto_accept_quit = false
	var carpeta: String = ""
	var humo: String = ""
	var humo_ensenanza: bool = false
	var medida_3d: String = ""
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--captura="):
			carpeta = argumento.get_slice("=", 1)
		elif argumento.begins_with("--humo="):
			humo = argumento.get_slice("=", 1)
		elif argumento == "--humo-ensenanza":
			humo_ensenanza = true
		elif argumento.begins_with("--vista3d="):
			medida_3d = argumento.get_slice("=", 1)
		elif argumento == "--silencio":
			# Las herramientas (capturas, humo, medida) corren con el sonido de verdad pero callado: con el controlador
			# de mentira de Godot (--audio-driver Dummy) la musica quedaba sin soltar al cerrar la mitad de las veces.
			Sonido.silencio = true
			Sonido.aplicar_volumenes()
	_capturando = not carpeta.is_empty() or not medida_3d.is_empty()
	_midiendo = not medida_3d.is_empty()
	_crear_fondo()
	## Con la vista 3D, lo que el primer tablero 3D leeria del disco se lee ya en otro hilo (Precarga3D).
	Precarga3D.empezar()
	_aplicar_ventana()
	Calidad3D.aplicar_limite_fps(false)
	Ajustes.cambiado.connect(_al_cambiar_ajuste)
	get_window().size_changed.connect(_al_cambiar_ventana)
	_arrancar_motor()
	if _midiendo:
		_medir_3d(medida_3d, "--solo-video" in OS.get_cmdline_user_args())
	elif _capturando:
		_capturar(carpeta)
	elif humo_ensenanza:
		_humo_ensenanza()
	elif not humo.is_empty():
		_humo(humo)
	else:
		_ir_al_inicio()


## Fondo: penumbra calida, mas clara en el centro, como una mesa bajo una lampara.
func _crear_fondo() -> void:
	var fondo: ColorRect = ColorRect.new()
	fondo.color = Estilo.FONDO
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pintura: ShaderMaterial = ShaderMaterial.new()
	pintura.shader = load("res://src/ui/fondo.gdshader")
	fondo.material = pintura
	add_child(fondo)
	_pintura_fondo = pintura
	_ambientar_fondo()


## El fondo del programa acompana al ambiente del tablero 3D (Fondo3D): sus tonos y su mesa, borrosa. En 2D, o sin
## fondo, la penumbra de siempre.
func _ambientar_fondo() -> void:
	var telon: Dictionary = Fondo3D.telon()
	_telon_vivo = not telon.is_empty()
	if telon.is_empty():
		_pintura_fondo.set_shader_parameter("fondo", null)
		_pintura_fondo.set_shader_parameter("luz", null)
		_pintura_fondo.set_shader_parameter("mezcla", 0.0)
		_imagen_puesta = null
		Fondo3D.prolongar(_pintura_fondo, null)
		return
	var tono: Color = telon["fondo"]
	var claro: Color = telon["luz"]
	_pintura_fondo.set_shader_parameter("fondo", Vector3(tono.r, tono.g, tono.b))
	_pintura_fondo.set_shader_parameter("luz", Vector3(claro.r, claro.g, claro.b))
	_pintura_fondo.set_shader_parameter("mesa", telon["mesa"])
	_pintura_fondo.set_shader_parameter("mezcla", float(telon["mezcla"]))


## Con ambiente, la luz del fondo se centra en la imagen 3D del tablero que se este viendo (Tablero3D anota donde esta).
func _process(_delta: float) -> void:
	if not Precarga3D.terminada():
		Precarga3D.paso()
	## (Tambien si cambia la ventana con la imagen en el mismo sitio: centro y radio van en fracciones de la pantalla.)
	var pantalla: Vector2 = get_viewport_rect().size
	if not _telon_vivo:
		return
	## El borde de la imagen 3D se prolonga solo mientras esa imagen se esta dibujando.
	var fresco: bool = Engine.get_process_frames() - Fondo3D.foco_cuadro <= 2
	var imagen: Texture2D = Fondo3D.imagen if fresco else null
	if imagen != _imagen_puesta:
		_imagen_puesta = imagen
		Fondo3D.prolongar(_pintura_fondo, imagen)
	if not fresco or (Fondo3D.foco == _foco_puesto and pantalla == _pantalla_puesta):
		return
	_foco_puesto = Fondo3D.foco
	_pantalla_puesta = pantalla
	Fondo3D.enfocar(_pintura_fondo, _foco_puesto, pantalla)


## Pase lo que pase al salir (cerrar la ventana, Alt+F4, apagado), el motor y la musica se sueltan.
func _exit_tree() -> void:
	if motor != null:
		motor.cerrar()
		motor = null
	Musica.cerrar()


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_CLOSE_REQUEST:
		_cerrar()
	elif que == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Sonido.en_segundo_plano(true)
		if not _midiendo:
			Calidad3D.aplicar_limite_fps(true)
	elif que == NOTIFICATION_APPLICATION_FOCUS_IN:
		Sonido.en_segundo_plano(false)
		if not _midiendo:
			Calidad3D.aplicar_limite_fps(false)


## Con que se juega (raton o teclado/mando) se anota aqui, que siempre esta: asi lo sabe cualquier tablero al abrirse.
func _input(evento: InputEvent) -> void:
	Tablero.anotar_entrada(evento)


func _unhandled_key_input(evento: InputEvent) -> void:
	if evento is InputEventKey and (evento as InputEventKey).pressed and not (evento as InputEventKey).echo \
			and (evento as InputEventKey).keycode == KEY_F11:
		Ajustes.poner("pantalla_completa", not bool(Ajustes.leer("pantalla_completa")))


func _al_cambiar_ajuste(clave: String) -> void:
	if clave == "pantalla_completa" or clave == "escala":
		_aplicar_ventana()
	elif clave == "limite_fps" and not _midiendo:
		Calidad3D.aplicar_limite_fps(false)
	elif clave == "vista_3d" or clave == "fondo_3d":
		_ambientar_fondo()
	if clave in ["vista_3d", "fondo_3d", "piezas_3d", "tablero"]:
		Precarga3D.empezar()


## El tamano de la interfaz que de verdad se aplica: el elegido, sin pasar de lo que la ventana aguanta.
func _factor_de_interfaz() -> float:
	# Las capturas pueden forzar otra escala (OCTAVA_ESCALA=0.5 en 1920x1080 acomoda todo como una pantalla 4K a 100 %).
	var forzada: float = OS.get_environment("OCTAVA_ESCALA").to_float()
	if _capturando and forzada > 0.0:
		return forzada
	return Estilo.factor_interfaz(float(Ajustes.leer("escala")), get_window().size)


## Al cambiar el tamano de la ventana cambia tambien cuanto se puede agrandar la interfaz.
func _al_cambiar_ventana() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var factor: float = _factor_de_interfaz()
	if not is_equal_approx(get_window().content_scale_factor, factor):
		get_window().content_scale_factor = factor


func _aplicar_ventana() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var ventana: Window = get_window()
	ventana.content_scale_factor = _factor_de_interfaz()
	if _capturando:
		return
	var completa: bool = bool(Ajustes.leer("pantalla_completa"))
	if completa and ventana.mode != Window.MODE_FULLSCREEN:
		ventana.mode = Window.MODE_FULLSCREEN
	elif not completa and ventana.mode == Window.MODE_FULLSCREEN:
		ventana.mode = Window.MODE_WINDOWED


func _cerrar() -> void:
	# La partida a medias se guarda con los relojes como estan en este instante.
	if _pantalla is PantallaPartida:
		(_pantalla as PantallaPartida).guardar_en_curso()
		# El motor se cierra aqui abajo: la partida no debe tomarlo por caido y volver a arrancarlo mientras se sale.
		(_pantalla as PantallaPartida).cerrando = true
	if motor != null:
		motor.cerrar()
		motor = null
	Musica.cerrar()
	get_tree().quit()


func _arrancar_motor() -> void:
	var ruta: String = Motores.stockfish()
	motor = MotorUci.new()
	if not motor.iniciar(ruta):
		push_warning("No se encontro Stockfish en " + ruta)
		motor = null
		return
	motor.opcion("Threads", clampi(OS.get_processor_count() / 2, 1, 8))
	motor.opcion("Hash", 128)


## Cambia de pantalla: la vieja se apaga, la nueva entra subiendo un poco. Con modo sobrio, de golpe.
func _cambiar(nueva: Control, pista: String = "menu") -> void:
	var vieja: Control = _pantalla
	_pantalla = nueva
	Musica.poner(pista)
	var de_golpe: bool = _capturando or bool(Ajustes.leer("sobrio")) or float(Ajustes.leer("velocidad")) <= 0.0
	if vieja != null:
		# La pantalla saliente debe soltar el motor y la voz antes de que la nueva los tome.
		if vieja is PantallaPartida or vieja is PantallaRevision:
			## El cambio puede caer despues de _process. No muestrear durante un cuadro el
			## viewport ya liberado (borde blanco al pasar de mate a revision).
			_imagen_puesta = null
			Fondo3D.prolongar(_pintura_fondo, null)
			remove_child(vieja)
			de_golpe = true
		if de_golpe:
			vieja.queue_free()
		else:
			var salida: Tween = vieja.create_tween()
			salida.tween_property(vieja, "modulate:a", 0.0, 0.12)
			salida.tween_callback(vieja.queue_free)
	add_child(nueva)
	if not de_golpe:
		nueva.modulate.a = 0.0
		var entrada: Tween = nueva.create_tween()
		entrada.tween_interval(0.1 if vieja != null else 0.0)
		entrada.tween_property(nueva, "modulate:a", 1.0, 0.24).set_ease(Tween.EASE_OUT)


func _ir_al_inicio() -> void:
	var inicio: PantallaInicio = PantallaInicio.new()
	inicio.terminado.connect(_despues_inicio)
	_cambiar(inicio)


func _despues_inicio() -> void:
	_guia = GuiaInicio.new()
	if _guia.mostrar_al_abrir():
		_guia.comenzar()
		_ir_a_guia()
	else:
		_ir_al_menu()


func _ir_al_menu() -> void:
	var menu: PantallaMenu = PantallaMenu.new()
	menu.jugar.connect(_ir_a_partida)
	menu.continuar.connect(_continuar)
	menu.abrir.connect(_abrir)
	menu.salir.connect(_cerrar)
	_cambiar(menu)


func _abrir(que: String) -> void:
	match que:
		"ajustes":
			_ir_a_ajustes()
		"partidas":
			_ir_a_partidas()
		"aprender":
			_ir_a_aprender()
		"rivales":
			_ir_a_rivales()
		_:
			# "estudio:lecciones:horquilla": el menu manda directo al siguiente paso de la ruta.
			if que.begins_with("estudio:"):
				_ir_a_estudio(que.trim_prefix("estudio:"))


func _ir_a_rivales() -> void:
	var pantalla: PantallaRivales = PantallaRivales.new()
	pantalla.salir.connect(_ir_al_menu)
	pantalla.jugar.connect(func(config: Dictionary) -> void: _ir_a_partida(config), CONNECT_DEFERRED)
	_cambiar(pantalla)


func _ir_a_partida(config: Dictionary, guardada: Dictionary = {}) -> void:
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = config
	pantalla.reanudar = guardada
	pantalla.motor = motor
	# De una partida contra un rival de la escalera se vuelve a la escalera.
	if bool(config.get("guia", false)):
		pantalla.partida_terminada.connect(_final_guiada)
		pantalla.salir.connect(_saltar_guia)
	else:
		pantalla.salir.connect(_ir_a_rivales if config.has("rival") else _ir_al_menu)
		pantalla.revisar.connect(_ir_a_revision.bind("menu"))
	_cambiar(pantalla, "sala")


func _continuar() -> void:
	var guardada: Variant = Guardado.leer_json(Guardado.EN_CURSO, null)
	if guardada is Dictionary and (guardada as Dictionary).get("config") is Dictionary:
		_ir_a_partida((guardada as Dictionary)["config"], guardada)
	else:
		Guardado.borrar(Guardado.EN_CURSO)
		_ir_al_menu()


func _ir_a_revision(partida: Partida, origen: String, nodos: int = 0) -> void:
	var pantalla: PantallaRevision = PantallaRevision.new()
	pantalla.partida = partida
	pantalla.motor = motor
	if nodos > 0:
		pantalla._analizador.nodos = nodos
	if origen == "guia":
		pantalla.explicacion_forzada = true
		pantalla.salida_clave = "GUIA_RESUMEN"
		pantalla.salir.connect(_resumen_guia)
		pantalla.analisis_listo.connect(_guia.registrar_revision)
	else:
		pantalla.salir.connect(_ir_a_partidas if origen == "partidas" else _ir_al_menu)
	pantalla.rejugar.connect(func(config: Dictionary) -> void: _ir_a_partida(config), CONNECT_DEFERRED)
	_cambiar(pantalla, "sala")


func _ir_a_aprender() -> void:
	var pantalla: PantallaAprender = PantallaAprender.new()
	pantalla.salir.connect(_ir_al_menu)
	pantalla.abrir.connect(_ir_a_estudio)
	_cambiar(pantalla)


## Abre una de las formas de entrenar; al salir se vuelve a la portada de Aprender.
## "pedido" puede traer a donde ir dentro: "lecciones:horquilla", "aperturas:italiana", "puzzles:fork".
func _ir_a_estudio(pedido: String) -> void:
	var que: String = pedido.get_slice(":", 0)
	var cual: String = pedido.get_slice(":", 1) if ":" in pedido else ""
	var pantalla: PantallaEstudio
	match que:
		"aperturas":
			var aperturas: PantallaAperturas = PantallaAperturas.new()
			aperturas.jugar_desde.connect(func(config: Dictionary) -> void: _ir_a_partida(config), CONNECT_DEFERRED)
			pantalla = aperturas
		"lecciones":
			pantalla = PantallaLecciones.new()
		"finales":
			var finales: PantallaFinales = PantallaFinales.new()
			finales.motor = motor
			pantalla = finales
		_:
			var puzzle: PantallaPuzzle = PantallaPuzzle.new()
			puzzle.motor = motor
			puzzle.modo = que
			puzzle.tema_inicial = cual
			pantalla = puzzle
	pantalla.destino = cual
	pantalla.salir.connect(_ir_a_aprender)
	_cambiar(pantalla, "sala")


func _ir_a_ajustes() -> void:
	var pantalla: PantallaAjustes = PantallaAjustes.new()
	pantalla.salir.connect(_ir_al_menu)
	pantalla.recargar.connect(_ir_a_ajustes, CONNECT_DEFERRED)
	pantalla.guia.connect(_repetir_guia, CONNECT_DEFERRED)
	_cambiar(pantalla)


func _repetir_guia() -> void:
	if _guia == null:
		_guia = GuiaInicio.new()
	_guia.comenzar()
	_ir_a_guia()


func _ir_a_guia() -> void:
	match _guia.etapa():
		"partida":
			_partida_guiada()
		"revision":
			var partida: Partida = _guia.partida()
			if partida == null or partida.jugadas.is_empty():
				_resumen_guia()
			else:
				_ir_a_revision(partida, "guia")
		"ruta":
			_resumen_guia()
		_:
			_presentar_guia()


func _presentar_guia() -> void:
	var pantalla: PantallaGuia = PantallaGuia.new()
	pantalla.titulo = tr("GUIA_TITULO")
	var config: Dictionary = _guia.configuracion()
	var rival: Dictionary = Rivales.por_id(str(config["rival"]))
	var partida_guardada: bool = _guia.partida() != null
	pantalla.texto = tr("GUIA_REPETIR_TEXTO") if partida_guardada else tr("GUIA_TEXTO") % rival["nombre"]
	pantalla.botones.append({"clave": "jugar", "texto": tr("GUIA_REVISAR") if partida_guardada else tr("GUIA_JUGAR")})
	if _guia.falta_ubicacion_tactica():
		pantalla.botones.append({"clave": "puzzles", "texto": tr("GUIA_PUZZLES")})
	pantalla.botones.append({"clave": "saltar", "texto": tr("GUIA_SALTAR")})
	pantalla.accion.connect(_accion_portada_guia.bind(partida_guardada))
	_cambiar(pantalla)


func _accion_portada_guia(accion: String, partida_guardada: bool) -> void:
	match accion:
		"jugar":
			_guia.pasar("revision" if partida_guardada else "partida")
			_ir_a_guia()
		"puzzles":
			_puzzles_de_guia()
		_:
			_saltar_guia()


func _puzzles_de_guia() -> void:
	var pantalla: PantallaPuzzle = PantallaPuzzle.new()
	pantalla.ubicacion_guiada = true
	pantalla.salir.connect(_presentar_guia)
	_cambiar(pantalla, "sala")


func _partida_guiada() -> void:
	var guardada: Variant = Guardado.leer_json(GuiaInicio.EN_CURSO, {})
	## Partida ya terminada (y ya contada) que no se pudo pasar a la guia: se recupera sin volver a jugarla.
	if guardada is Dictionary and bool((guardada as Dictionary).get("terminada", false)):
		var partidas: Array = Pgn.importar(str(guardada.get("pgn", "")))["partidas"]
		if not partidas.is_empty():
			_final_guiada(partidas[0], int(guardada.get("color", 0)))
			return
	if guardada is Dictionary and (guardada as Dictionary).get("config") is Dictionary:
		_ir_a_partida(guardada["config"], guardada)
	else:
		_ir_a_partida(_guia.configuracion())


## La partida guiada ya conto para el nivel: el archivo en curso solo se borra cuando la guia la tiene escrita. Si no
## se pudo escribir, queda marcada como terminada para retomarla en la revision y no jugar otra clasificada.
func _final_guiada(partida: Partida, color: int) -> void:
	if _guia.guardar_partida(partida, color):
		Guardado.borrar(GuiaInicio.EN_CURSO)
	else:
		Guardado.escribir_json(GuiaInicio.EN_CURSO, {"terminada": true, "pgn": Pgn.exportar(partida), "color": color})
	_ir_a_guia.call_deferred()


func _saltar_guia() -> void:
	_guia.saltar()
	_ir_al_menu()


func _resumen_guia() -> void:
	_guia.pasar("ruta")
	var pantalla: PantallaGuia = PantallaGuia.new()
	var ruta: Dictionary = Ruta.estado(Repaso.hoy())
	var siguiente: Dictionary = ruta["siguiente"]
	pantalla.titulo = tr("GUIA_RESUMEN_T")
	var lineas: PackedStringArray = []
	var cuenta: Dictionary = _guia.datos.get("momentos", {})
	for fase: String in ["apertura", "tactica", "final"]:
		if int(cuenta.get(fase, 0)) > 0:
			lineas.append(tr("GUIA_MEJORA_" + fase.to_upper()))
	if lineas.is_empty():
		lineas.append(tr("GUIA_PRACTICA"))
	lineas.append(tr("GUIA_PRIMER_PASO") % Ruta.titulo(siguiente))
	pantalla.texto = "\n\n".join(lineas)
	pantalla.botones = [{"clave": "ruta", "texto": tr("GUIA_PRACTICAR")},
		{"clave": "campana", "texto": tr("RIV_TITULO")}, {"clave": "saltar", "texto": tr("MENU")}]
	pantalla.accion.connect(_accion_resumen_guia.bind(siguiente))
	_cambiar(pantalla)


func _accion_resumen_guia(accion: String, siguiente: Dictionary) -> void:
	_guia.pasar("hecho")
	_guia.saltar()
	match accion:
		"ruta":
			_ir_a_estudio(Ruta.destino(siguiente))
		"campana":
			_ir_a_rivales()
		_:
			_ir_al_menu()


func _ir_a_partidas() -> void:
	var pantalla: PantallaPartidas = PantallaPartidas.new()
	pantalla.salir.connect(_ir_al_menu)
	pantalla.revisar.connect(_ir_a_revision.bind("partidas"))
	pantalla.album.connect(_ir_al_album)
	_cambiar(pantalla)


func _ir_al_album() -> void:
	var pantalla: PantallaAlbum = PantallaAlbum.new()
	pantalla.salir.connect(_ir_a_partidas)
	_cambiar(pantalla)


## Prueba de humo del programa exportado (tools/exportar.sh): entra como cualquier dia, guarda una imagen del logo
## y otra del menu, anota si encontro sus motores y sus datos, y cierra por el camino de siempre.
## La marca que deja tools/exportar.sh al sembrar el perfil del humo.
const MARCA_DE_HUMO: String = "perfil_de_humo.txt"


## Verdadero si esa carpeta de datos es el perfil que se sembro para el humo: esta bajo logs/ y trae la marca. Ni la
## carpeta del jugador ni otra de pruebas que nadie preparo para esto.
static func perfil_de_humo(carpeta_de_datos: String) -> bool:
	var carpeta: String = carpeta_de_datos.replace("\\", "/")
	return vale_para_humo(carpeta, FileAccess.file_exists(carpeta.path_join(MARCA_DE_HUMO)))


## Las dos condiciones, juntas: bajo logs/ y con la marca. Una sola no basta.
static func vale_para_humo(carpeta_de_datos: String, con_marca: bool) -> bool:
	return con_marca and "/logs/" in carpeta_de_datos.replace("\\", "/")


## El binario analiza una partida real con su Stockfish y ejercita la vista de revisión sin red ni ventana.
func _humo_ensenanza() -> void:
	if not perfil_de_humo(OS.get_user_data_dir()) or DisplayServer.get_name() != "headless":
		print("HUMO ENSEÑANZA FALLA: requiere un perfil sembrado y headless.")
		get_tree().quit(2)
		return
	Claves.sin_servicios = true
	var leido: Dictionary = Pgn.importar(FileAccess.get_file_as_string("user://humo_revision.pgn"))
	var partidas: Array = leido["partidas"]
	if motor == null or partidas.size() != 1 or OS.has_feature("editor"):
		print("HUMO ENSEÑANZA FALLA: se necesita el exportado con Stockfish y una partida.")
		get_tree().quit(2)
		return
	# El respaldo simulado permite comprobar en headless que la explicación se entrega a la voz local.
	var audios: Array[String] = []
	Voz.respaldo = func(texto: String) -> bool:
		audios.append(texto)
		return true
	_ir_a_revision(partidas[0], "partidas", 5000)
	var pantalla: PantallaRevision = _pantalla as PantallaRevision
	var limite: int = Time.get_ticks_msec() + 55000
	while audios.is_empty() and Time.get_ticks_msec() < limite:
		await get_tree().process_frame
	var automatica: bool = not audios.is_empty() and pantalla._voz_aviso.visible and not pantalla._explicacion.is_empty()
	var subtitulo: bool = pantalla._subtitulo_voz.text == pantalla._explicacion and pantalla._subtitulo_voz.visible
	if automatica:
		# La segunda vez prueba el aviso real de que solo queda texto, sin sintetizador simulado.
		Voz.respaldo = Callable()
		pantalla.por_que()
		limite = Time.get_ticks_msec() + 8000
		while pantalla._voz_aviso.text != tr("REV_VOZ_TEXTO") and Time.get_ticks_msec() < limite:
			await get_tree().process_frame
	var respuesta: bool = pantalla._voz_aviso.text == tr("REV_VOZ_TEXTO") and not pantalla._explicacion.is_empty() \
		and pantalla._explicacion in pantalla._detalle.text
	print(JSON.stringify({"revision_automatica": automatica, "subtitulo_completo": subtitulo,
		"por_que_con_texto": respuesta, "stockfish": Motores.stockfish()}))
	Voz.callar()
	if automatica and subtitulo and respuesta:
		print("HUMO ENSEÑANZA OK")
		get_tree().quit()
	else:
		get_tree().quit(1)


func _humo(carpeta: String) -> void:
	# El humo salta la guia, continua la partida guardada y mueve una pieza: solo con el perfil que siembra
	# tools/exportar.sh en logs/humo/appdata (con su marca), nunca con los datos del jugador ni con otro perfil.
	if not perfil_de_humo(OS.get_user_data_dir()):
		print("HUMO ABORTADO: la carpeta de datos (", OS.get_user_data_dir(), ") no es el perfil sembrado para el humo. Usa bash tools/exportar.sh.")
		get_tree().quit(2)
		return
	# El humo entra a una partida: sin claves no puede gastar voz ni redactor (solo en memoria; los ajustes no se tocan).
	Claves.sin_servicios = true
	DirAccess.make_dir_recursive_absolute(carpeta)
	_ir_al_inicio()
	await _pausa(4.3)
	await _foto(carpeta, "humo_logo")
	var desde: int = Time.get_ticks_msec()
	# Con un perfil vacio la primera pantalla es la guia de inicio (desde el 10 dic 2026): tambien vale.
	while not (_pantalla is PantallaMenu or _pantalla is PantallaGuia) and Time.get_ticks_msec() - desde < 15000:
		await get_tree().process_frame
	await _pausa(1.2)
	# Lo primero que se ve: la guia (perfil sin guia hecha) o el menu. La foto del menu, si hubo guia, va tras saltarla.
	await _foto(carpeta, "humo_guia" if _pantalla is PantallaGuia else "humo_menu")
	# La vista 3D en el programa exportado: un tablero 3D con sus 32 piezas, encima de todo un instante.
	var tres_d: Tablero3D = Tablero3D.new()
	tres_d.interactivo = false
	tres_d.mudo = true
	tres_d.lado = 480.0
	tres_d.position = Vector2(400, 120)
	tres_d.z_index = 100
	add_child(tres_d)
	await _pausa(0.6)
	await _foto(carpeta, "humo_vista3d")
	var piezas_3d: int = tres_d.piezas_3d()
	# Que de verdad se dibuje: imagen con luz y con contraste (una negra o sin materiales no pasa).
	var imagen_3d: Image = tres_d._vista.get_texture().get_image()
	var claro: float = 0.0
	var oscuro: float = 1.0
	var suma: float = 0.0
	for fila: int in 24:
		for columna: int in 24:
			var tono: float = imagen_3d.get_pixel(int((columna + 0.5) / 24.0 * imagen_3d.get_width()),
				int((fila + 0.5) / 24.0 * imagen_3d.get_height())).get_luminance()
			claro = maxf(claro, tono)
			oscuro = minf(oscuro, tono)
			suma += tono
	var se_ve_3d: bool = claro - oscuro > 0.25 and suma / 576.0 > 0.04
	print("HUMO vista 3D: piezas=%d luz=%.2f contraste=%.2f" % [piezas_3d, suma / 576.0, claro - oscuro])
	tres_d.queue_free()
	# Un perfil sin guia hecha (aunque traiga partidas de antes) abre en la guia de inicio: se anota y se salta con
	# un clic, como haria quien ya jugo.
	var guia_vista: bool = _pantalla is PantallaGuia
	if guia_vista:
		var saltar: Button = _boton_con(tr("GUIA_SALTAR"))
		if saltar != null:
			await _clic_en(saltar.get_global_rect().get_center())
		desde = Time.get_ticks_msec()
		while not (_pantalla is PantallaMenu) and Time.get_ticks_msec() - desde < 5000:
			await get_tree().process_frame
		await _pausa(0.8)
		await _foto(carpeta, "humo_menu")
	# El menu de verdad (no la guia): ahi esta el boton de continuar.
	var en_menu: bool = _pantalla is PantallaMenu
	var continuar: Dictionary = await _humo_continuar(carpeta)
	var informe: Dictionary = {
		"version": str(ProjectSettings.get_setting("application/config/version")),
		"exportado": not OS.has_feature("editor"),
		"menu": en_menu,
		"guia": guia_vista,
		"vista_3d": piezas_3d == 32 and se_ve_3d,
		"motor": motor != null,
		"stockfish": Motores.stockfish(),
		"maia": Motores.hay_maia(),
		"aperturas": Aperturas.cuantas(),
		"puzzles": Puzzles.cuantos(),
		"piezas": not FileAccess.get_file_as_bytes("res://arte/piezas/chessnut/wK.svg").is_empty(),
		"idioma": tr("LEMA"),
	}
	informe.merge(continuar)
	var archivo: FileAccess = FileAccess.open(carpeta.path_join("humo.json"), FileAccess.WRITE)
	if archivo != null:
		archivo.store_string(JSON.stringify(informe, "  "))
		archivo.close()
	_cerrar()


## El boton visible de la pantalla actual que dice ese texto (nulo si no hay).
func _boton_con(texto: String) -> Button:
	for hijo: Node in _pantalla.find_children("*", "Button", true, false):
		if (hijo as Button).text == texto and (hijo as Button).is_visible_in_tree():
			return hijo
	return null


## Un clic de verdad en ese punto de la ventana: pasa por la interfaz como el del raton, asi que si hay algo encima
## que se lo come o el tablero no lo recibe, aqui se nota.
func _clic_en(punto: Vector2) -> void:
	for presionado: bool in [true, false]:
		var boton: InputEventMouseButton = InputEventMouseButton.new()
		boton.button_index = MOUSE_BUTTON_LEFT
		boton.pressed = presionado
		boton.position = punto
		boton.global_position = punto
		get_viewport().push_input(boton, true)
		await get_tree().process_frame


## La parte del humo que continua una partida a medias (si el perfil trae una) como lo hace el jugador: clic en
## «Continuar partida», mira que el tablero se vea entero y en su sitio, y mueve una pieza con dos clics.
func _humo_continuar(carpeta: String) -> Dictionary:
	var datos: Dictionary = {"continuar": false, "continuar_encuadre": false, "continuar_mover": false}
	if not (_pantalla is PantallaMenu) or not Guardado.hay_partida_en_curso():
		return datos
	var boton: Button = _boton_con(tr("CONTINUAR_PARTIDA"))
	if boton == null:
		return datos
	await _clic_en(boton.get_global_rect().get_center())
	var desde: int = Time.get_ticks_msec()
	while not (_pantalla is PantallaPartida) and Time.get_ticks_msec() - desde < 5000:
		await get_tree().process_frame
	if not (_pantalla is PantallaPartida):
		return datos
	await _pausa(1.5)
	await _foto(carpeta, "humo_continuar")
	var pantalla: PantallaPartida = _pantalla
	var tablero: Tablero = pantalla.tablero
	datos["continuar"] = true
	datos["continuar_3d"] = Tablero3D.es_3d(tablero)
	var casillas: Rect2 = tablero.casillas_en_pantalla()
	var sitio: Rect2 = Rect2(tablero.global_position, Vector2(tablero.lado, tablero.lado))
	datos["continuar_casillas"] = [casillas.position.x, casillas.position.y, casillas.size.x, casillas.size.y]
	datos["continuar_sitio"] = [sitio.position.x, sitio.position.y, sitio.size.x, sitio.size.y]
	datos["continuar_ventana"] = [get_viewport_rect().size.x, get_viewport_rect().size.y]
	datos["continuar_encuadre"] = Tablero.encuadre_bueno(casillas, sitio, get_viewport_rect())
	# Si le toca al rival, se le espera.
	desde = Time.get_ticks_msec()
	while (tablero.ocupado_del_todo() or not tablero.mueve_humano[pantalla.partida.turno()]) and Time.get_ticks_msec() - desde < 25000:
		await get_tree().process_frame
		tablero = pantalla.tablero
	var antes: int = pantalla.partida.jugadas.size()
	for j: int in pantalla.partida.posicion.legales():
		var origen: Vector2 = tablero.punto_global_de(Posicion.desde_de(j))
		var destino: Vector2 = tablero.punto_global_de(Posicion.hacia_de(j))
		# Una jugada sin promocion cuyo destino no quede tapado por la cabeza de otra pieza.
		if Posicion.marca_de(j) != 0 or Posicion.promocion_de(j) != 0 or tablero.casilla_en_global(origen) != Posicion.desde_de(j) \
				or tablero.casilla_en_global(destino) != Posicion.hacia_de(j):
			continue
		await _clic_en(origen)
		await _clic_en(destino)
		datos["continuar_jugada"] = Posicion.nombre_casilla(Posicion.desde_de(j)) + Posicion.nombre_casilla(Posicion.hacia_de(j))
		break
	desde = Time.get_ticks_msec()
	while pantalla.partida.jugadas.size() <= antes and Time.get_ticks_msec() - desde < 3000:
		await get_tree().process_frame
	datos["continuar_mover"] = pantalla.partida.jugadas.size() > antes
	await _pausa(0.8)
	await _foto(carpeta, "humo_mover")
	# Y el rival contesta (si es contra el bot): la partida de verdad sigue despues de continuar.
	if pantalla.hay_bot() and datos["continuar_mover"]:
		desde = Time.get_ticks_msec()
		while pantalla.partida.jugadas.size() <= antes + 1 and not pantalla.partida.terminada() and Time.get_ticks_msec() - desde < 25000:
			await get_tree().process_frame
		# Vale solo si el rival jugo de verdad (una partida que termina sin su jugada no cuenta).
		datos["continuar_rival"] = pantalla.partida.jugadas.size() > antes + 1
		await _pausa(1.0)
	return datos


# --- Vista 3D: medida por calidad, capturas y video (tools/medir_3d.sh) ------------------------------------------------

## Mide los fotogramas de cada calidad con la exhibicion del menu en 3D (sin sincronia vertical, para ver lo que cuesta
## de verdad), guarda una captura de cada una y despues fotografia la partida, una captura rompiendose, los destinos,
## el mate y la revision en calidad alta. Con --solo-video hace solo el recorrido, a ritmo de video (--write-movie).
func _medir_3d(carpeta: String, solo_video: bool) -> void:
	# Esto restablece los ajustes: solo con el perfil aislado de tools/medir_3d.sh, nunca con el del jugador.
	if not "/logs/appdata/" in OS.get_user_data_dir().replace("\\", "/") and not OS.has_environment("OCTAVA_PRUEBAS_SIN_AISLAR"):
		print("VISTA 3D ABORTADA: la carpeta de datos es la real del jugador (", OS.get_user_data_dir(), "). Usa bash tools/medir_3d.sh.")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(carpeta)
	Ajustes.restablecer()
	Ajustes.poner("idioma", "es")
	Ajustes.poner("giro_auto", false)
	Ajustes.poner("hablar", 1)
	Ajustes.poner("sabe_mover", true)
	Ajustes.poner("vista_3d", true)
	if not solo_video and not "--solo-capturas" in OS.get_cmdline_user_args():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		var informe: Dictionary = {"adaptador": RenderingServer.get_video_adapter_name(),
			"api": RenderingServer.get_video_adapter_api_version(), "ventana": [get_window().size.x, get_window().size.y],
			"fecha": Time.get_datetime_string_from_system(), "niveles": {}}
		for nivel: int in 4:
			Ajustes.poner("calidad_3d", nivel)
			_ir_al_menu()
			var menu: PantallaMenu = _pantalla
			menu._empezar_exhibicion()
			await _pausa(1.5)
			var datos: Dictionary = await _medir_fotogramas(menu, 8.0)
			(informe["niveles"] as Dictionary)[str(nivel)] = datos
			print("MEDIDA3D calidad=%d | fps=%.0f | media=%.2f ms | p95=%.2f ms | p99=%.2f ms | máx=%.2f ms | >20 ms=%d | GPU media=%.2f ms | GPU máx=%.2f ms" % [
				nivel, datos["fps"], datos["media_ms"], datos["p95_ms"], datos["p99_ms"], datos["max_ms"], datos["sobre_20ms"],
				datos["gpu_media_ms"], datos["gpu_max_ms"]])
			for tiron: String in datos["tirones"]:
				print("   tiron ", tiron)
			await _foto(carpeta, "3d_calidad_%d" % nivel)
		var archivo: FileAccess = FileAccess.open(carpeta.path_join("medida_3d.json"), FileAccess.WRITE)
		if archivo != null:
			archivo.store_string(JSON.stringify(informe, "  "))
			archivo.close()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
		Calidad3D.aplicar_limite_fps(false)
	Ajustes.poner("calidad_3d", 2)
	_ir_al_menu()
	var exhibicion: PantallaMenu = _pantalla
	exhibicion._empezar_exhibicion()
	for _i: int in 9:
		await exhibicion._avanzar_demo()
	await _pausa(2.5 if solo_video else 0.8)
	await _foto(carpeta, "3d_menu")
	exhibicion._detener_exhibicion()
	_ir_a_partida({"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "sin"})
	var pantalla: PantallaPartida = _pantalla
	await _pausa(1.0)
	for san: String in "e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d4 exd4 cxd4 Bb4+".split(" "):
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
		await pantalla.tablero.animacion_terminada
		if solo_video:
			await _pausa(0.45)
	await _pausa(0.6)
	await _foto(carpeta, "3d_jaque")
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "Nc3"))
	await pantalla.tablero.animacion_terminada
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "Nxe4"))
	await _pausa(0.32)
	await _foto(carpeta, "3d_captura")
	await _pausa(1.8)
	pantalla.tablero._al_presionar(pantalla.tablero._centro(Posicion.casilla_de("d1")))
	pantalla.tablero._al_soltar(pantalla.tablero._centro(Posicion.casilla_de("d1")))
	await _pausa(0.4)
	await _foto(carpeta, "3d_destinos")
	pantalla.tablero._deseleccionar()
	for clave: String in ["marmol", "pizarra", "torneo"]:
		Ajustes.poner("tablero", clave)
		await _pausa(1.2 if solo_video else 0.3)
		await _foto(carpeta, "3d_tablero_" + clave)
	Ajustes.poner("tablero", "nogal")
	pantalla.empezar({"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "sin"})
	await _pausa(0.6)
	for san: String in "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#".split(" "):
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
		await pantalla.tablero.animacion_terminada
		if solo_video:
			await _pausa(0.5)
	await _pausa(0.9)
	await _foto(carpeta, "3d_mate")
	await _pausa(1.6)
	_ir_a_revision(pantalla.partida, "menu")
	var revision: PantallaRevision = _pantalla
	var inicio: int = Time.get_ticks_msec()
	while revision._informe.is_empty() and Time.get_ticks_msec() - inicio < 60000:
		await get_tree().process_frame
	var ultima_media: int = revision.partida.jugadas.size() - 1
	revision._mostrar(ultima_media - 1)
	await _pausa(1.0)
	await _foto(carpeta, "3d_revision")
	## El mate tiene siete medias jugadas. Los indices mayores que seis repetian la ultima posicion.
	for atras: int in [0, 1, 2, 3, 2, 1, 0]:
		revision._mostrar(ultima_media - atras)
		await _pausa(0.7 if solo_video else 0.1)
	Ajustes.poner("vista_3d", false)
	## Dejar terminar el fundido de vuelta a 2D antes de desmontar la escena de prueba.
	await _pausa(0.6)
	Ajustes.poner("giro_auto", true)
	# La musica se suelta unos cuadros antes de salir: si no, su flujo queda vivo al cerrar y Godot lo cuenta como fuga.
	Musica.cerrar()
	for _i: int in 3:
		await get_tree().process_frame
	_cerrar()


## Intervalo entre fotogramas y tiempo de GPU (vista 3D mas la ventana) durante unos segundos de exhibicion.
func _medir_fotogramas(menu: PantallaMenu, segundos: float) -> Dictionary:
	var vista: SubViewport = (menu.tablero as Tablero3D)._vista
	var rid_3d: RID = vista.get_viewport_rid()
	var rid_ventana: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid_3d, true)
	RenderingServer.viewport_set_measure_render_time(rid_ventana, true)
	var muestras: Array[float] = []
	var gpu: Array[float] = []
	var anterior: int = Time.get_ticks_usec()
	var fin: int = anterior + int(segundos * 1000000.0)
	var tirones: PackedStringArray = []
	while Time.get_ticks_usec() < fin:
		if not menu.exhibiendo():
			menu._empezar_exhibicion()
		menu._espera = minf(menu._espera, 0.5)
		await get_tree().process_frame
		var ahora: int = Time.get_ticks_usec()
		muestras.append((ahora - anterior) / 1000.0)
		if muestras.back() > 12.0:
			tirones.append("cuadro %d: %.1f ms (jugada %d de la exhibicion)" % [muestras.size(), muestras.back(), menu._paso_demo])
		anterior = ahora
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid_3d)
			+ RenderingServer.viewport_get_measured_render_time_gpu(rid_ventana))
	RenderingServer.viewport_set_measure_render_time(rid_3d, false)
	RenderingServer.viewport_set_measure_render_time(rid_ventana, false)
	var lentos: int = 0
	var suma: float = 0.0
	for ms: float in muestras:
		suma += ms
		lentos += int(ms > 20.0)
	var suma_gpu: float = 0.0
	for ms: float in gpu:
		suma_gpu += ms
	muestras.sort()
	gpu.sort()
	var n: int = muestras.size()
	return {"cuadros": n, "fps": n / segundos, "media_ms": suma / n, "p95_ms": muestras[floori((n - 1) * 0.95)],
		"p99_ms": muestras[floori((n - 1) * 0.99)], "max_ms": muestras.back(), "sobre_20ms": lentos,
		"gpu_media_ms": suma_gpu / maxi(1, gpu.size()), "gpu_p95_ms": gpu[floori((gpu.size() - 1) * 0.95)],
		"gpu_max_ms": gpu.back(), "tirones": tirones}


# --- Capturas automaticas -------------------------------------------------------------------------------------------

func _foto(carpeta: String, nombre: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(carpeta.path_join(nombre + ".png"))
	print("Captura: ", nombre)


func _pausa(segundos: float) -> void:
	var espera: Tween = create_tween()
	espera.tween_interval(segundos)
	await espera.finished


## Capturas de "Aprender", con un progreso de muestra en un archivo aparte (el del jugador no se toca).
func _capturar_aprender(carpeta: String, revision: PantallaRevision) -> void:
	var real: String = Progreso.ruta
	Guardado.borrar("user://capturas_aprender.json")
	Progreso.reiniciar("user://capturas_aprender.json")
	var hoy: int = Repaso.hoy()
	for i: int in 12:
		Progreso.anotar_puzzle("muestra%d" % i, 1150, true, hoy - 1)
	Progreso.anotar_puzzle("muestra", 1150, true, hoy)
	Progreso.calificar("ap:italiana", true, hoy - 3)
	Progreso.calificar("ap:siciliana", false, hoy - 1)
	Progreso.marcar("lecciones", "valor")
	revision.guardar_errores(1)
	Logros.revisar(hoy)
	_ir_a_aprender()
	await _foto(carpeta, "20_aprender")
	_ir_a_estudio("puzzles")
	var puzzle: PantallaPuzzle = _pantalla
	await _pausa(1.4)
	await _foto(carpeta, "21_puzzle")
	puzzle._pista()
	await _foto(carpeta, "21_puzzle_pista")
	puzzle._solucion()
	await _pausa(4.0)
	puzzle._por_que()
	await _foto(carpeta, "21_puzzle_resuelto")
	_ir_a_estudio("diario")
	await _pausa(1.4)
	await _foto(carpeta, "22_puzzle_del_dia")
	_ir_a_estudio("errores")
	await _pausa(0.4)
	await _foto(carpeta, "23_tus_errores")
	_ir_a_estudio("aperturas")
	var aperturas: PantallaAperturas = _pantalla
	aperturas.mostrar(AperturasIdeas.por_clave("najdorf"))
	await _foto(carpeta, "24_aperturas")
	aperturas.practicar_linea()
	await _pausa(1.6)
	aperturas._al_elegir(Notacion.de_san(aperturas._posicion, "e5"))
	await _foto(carpeta, "24_aperturas_practica")
	_ir_a_estudio("lecciones")
	var lecciones: PantallaLecciones = _pantalla
	lecciones.abrir(Lecciones.por_clave("horquilla"))
	await _foto(carpeta, "25_leccion")
	_ir_a_estudio("finales")
	var finales: PantallaFinales = _pantalla
	finales.empezar(Finales.por_clave("lucena"))
	await _foto(carpeta, "26_final")
	Ajustes.poner("idioma", "en")
	_ir_a_aprender()
	await _foto(carpeta, "20_aprender_ingles")
	_ir_a_estudio("aperturas")
	await _foto(carpeta, "24_aperturas_ingles")
	Ajustes.poner("idioma", "es")
	Guardado.borrar("user://capturas_aprender.json")
	Progreso.reiniciar(real)


## Capturas de la escalera de rivales, con un nivel de muestra en un archivo aparte (el del jugador no se toca).
func _capturar_rivales(carpeta: String) -> void:
	var real: String = MiNivel.ruta
	Guardado.borrar("user://capturas_nivel.json")
	MiNivel.reiniciar("user://capturas_nivel.json")
	var hoy: int = Repaso.hoy()
	for dato: Array in [["nico", 1.0], ["rosa", 1.0], ["tomas", 1.0], ["lucia", 0.0], ["beto", 1.0], ["lucia", 0.5]]:
		var rival: Dictionary = Rivales.por_id(str(dato[0]))
		MiNivel.anotar_encuentro(str(dato[0]), float(dato[1]), true)
		MiNivel.anotar("rapida", str(dato[0]), float(Rivales.elo_de(rival)), Rivales.desviacion_de(rival), float(dato[1]), hoy)
	Ajustes.poner("ritmo", "10+0")
	_ir_a_rivales()
	await _foto(carpeta, "40_rivales")
	(_pantalla as PantallaRivales).elegir("elena")
	await _foto(carpeta, "40_rivales_elena")
	Ajustes.poner("idioma", "en")
	_ir_a_rivales()
	await _foto(carpeta, "40_rivales_ingles")
	Ajustes.poner("idioma", "es")
	_ir_a_rivales()
	(_pantalla as PantallaRivales).elegir(BotJuan.ID)
	await _foto(carpeta, "42_bot_juan")
	# Los modos de la Fase 6: Chess960, Armagedon, ventaja y mano y cerebro entre dos.
	_ir_a_partida({"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "5+3", "variante": "960", "numero960": 356, "reloj_modo": "bronstein"})
	await _pausa(0.4)
	await _foto(carpeta, "50_modo_960")
	_ir_a_partida({"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "sin", "variante": "armagedon"})
	await _pausa(0.4)
	await _foto(carpeta, "51_modo_armagedon")
	_ir_a_partida({"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "sin", "variante": "cerebro"})
	await _pausa(0.4)
	await _foto(carpeta, "52_modo_cerebro")
	(_pantalla as PantallaPartida)._decir_pieza(Posicion.CABALLO)
	await _pausa(0.3)
	await _foto(carpeta, "52_modo_cerebro_dicho")
	Guardado.borrar(Guardado.EN_CURSO)
	_ir_a_partida({"modo": "bot", "rival": "lucia", "nivel": 3, "color": 0, "ritmo": "10+0", "clasificada": true})
	var pantalla: PantallaPartida = _pantalla
	await _pausa(0.4)
	await _foto(carpeta, "41_rival_saludo")
	var jugadas: int = 0
	for san: String in ["e4", "d4", "Nc3", "Nf3", "Bd3", "O-O", "Re1"]:
		var j: int = Notacion.de_san(pantalla.partida.posicion, san)
		if j == Posicion.JUGADA_NULA:
			break
		pantalla._jugar(j)
		jugadas += 2
		var inicio: int = Time.get_ticks_msec()
		while pantalla.partida.jugadas.size() < jugadas and Time.get_ticks_msec() - inicio < 20000:
			await get_tree().process_frame
		await _pausa(0.5)
	await _foto(carpeta, "41_rival_partida")
	pantalla._rendirse()
	await _pausa(1.8)
	await _foto(carpeta, "41_rival_final")
	Guardado.borrar("user://capturas_nivel.json")
	MiNivel.reiniciar(real)


func _capturar(carpeta: String) -> void:
	DirAccess.make_dir_recursive_absolute(carpeta)
	Ajustes.restablecer()
	Ajustes.poner("idioma", "es")
	Ajustes.poner("giro_auto", false)
	# Las capturas no hablan en voz alta (solo texto): la maquina puede estar en uso.
	Ajustes.poner("hablar", 1)
	# El mismo recorrido en 3D (OCTAVA_VISTA_3D=1) o con otra escala de interfaz (OCTAVA_ESCALA=0.5 en una ventana de
	# 1920x1080 acomoda todo como una pantalla 4K a 100 %): para revisar cada pantalla que lleva al tablero.
	var vista_de_antes: bool = bool(Ajustes.leer("vista_3d"))
	if OS.get_environment("OCTAVA_VISTA_3D") == "1":
		Ajustes.poner("vista_3d", true)
	_aplicar_ventana()
	_ir_al_inicio()
	await _pausa(1.3)
	await _foto(carpeta, "00_inicio_sube")
	await _pausa(1.05)
	await _foto(carpeta, "00_inicio_crece")
	await _pausa(0.42)
	await _foto(carpeta, "00_inicio_corona")
	await _pausa(0.4)
	await _foto(carpeta, "00_inicio_estalla")
	await _pausa(1.0)
	await _foto(carpeta, "00_inicio")
	_ir_al_menu()
	await _pausa(1.2)
	await _foto(carpeta, "01_menu")
	# La partida de exhibicion: unas jugadas seguidas (sin esperar el ritmo de verdad) para verla con su rotulo.
	var menu: PantallaMenu = _pantalla
	menu._empezar_exhibicion()
	for _i: int in 11:
		await menu._avanzar_demo()
	await _pausa(0.8)
	await _foto(carpeta, "01_menu_exhibicion")
	menu._detener_exhibicion()
	(_pantalla as PantallaMenu)._mostrar_nueva()
	await _foto(carpeta, "01_menu_partida_nueva")
	_ir_a_partida({"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "5+3"})
	var pantalla: PantallaPartida = _pantalla
	await _foto(carpeta, "02_inicio")
	# Hasta aqui se ve la pista de como mover (primera vez); el resto de capturas, como las ve quien ya jugo.
	Ajustes.poner("sabe_mover", true)
	for san: String in "e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d4 exd4 cxd4 Bb4+".split(" "):
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
		await pantalla.tablero.animacion_terminada
	# El narrador acaba de comentar el jaque (nombro la apertura unas jugadas antes).
	await _foto(carpeta, "03_jaque")
	# Una captura a medio romperse.
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "Nc3"))
	await pantalla.tablero.animacion_terminada
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "Nxe4"))
	await _pausa(0.34)
	await _foto(carpeta, "04_captura")
	await _pausa(0.6)
	# Seleccion con destinos.
	pantalla.tablero._al_presionar(pantalla.tablero._centro(Posicion.casilla_de("d1")))
	pantalla.tablero._al_soltar(pantalla.tablero._centro(Posicion.casilla_de("d1")))
	await _foto(carpeta, "05_destinos")
	pantalla.tablero._deseleccionar()
	pantalla._tablas()
	await _foto(carpeta, "05_oferta_de_tablas")
	pantalla._cerrar_dialogo()
	# Los cinco juegos de piezas y los cuatro tableros.
	var tableros: Array = Estilo.TABLEROS.keys()
	for i: int in Estilo.PIEZAS.size():
		Ajustes.poner("piezas", Estilo.PIEZAS[i])
		Ajustes.poner("tablero", str(tableros[i % tableros.size()]))
		await _foto(carpeta, "10_%s_%s" % [Estilo.PIEZAS[i], str(tableros[i % tableros.size()])])
	Ajustes.poner("piezas", "chessnut")
	Ajustes.poner("tablero", "nogal")
	# Mate y final.
	pantalla.empezar({"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "sin"})
	for san: String in "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#".split(" "):
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
		await pantalla.tablero.animacion_terminada
	await _pausa(1.6)
	await _foto(carpeta, "06_mate")
	var jugada: Partida = pantalla.partida
	_ir_a_revision(jugada, "menu")
	var revision: PantallaRevision = _pantalla
	var inicio: int = Time.get_ticks_msec()
	while revision._informe.is_empty() and Time.get_ticks_msec() - inicio < 60000:
		await get_tree().process_frame
	revision._mostrar(5)
	await _foto(carpeta, "07_revision")
	revision.por_que()
	await _foto(carpeta, "07_revision_por_que")
	# La tarjeta de la partida, su imagen exportada y el GIF del mejor momento (a la carpeta de capturas).
	Exportar.carpeta_forzada = carpeta.path_join("exportado")
	revision.abrir_tarjeta()
	await _foto(carpeta, "30_tarjeta")
	print("Exportado: ", await revision.exportar_imagen())
	print("Exportado: ", await revision.exportar_gif())
	await _foto(carpeta, "30_tarjeta_exportada")
	revision.cerrar_tarjeta()
	await _capturar_aprender(carpeta, revision)
	_ir_a_partidas()
	await _foto(carpeta, "08_mis_partidas")
	_ir_al_album()
	await _foto(carpeta, "31_album")
	Exportar.carpeta_forzada = ""
	await _capturar_rivales(carpeta)
	Ajustes.poner("hablar", 2)
	# En las capturas no hay clave ni red: un servicio de mentira deja ver los ajustes de voz como los vera el jugador.
	Voz.transporte = func(_texto: String, _voz: String, _modelo: String, al_terminar: Callable) -> void:
		al_terminar.call(0, PackedByteArray())
	_ir_a_ajustes()
	await _foto(carpeta, "09_ajustes")
	for hijo: Node in _pantalla.find_children("*", "ScrollContainer", true, false):
		(hijo as ScrollContainer).scroll_vertical = 760
	await _foto(carpeta, "09_ajustes_comentarios")
	for hijo: Node in _pantalla.find_children("*", "ScrollContainer", true, false):
		(hijo as ScrollContainer).scroll_vertical = 100000
	await _foto(carpeta, "09_ajustes_abajo")
	Ajustes.poner("idioma", "en")
	Ajustes.poner("escala", 1.15)
	_ir_a_ajustes()
	await _foto(carpeta, "09_ajustes_ingles_115")
	Voz.transporte = Callable()
	Ajustes.poner("idioma", "es")
	Ajustes.poner("escala", 1.0)
	Ajustes.poner("giro_auto", true)
	# El perfil de las capturas es el mismo de las pruebas: la vista queda como estaba (una corrida en 3D dejaba el 3D
	# puesto y la siguiente tanda de pruebas, que da por hecho el 2D, fallaba en el arrastre).
	Ajustes.poner("vista_3d", vista_de_antes)
	_cerrar()
