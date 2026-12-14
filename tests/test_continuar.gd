extends RefCounted
## Continuar una partida a medias. En la 0.7.0, al continuar en 3D el tablero se veia lejano y corrido y las piezas no
## se dejaban tocar: la pantalla, mientras se armaba con la lista de jugadas ya escrita, le daba al tablero un hueco
## mas grande que la ventana por un instante; al volver a su tamano, la caja de la imagen 3D se quedaba con el grande y
## el raton y la camara contaban con una escala que no era la de la imagen. Aqui se continua de verdad (con el archivo
## tal como lo deja el programa, numeros con decimales incluidos) y se mueve con eventos reales de raton, teclado y
## mando, en 2D y en 3D, tras cambiar de vista, con una animacion a medias y por los demas caminos que llevan al tablero.

## El archivo de Juan del 11 dic 2026 (0.7.0), contra el bot y con reloj.
const GUARDADA_070: String = '{"comentarios":{"0":"[%clk 0:10:00]","1":"[%clk 0:09:59]"},"config":{"color":0.0,"modo":"bot","nivel":3.0,"ritmo":"10+0"},"fecha":"2026.12.11","oferta_en":-100,"reloj":[561222,594355],"ucis":["e2e4","c7c5","d1h5","g8f6","h5c5","e7e6","d2d4","f8c5","d4c5","b7b6","c5b6","d8b6"],"version":1}'
## Como lo dejaba la 0.6.0 (mismo formato, version 1): entre dos personas, sin reloj y jugando las negras abajo.
const GUARDADA_060: String = '{"version":1,"oferta_en":-100,"config":{"modo":"amigo","nivel":3.0,"color":1.0,"ritmo":"sin"},"ucis":["e2e4","e7e5","g1f3","b8c6","f1b5"],"reloj":[0,0],"comentarios":{},"fecha":"2026.12.09"}'
const MANERAS: Array[String] = ["clics", "arrastre", "teclado", "mando"]

var _ajustes: Dictionary = {}


## Estas pruebas escriben y borran la partida a medias, partidas guardadas y el estado de la guia: solo corren con la
## carpeta de datos que tools/check.sh aparta para las pruebas (logs/appdata de este mismo proyecto), nunca con otra.
const SOLO_PRUEBAS: String = "esta prueba escribe y borra partidas y la guia: solo corre con el perfil de pruebas (bajo logs/)"


func _perfil_de_pruebas() -> bool:
	return es_el_perfil_de_pruebas(OS.get_user_data_dir(), ProjectSettings.globalize_path("res://"))


## Solo vale la carpeta que tools/check.sh aparta para las pruebas: logs/appdata dentro de este mismo proyecto. No
## basta con que la ruta lleve «logs» en alguna parte, ni vale la del jugador.
static func es_el_perfil_de_pruebas(carpeta_de_datos: String, proyecto: String) -> bool:
	var carpeta: String = carpeta_de_datos.replace("\\", "/").to_lower()
	var raiz: String = proyecto.replace("\\", "/").to_lower().trim_suffix("/")
	return not raiz.is_empty() and carpeta.begins_with(raiz + "/logs/appdata/")


## Lo que estas pruebas escriben y borran en la carpeta de datos de pruebas: se guarda como estaba antes de la primera
## y se devuelve al terminar (una partida a medias que ya hubiera ahi no se pierde).
const DATOS_QUE_SE_TOCAN: Array[String] = [Guardado.EN_CURSO, GuiaInicio.EN_CURSO, GuiaInicio.RUTA]

var _datos_de_antes: Dictionary = {}
var _hay_copia: bool = false


func _antes(tres_d: bool) -> void:
	if not _hay_copia:
		_hay_copia = true
		for clave: String in ["vista_3d", "velocidad", "giro_auto", "sabe_mover", "hablar", "confirmar_rendicion"]:
			_ajustes[clave] = Ajustes.leer(clave)
		for ruta: String in DATOS_QUE_SE_TOCAN:
			_datos_de_antes[ruta] = Guardado.leer_json(ruta, null)
			# Cada prueba empieza sin partida a medias ni guia empezada; si las necesita, las escribe ella.
			Guardado.borrar(ruta)
	# Como de fabrica: rendirse pregunta antes (las pruebas no dependen de como haya quedado el perfil de pruebas).
	Ajustes.poner("confirmar_rendicion", true)
	Ajustes.poner("vista_3d", tres_d)
	Ajustes.poner("velocidad", 0.0)
	Ajustes.poner("giro_auto", false)
	Ajustes.poner("sabe_mover", true)
	Ajustes.poner("hablar", 0)
	Tablero.con_teclas = false
	Tablero.con_mando = false


func _despues(arbol: SceneTree, pantalla: Node) -> void:
	if pantalla != null:
		pantalla.queue_free()
	await arbol.process_frame
	await arbol.process_frame
	for clave: Variant in _ajustes:
		Ajustes.poner(str(clave), _ajustes[clave])
	for ruta: String in DATOS_QUE_SE_TOCAN:
		if _datos_de_antes.get(ruta) == null:
			Guardado.borrar(ruta)
		else:
			Guardado.escribir_json(ruta, _datos_de_antes[ruta])
	_datos_de_antes.clear()
	_hay_copia = false
	Tablero.con_teclas = false
	Tablero.con_mando = false
	if arbol.root.size != Vector2i(1600, 900):
		arbol.root.size = Vector2i(1600, 900)


func _cuadros(arbol: SceneTree, cuantos: int = 4, ventana: Vector2i = Vector2i(1600, 900)) -> void:
	if arbol.root.size != ventana:
		arbol.root.size = ventana
	for _i: int in cuantos:
		await arbol.process_frame


func _abrir(arbol: SceneTree, guardada_json: String, config: Dictionary = {}) -> PantallaPartida:
	return await _abrir_en(arbol, guardada_json, Vector2i(1600, 900), config)


func _abrir_en(arbol: SceneTree, guardada_json: String, ventana: Vector2i, config: Dictionary = {}) -> PantallaPartida:
	var pantalla: PantallaPartida = PantallaPartida.new()
	if guardada_json.is_empty():
		pantalla.config = config
	else:
		var guardada: Dictionary = JSON.parse_string(guardada_json)
		pantalla.config = guardada["config"]
		pantalla.reanudar = guardada
	arbol.root.add_child(pantalla)
	await _cuadros(arbol, 4, ventana)
	return pantalla


func test_continuar_conserva_el_extra_ya_usado_del_reloj(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var fallos: PackedStringArray = []
	for modo: String in ["bronstein", "retraso"]:
		_antes(false)
		var config: Dictionary = {"modo": "amigo", "nivel": 2, "color": 0, "ritmo": "5+3", "reloj_modo": modo}
		var pantalla: PantallaPartida = await _abrir(arbol, "", config)
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e4"))
		pantalla.reloj.avanzar(2000)
		if not pantalla.guardar_en_curso():
			fallos.append("%s: no se pudo guardar" % modo)
		else:
			var datos: Dictionary = Guardado.leer_json(Guardado.EN_CURSO, {})
			pantalla.empezar(datos["config"], datos)
			pantalla.reloj.avanzar(2000)
			pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e5"))
			# Cuatro segundos de turno, de los que el reloj solo debe descontar uno.
			if pantalla.reloj.restante_ms[Posicion.NEGRO] != 299000:
				fallos.append("%s: quedaron %d ms en vez de 299000" % [modo, pantalla.reloj.restante_ms[Posicion.NEGRO]])
		await _despues(arbol, pantalla)
	return "; ".join(fallos)


func test_el_mate_se_guarda_antes_de_animarlo(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	_antes(false)
	var pantalla: PantallaPartida = await _abrir(arbol, "", {"modo": "amigo", "nivel": 2, "color": 0, "ritmo": "5+3"})
	for san: String in ["f3", "e5", "g4"]:
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
	var evento: String = "Prueba de mate %d" % Time.get_ticks_usec()
	pantalla.partida.etiquetas["Event"] = evento
	Ajustes.poner("velocidad", 1.0)
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "Qh4#"))
	var animando: bool = pantalla.tablero.ocupado_del_todo()
	var hay_reloj: bool = pantalla.reloj.activo >= 0
	# Cerrar la pantalla en el cuadro del mate, sin esperar al vuelo de la dama.
	pantalla.free()
	var coincide: bool = false
	for archivo: String in DirAccess.get_files_at("user://partidas"):
		var pgn: String = FileAccess.get_file_as_string("user://partidas/" + archivo)
		if '[Event "%s"]' % evento in pgn and '[Result "0-1"]' in pgn:
			coincide = true
			break
	await _despues(arbol, null)
	if not animando:
		return "la prueba debe cerrar mientras la dama sigue en vuelo"
	if not coincide:
		return "al cerrar durante el mate ya debe existir el PGN con el resultado"
	return "el reloj debe quedar parado al dar mate" if hay_reloj else ""


## "" si el tablero se ve entero, en su sitio, y cada pieza se toca donde se ve.
func _se_ve_bien(tablero: Tablero) -> String:
	if tablero is Tablero3D:
		var tres: Tablero3D = tablero
		if not tres.imagen_cuadrada():
			return "la caja de la imagen 3D mide %s y la imagen %s" % [tres._caja.size, tres._vista.size]
	var sitio: Rect2 = Rect2(tablero.global_position, Vector2(tablero.lado, tablero.lado))
	var casillas: Rect2 = tablero.casillas_en_pantalla()
	if not Tablero.encuadre_bueno(casillas, sitio, tablero.get_viewport_rect()):
		return "el tablero se ve en %s y su sitio es %s (ventana %s)" % [casillas, sitio, tablero.get_viewport_rect().size]
	for casilla: int in 64:
		if tablero.posicion.pieza(casilla) != 0 and tablero.casilla_en_global(tablero.punto_global_de(casilla)) != casilla:
			return "tocar la pieza de %s donde se ve da otra casilla" % Posicion.nombre_casilla(casilla)
	return ""


func _raton(arbol: SceneTree, punto: Vector2, presionado: bool) -> void:
	var evento: InputEventMouseButton = InputEventMouseButton.new()
	evento.button_index = MOUSE_BUTTON_LEFT
	evento.pressed = presionado
	evento.position = punto
	evento.global_position = punto
	evento.button_mask = MOUSE_BUTTON_MASK_LEFT if presionado else (0 as MouseButtonMask)
	arbol.root.push_input(evento, true)


func _mover_raton(arbol: SceneTree, desde: Vector2, hasta: Vector2) -> void:
	var evento: InputEventMouseMotion = InputEventMouseMotion.new()
	evento.position = hasta
	evento.global_position = hasta
	evento.relative = hasta - desde
	evento.button_mask = MOUSE_BUTTON_MASK_LEFT
	arbol.root.push_input(evento, true)


## Una pulsacion de la cruceta o del boton de aceptar (mando) o de las flechas e Intro (teclado).
func _pulsar(arbol: SceneTree, manera: String, que: String) -> void:
	for presionado: bool in [true, false]:
		if manera == "mando":
			var botones: Dictionary = {"arriba": JOY_BUTTON_DPAD_UP, "abajo": JOY_BUTTON_DPAD_DOWN,
				"izquierda": JOY_BUTTON_DPAD_LEFT, "derecha": JOY_BUTTON_DPAD_RIGHT, "aceptar": JOY_BUTTON_A}
			var boton: InputEventJoypadButton = InputEventJoypadButton.new()
			boton.button_index = botones[que]
			boton.pressed = presionado
			boton.pressure = 1.0 if presionado else 0.0
			arbol.root.push_input(boton, true)
		else:
			var teclas: Dictionary = {"arriba": KEY_UP, "abajo": KEY_DOWN, "izquierda": KEY_LEFT, "derecha": KEY_RIGHT,
				"aceptar": KEY_ENTER}
			var tecla: InputEventKey = InputEventKey.new()
			tecla.keycode = teclas[que]
			tecla.physical_keycode = teclas[que]
			tecla.pressed = presionado
			arbol.root.push_input(tecla, true)


func _llevar_cursor(arbol: SceneTree, tablero: Tablero, casilla: int, manera: String) -> bool:
	for _i: int in 24:
		if tablero._cursor == casilla:
			return true
		if tablero._cursor < 0:
			_pulsar(arbol, manera, "arriba")
			continue
		var columnas: int = (casilla & 7) - (tablero._cursor & 7)
		var filas: int = (casilla >> 3) - (tablero._cursor >> 3)
		if tablero.orientacion == 1:
			columnas = -columnas
			filas = -filas
		if columnas != 0:
			_pulsar(arbol, manera, "derecha" if columnas > 0 else "izquierda")
		else:
			_pulsar(arbol, manera, "arriba" if filas > 0 else "abajo")
	return tablero._cursor == casilla


## Una jugada sencilla (sin promocion ni enroque) cuyo destino se pueda tocar: en 3D la cabeza de otra pieza puede
## tapar una casilla vacia de detras.
func _jugada_facil(tablero: Tablero, salvo: int = 0) -> int:
	for j: int in tablero.posicion.legales():
		if j == salvo or Posicion.marca_de(j) != 0 or Posicion.promocion_de(j) != 0:
			continue
		if tablero.casilla_en_global(tablero.punto_global_de(Posicion.hacia_de(j))) == Posicion.hacia_de(j):
			return j
	return 0


## Hace una jugada con eventos de verdad enviados a la ventana. "" si la partida la recibio.
func _mover(arbol: SceneTree, pantalla: PantallaPartida, manera: String) -> String:
	return await _mover_en(arbol, pantalla, manera, Vector2i(1600, 900))


func _mover_en(arbol: SceneTree, pantalla: PantallaPartida, manera: String, ventana: Vector2i) -> String:
	var tablero: Tablero = pantalla.tablero
	var antes: int = pantalla.partida.jugadas.size()
	var j: int = _jugada_facil(tablero)
	if j == 0:
		return "no hay una jugada sencilla que probar"
	var desde: int = Posicion.desde_de(j)
	var hacia: int = Posicion.hacia_de(j)
	var a: Vector2 = tablero.punto_global_de(desde)
	var b: Vector2 = tablero.punto_global_de(hacia)
	match manera:
		"clics":
			_raton(arbol, a, true)
			_raton(arbol, a, false)
			if not tablero._destinos.has(hacia):
				return "tras el primer clic no se ven los destinos (el tablero no recibio el clic)"
			_raton(arbol, b, true)
			_raton(arbol, b, false)
		"arrastre":
			_raton(arbol, a, true)
			if tablero._arrastrada == null:
				return "al presionar sobre la pieza no se levanta"
			_mover_raton(arbol, a, a.lerp(b, 0.5))
			_mover_raton(arbol, a.lerp(b, 0.5), b)
			_raton(arbol, b, false)
		_:
			_pulsar(arbol, manera, "arriba")
			tablero.tomar_foco()
			await _cuadros(arbol, 3, ventana)
			if not tablero.tiene_foco():
				return "con %s el tablero debe tomar el foco" % manera
			if not _llevar_cursor(arbol, tablero, desde, manera):
				return "con %s el cursor no llega a la pieza" % manera
			_pulsar(arbol, manera, "aceptar")
			if tablero._seleccion != desde:
				return "con %s, aceptar no elige la pieza" % manera
			if not _llevar_cursor(arbol, tablero, hacia, manera):
				return "con %s el cursor no llega al destino" % manera
			_pulsar(arbol, manera, "aceptar")
	await _cuadros(arbol, 3, ventana)
	if pantalla.partida.jugadas.size() != antes + 1 or pantalla.partida.jugadas[antes] != j:
		return "la jugada hecha con %s no llego a la partida" % manera
	return ""


func test_continuar_se_ve_y_se_mueve_de_todas_las_maneras(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var motivo: String = ""
	for tres_d: bool in [true, false]:
		for guardada: String in [GUARDADA_070, GUARDADA_060]:
			for manera: String in MANERAS:
				if not motivo.is_empty():
					break
				_antes(tres_d)
				var pantalla: PantallaPartida = await _abrir(arbol, guardada)
				var donde: String = "%s, guardado %s, %s: " % ["3D" if tres_d else "2D",
					"0.7.0" if guardada == GUARDADA_070 else "0.6.0", manera]
				var esperadas: int = (JSON.parse_string(guardada)["ucis"] as Array).size()
				if Tablero3D.es_3d(pantalla.tablero) != tres_d:
					motivo = donde + "la partida no abrio en la vista elegida"
				elif pantalla.partida.jugadas.size() != esperadas:
					motivo = donde + "no se repusieron las %d jugadas guardadas" % esperadas
				else:
					motivo = _se_ve_bien(pantalla.tablero)
					if motivo.is_empty():
						motivo = await _mover(arbol, pantalla, manera)
					if not motivo.is_empty():
						motivo = donde + motivo
				await _despues(arbol, pantalla)
	return motivo


func test_continuar_y_cambiar_de_vista(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	_antes(false)
	var pantalla: PantallaPartida = await _abrir(arbol, GUARDADA_060)
	var motivo: String = ""
	var maneras: Array[String] = ["clics", "arrastre", "mando", "teclado"]
	for vuelta: int in 4:
		var quiere_3d: bool = vuelta % 2 == 0
		Ajustes.poner("vista_3d", quiere_3d)
		await _cuadros(arbol, 5)
		if Tablero3D.es_3d(pantalla.tablero) != quiere_3d:
			motivo = "el cambio de vista %d no se hizo" % vuelta
		else:
			motivo = _se_ve_bien(pantalla.tablero)
			if motivo.is_empty():
				motivo = await _mover(arbol, pantalla, maneras[vuelta])
			if not motivo.is_empty():
				motivo = "tras cambiar a %s: %s" % ["3D" if quiere_3d else "2D", motivo]
		if not motivo.is_empty():
			break
	await _despues(arbol, pantalla)
	return motivo


## Con una jugada animandose: no se puede mover encima, la vista cambia al acabar y despues se juega normal.
func test_continuar_con_una_animacion_a_medias(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var motivo: String = ""
	for tres_d: bool in [true, false]:
		_antes(tres_d)
		Ajustes.poner("velocidad", 1.0)
		var pantalla: PantallaPartida = await _abrir(arbol, GUARDADA_060)
		var antes: int = pantalla.partida.jugadas.size()
		pantalla._jugar(_jugada_facil(pantalla.tablero))
		await arbol.process_frame
		if not pantalla.tablero.ocupado_del_todo():
			motivo = "la jugada debia estar animandose"
		# Un clic-clic a media animacion no mueve nada.
		var otra: int = _jugada_facil(pantalla.tablero)
		for casilla: int in [Posicion.desde_de(otra), Posicion.hacia_de(otra)]:
			_raton(arbol, pantalla.tablero.punto_global_de(casilla), true)
			_raton(arbol, pantalla.tablero.punto_global_de(casilla), false)
		if motivo.is_empty() and pantalla.partida.jugadas.size() != antes + 1:
			motivo = "se pudo mover mientras la jugada anterior se animaba"
		# Cambiar de vista a media animacion: espera a que acabe.
		Ajustes.poner("vista_3d", not tres_d)
		var inicio: int = Time.get_ticks_msec()
		while (pantalla.tablero.ocupado_del_todo() or Tablero3D.es_3d(pantalla.tablero) == tres_d) and Time.get_ticks_msec() - inicio < 5000:
			await arbol.process_frame
		Ajustes.poner("velocidad", 0.0)
		await _cuadros(arbol, 5)
		if motivo.is_empty() and Tablero3D.es_3d(pantalla.tablero) == tres_d:
			motivo = "la vista no cambio al terminar la animacion"
		if motivo.is_empty():
			motivo = _se_ve_bien(pantalla.tablero)
		if motivo.is_empty():
			motivo = await _mover(arbol, pantalla, "clics")
		if motivo.is_empty():
			motivo = await _mover(arbol, pantalla, "arrastre")
		await _despues(arbol, pantalla)
		if not motivo.is_empty():
			return "%s: %s" % ["de 3D a 2D" if tres_d else "de 2D a 3D", motivo]
	return motivo


## La raiz del fallo: al achicar el tablero 3D, la caja de la imagen se quedaba con el tamano grande.
func test_la_caja_3d_sigue_a_la_imagen_al_achicar(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	_antes(true)
	var tablero: Tablero3D = Tablero3D.new()
	tablero.lado = 720.0
	arbol.root.add_child(tablero)
	tablero.position = Vector2(300, 80)
	await _cuadros(arbol, 2)
	var motivo: String = ""
	for lado: float in [1304.0, 928.0, 240.0, 640.0]:
		tablero.cambiar_lado(lado)
		# Enseguida, sin esperar a ningun cuadro: el clic puede llegar antes.
		if not tablero.imagen_cuadrada():
			motivo = "con lado %d la caja mide %s y la imagen %s" % [int(lado), tablero._caja.size, tablero._vista.size]
			break
		await _cuadros(arbol, 2)
		# El de 1304 no cabe en la ventana de pruebas: su encuadre se mira en las pantallas; aqui, los que caben.
		motivo = _se_ve_bien(tablero) if lado <= 640.0 else ""
		if not motivo.is_empty():
			motivo = "con lado %d: %s" % [int(lado), motivo]
			break
	tablero.queue_free()
	await _despues(arbol, null)
	return motivo


## La camara encuadra segun la parte de la imagen que cabe en la ventana: si el tablero cambia de sitio (la pantalla
## se termina de acomodar) sin cambiar de tamano, tiene que volver a encuadrar.
func test_la_camara_vuelve_a_encuadrar_si_el_tablero_cambia_de_sitio(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	_antes(true)
	var tablero: Tablero3D = Tablero3D.new()
	tablero.lado = 640.0
	arbol.root.add_child(tablero)
	tablero.position = Vector2(-300, -300)
	await _cuadros(arbol, 3)
	tablero.position = Vector2(400, 120)
	await _cuadros(arbol, 3)
	var motivo: String = _se_ve_bien(tablero)
	tablero.queue_free()
	await _despues(arbol, null)
	return motivo


func test_el_hueco_del_tablero_nunca_pasa_de_la_ventana(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	await _cuadros(arbol, 1)
	var marco: Control = Control.new()
	arbol.root.add_child(marco)
	marco.size = Vector2(1200, 4000)
	var hueco: Vector2 = Tablero.hueco_de(marco, Vector2(1600, 900))
	marco.size = Vector2(700, 500)
	var normal: Vector2 = Tablero.hueco_de(marco, Vector2(1600, 900))
	marco.queue_free()
	if hueco != Vector2(1200, 900):
		return "un hueco de 1200x4000 en una pantalla de 1600x900 debe dar 1200x900, no %s" % hueco
	if normal != Vector2(700, 500):
		return "un hueco que cabe no se toca"
	return ""


## Los demas caminos que llevan a una partida: nueva, campana, la guiada, rejugar una variante. En 2D y en 3D.
func test_cada_camino_a_la_partida_se_ve_y_se_mueve(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var caminos: Dictionary = {
		"partida nueva": {"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "5+3"},
		"campana": {"modo": "bot", "rival": "nico", "nivel": 1, "color": 0, "ritmo": "10+0", "clasificada": true},
		"guiada": {"modo": "bot", "rival": "nico", "nivel": 1, "color": 1, "ritmo": "10+0", "clasificada": true, "guia": true},
		"rejugar 960": {"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "sin", "variante": "960", "numero960": 356},
	}
	var motivo: String = ""
	var vuelta: int = 0
	for nombre: String in caminos:
		for tres_d: bool in [true, false]:
			_antes(tres_d)
			var pantalla: PantallaPartida = await _abrir(arbol, "", (caminos[nombre] as Dictionary).duplicate())
			# Sin motor en las pruebas, la partida contra un rival queda como tablero libre: igual tiene que verse y moverse.
			await _cuadros(arbol, 3)
			motivo = _se_ve_bien(pantalla.tablero)
			if motivo.is_empty():
				motivo = await _mover(arbol, pantalla, MANERAS[vuelta % MANERAS.size()])
			vuelta += 1
			await _despues(arbol, pantalla)
			if not motivo.is_empty():
				return "%s en %s: %s" % [nombre, "3D" if tres_d else "2D", motivo]
	return motivo


## Las otras pantallas con tablero 3D (menu con exhibicion, ajustes, revision), en tres tamanos de ventana, 4K incluido.
func test_las_pantallas_con_tablero_encuadran_en_cada_ventana(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var motivo: String = ""
	for ventana: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(3840, 2160)]:
		for tres_d: bool in [true, false]:
			for nombre: String in ["menu", "ajustes", "revision", "partida continuada"]:
				_antes(tres_d)
				await _cuadros(arbol, 1, ventana)
				var pantalla: Control
				match nombre:
					"menu":
						pantalla = PantallaMenu.new()
					"ajustes":
						pantalla = PantallaAjustes.new()
					"revision":
						var revision: PantallaRevision = PantallaRevision.new()
						var partida: Partida = Partida.nueva()
						for san: String in "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#".split(" "):
							partida.jugar(Notacion.de_san(partida.posicion, san))
						revision.partida = partida
						pantalla = revision
					_:
						var juego: PantallaPartida = PantallaPartida.new()
						var guardada: Dictionary = JSON.parse_string(GUARDADA_070)
						juego.config = guardada["config"]
						juego.reanudar = guardada
						pantalla = juego
				arbol.root.add_child(pantalla)
				await _cuadros(arbol, 6, ventana)
				var tablero: Tablero = pantalla.get("tablero")
				if Tablero3D.es_3d(tablero) != tres_d:
					motivo = "no abrio en la vista elegida"
				else:
					motivo = _se_ve_bien(tablero)
				await _despues(arbol, pantalla)
				if not motivo.is_empty():
					return "%s en %s a %dx%d: %s" % [nombre, "3D" if tres_d else "2D", ventana.x, ventana.y, motivo]
	return motivo


## Al cerrar el programa la raiz cierra el motor: la partida no debe darlo por caido (dejaria el guardado como
## «tablero libre, sin rival») ni volver a arrancarlo.
func test_al_cerrar_el_programa_la_partida_no_da_por_caido_al_motor(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	_antes(false)
	var pantalla: PantallaPartida = PantallaPartida.new()
	var guardada: Dictionary = JSON.parse_string(GUARDADA_070)
	pantalla.config = guardada["config"]
	pantalla.reanudar = guardada
	pantalla.cerrando = true
	arbol.root.add_child(pantalla)
	await _cuadros(arbol, 4)
	var motivo: String = ""
	if pantalla.config.has("sin_motor") or pantalla._motor_perdido:
		motivo = "cerrando el programa, la partida quedo marcada como sin motor"
	await _despues(arbol, pantalla)
	return motivo


## 4K: con la interfaz a 200 % la ventana de 3840x2160 se acomoda como una de 1920x1080, y la imagen 3D lleva el doble
## de pixeles (nitida) sin dejar de ocupar su sitio ni de recibir el raton donde se ve. A 100 % tambien cabe todo.
func test_en_4k_con_la_interfaz_agrandada_el_3d_es_nitido_y_se_juega(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var motivo: String = ""
	for factor: float in [2.0, 1.0, 1.3]:
		_antes(true)
		await _cuadros(arbol, 1, Vector2i(3840, 2160))
		arbol.root.content_scale_factor = factor
		var pantalla: PantallaPartida = await _abrir_en(arbol, GUARDADA_060, Vector2i(3840, 2160))
		var tres: Tablero3D = pantalla.tablero
		var ventana: Vector2 = pantalla.get_viewport_rect().size
		if not ventana.is_equal_approx(Vector2(3840, 2160) / factor):
			motivo = "a %d %% la ventana 4K debe acomodarse como una de %s, no %s" % [int(factor * 100), Vector2(3840, 2160) / factor, ventana]
		elif absf(float(tres._vista.size.x) - tres._zona.size.x * factor) > 2.0:
			motivo = "a %d %% la imagen 3D debe tener %d pixeles de lado, no %d" % [int(factor * 100), int(tres._zona.size.x * factor), tres._vista.size.x]
		else:
			motivo = _se_ve_bien(tres)
			# Nada de la columna de al lado se sale de la ventana.
			for hijo: Node in pantalla.find_children("*", "Button", true, false):
				var boton: Button = hijo
				if boton.is_visible_in_tree() and not Rect2(Vector2.ZERO, ventana).grow(1.0).encloses(boton.get_global_rect()):
					motivo = "el boton «%s» se sale de la ventana" % boton.text
			if motivo.is_empty():
				motivo = await _mover_en(arbol, pantalla, "clics", Vector2i(3840, 2160))
			if motivo.is_empty():
				motivo = await _mover_en(arbol, pantalla, "arrastre", Vector2i(3840, 2160))
		arbol.root.content_scale_factor = 1.0
		await _despues(arbol, pantalla)
		if not motivo.is_empty():
			return "interfaz a %d %%: %s" % [int(factor * 100), motivo]
	return motivo


## La primera vez, el tamano de la interfaz se elige segun la pantalla: en 4K todo al doble; en 1080, como siempre.
func test_la_primera_vez_la_interfaz_se_ajusta_a_la_pantalla(_arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	for par: Array in [[768, 1.0], [1080, 1.0], [1200, 1.15], [1440, 1.3], [1600, 1.5], [2160, 2.0], [2880, 2.0]]:
		if not is_equal_approx(Ajustes.escala_para(int(par[0])), float(par[1])):
			return "en una pantalla de %d de alto se esperaba %s y salio %s" % [par[0], par[1], Ajustes.escala_para(int(par[0]))]
		if not float(par[1]) in Estilo.ESCALAS:
			return "%s no esta entre los tamanos que ofrece Ajustes" % par[1]
	return ""


## El menu cabe en ventanas bajas: con una partida a medias (un boton mas) y en el formulario de partida nueva, cada
## boton queda entero dentro de la ventana, tambien en la mas pequena que se permite (1100x700).
func test_el_menu_y_partida_nueva_caben_en_ventanas_bajas(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var motivo: String = ""
	for ventana: Vector2i in [Vector2i(1100, 700), Vector2i(1280, 720), Vector2i(1600, 900)]:
		for formulario: bool in [false, true]:
			_antes(true)
			Guardado.escribir_json(Guardado.EN_CURSO, JSON.parse_string(GUARDADA_070))
			await _cuadros(arbol, 1, ventana)
			var menu: PantallaMenu = PantallaMenu.new()
			arbol.root.add_child(menu)
			await _cuadros(arbol, 3, ventana)
			if formulario:
				menu._mostrar_nueva()
			await _cuadros(arbol, 4, ventana)
			# Dentro de la ventana y dentro de lo que deja ver la zona deslizable: un boton recortado por ella no cuenta.
			var marco: Rect2 = Rect2(Vector2.ZERO, Vector2(ventana)).intersection((menu._zona.get_parent() as Control).get_global_rect().grow(1.0))
			var botones: Array[Node] = menu._zona.find_children("*", "Button", true, false)
			if botones.size() < 3:
				motivo = "el menu no tiene botones"
			for boton: Node in botones:
				var caja: Rect2 = (boton as Control).get_global_rect()
				if (boton as Control).is_visible_in_tree() and not marco.encloses(caja):
					motivo = "el boton «%s» queda fuera de la ventana (%s)" % [(boton as Button).text, caja]
					break
			if motivo.is_empty() and ventana.y >= 900 and not (menu._cabecera.visible and menu._lema.visible):
				motivo = "en una ventana normal la cabecera va entera (opciones %s, cabecera %s, version %s)" % [menu._zona.get_combined_minimum_size().y, menu._cabecera.get_combined_minimum_size().y, menu._version.get_combined_minimum_size().y]
			if motivo.is_empty():
				motivo = _se_ve_bien(menu.tablero) if menu.tablero.lado <= 640.0 else ""
			await _despues(arbol, menu)
			if not motivo.is_empty():
				return "%s a %dx%d: %s" % ["partida nueva" if formulario else "menu", ventana.x, ventana.y, motivo]
	return motivo


## En una ventana baja nada de lo que acompana al tablero se sale: ni la pista de como mover (bajo el tablero) ni el
## rotulo de la partida de exhibicion del menu, por largo que sea.
func test_la_pista_y_el_rotulo_no_se_salen_de_la_ventana(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var motivo: String = ""
	for ventana: Vector2i in [Vector2i(1100, 700), Vector2i(1280, 720), Vector2i(1600, 900)]:
		for tres_d: bool in [true, false]:
			_antes(tres_d)
			Ajustes.poner("sabe_mover", false)
			var pantalla: PantallaPartida = await _abrir_en(arbol, "", ventana, {"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "5+3"})
			await _cuadros(arbol, 4, ventana)
			var marco: Rect2 = Rect2(Vector2.ZERO, Vector2(ventana))
			var pista: Label = pantalla.tablero.get_node_or_null("pista")
			if pista == null or not pista.is_visible_in_tree():
				motivo = "no se ve la pista de como mover"
			elif not marco.encloses(pista.get_global_rect()):
				motivo = "la pista de como mover se sale de la ventana (%s)" % pista.get_global_rect()
			await _despues(arbol, pantalla)
			if motivo.is_empty():
				_antes(tres_d)
				await _cuadros(arbol, 1, ventana)
				var menu: PantallaMenu = PantallaMenu.new()
				arbol.root.add_child(menu)
				await _cuadros(arbol, 3, ventana)
				for i: int in Exhibicion.cuantas():
					menu._rotulo.text = tr("EXH_" + Exhibicion.clave(i).to_upper())
					menu._ajustar_rotulo()
					var letra: int = menu._rotulo.get_theme_font_size("font_size")
					var ancho: float = Estilo.serif().get_string_size(menu._rotulo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, letra).x
					if ancho > menu._marco.size.x:
						motivo = "el rotulo «%s» no cabe (%d de %d)" % [menu._rotulo.text, int(ancho), int(menu._marco.size.x)]
				await _despues(arbol, menu)
			if not motivo.is_empty():
				return "%s a %dx%d: %s" % ["3D" if tres_d else "2D", ventana.x, ventana.y, motivo]
	return motivo


## La interfaz agrandada nunca deja menos sitio que la ventana minima a 100 %: a 200 % en 1100x700 el tablero no cabia.
## Y con ese tope, el menu y el tablero caben de verdad en la ventana minima con cualquier tamano elegido.
func test_la_interfaz_agrandada_no_deja_sin_sitio_al_tablero(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	for caso: Array in [[2.0, Vector2i(1100, 700), 1.0], [2.0, Vector2i(3840, 2160), 2.0], [1.15, Vector2i(1600, 900), 1.15],
			[1.3, Vector2i(1280, 720), 720.0 / 700.0], [2.0, Vector2i(1920, 1080), 1080.0 / 700.0], [0.9, Vector2i(1100, 700), 0.9]]:
		var factor: float = Estilo.factor_interfaz(float(caso[0]), caso[1])
		if not is_equal_approx(factor, float(caso[2])):
			return "a %s en %s se esperaba %s y salio %s" % [caso[0], caso[1], caso[2], factor]
	var motivo: String = ""
	for escala: float in Estilo.ESCALAS:
		var ventana: Vector2i = Vector2i(1100, 700)
		_antes(true)
		await _cuadros(arbol, 1, ventana)
		var factor: float = Estilo.factor_interfaz(escala, ventana)
		arbol.root.content_scale_factor = factor
		var menu: PantallaMenu = PantallaMenu.new()
		arbol.root.add_child(menu)
		await _cuadros(arbol, 5, ventana)
		var marco: Rect2 = Rect2(Vector2.ZERO, Vector2(ventana) / factor)
		var sitio: Rect2 = Rect2(menu.tablero.global_position, Vector2(menu.tablero.lado, menu.tablero.lado))
		if not marco.grow(1.0).encloses(sitio):
			motivo = "a %d %% en la ventana minima el tablero del menu no cabe (%s en %s)" % [int(escala * 100.0), sitio, marco]
		arbol.root.content_scale_factor = 1.0
		await _despues(arbol, menu)
		if not motivo.is_empty():
			return motivo
	return motivo


## El humo salta la guia, continua la partida guardada y mueve una pieza: solo corre con el perfil que se sembro para
## eso (bajo logs/ y con su marca), nunca con la carpeta del jugador ni con otra de pruebas sin preparar.
func test_el_humo_solo_corre_con_el_perfil_sembrado(_arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var principal: GDScript = load("res://src/principal.gd")
	# Las dos condiciones hacen falta: cada una por separado no basta.
	var del_jugador: String = "C:\\Users\\alguien\\AppData\\Roaming\\Godot\\app_userdata\\OCTAVA"
	var de_pruebas: String = "C:\\juegos\\ajedrez\\logs\\humo\\appdata\\Godot\\app_userdata\\OCTAVA"
	if not principal.vale_para_humo(de_pruebas, true):
		return "bajo logs/ y con la marca, el perfil vale para el humo"
	if principal.vale_para_humo(de_pruebas, false):
		return "bajo logs/ pero sin la marca, el perfil no vale para el humo"
	if principal.vale_para_humo(del_jugador, true):
		return "la carpeta del jugador no vale para el humo aunque tuviera la marca"
	if principal.vale_para_humo(del_jugador, false):
		return "la carpeta del jugador no vale para el humo"
	# Y la marca se mira de verdad en el disco (la carpeta de datos de las pruebas esta bajo logs/).
	var marca: String = str(principal.get("MARCA_DE_HUMO"))
	var sembrado: String = OS.get_user_data_dir().path_join("prueba_humo/sembrado")
	var sin_marca: String = OS.get_user_data_dir().path_join("prueba_humo/sin_marca")
	if not "/logs/" in OS.get_user_data_dir().replace("\\", "/"):
		return "las pruebas deben correr con la carpeta de datos de pruebas (bajo logs/)"
	for carpeta: String in [sembrado, sin_marca]:
		DirAccess.make_dir_recursive_absolute(carpeta)
	var archivo: FileAccess = FileAccess.open(sembrado.path_join(marca), FileAccess.WRITE)
	archivo.store_string("prueba")
	archivo.close()
	var motivo: String = ""
	if not principal.perfil_de_humo(sembrado):
		motivo = "el perfil sembrado (con su marca en el disco) si vale para el humo"
	elif principal.perfil_de_humo(sin_marca):
		motivo = "un perfil de pruebas sin la marca en el disco no vale para el humo"
	elif principal.perfil_de_humo(OS.get_user_data_dir()):
		motivo = "el perfil de las pruebas (sin marca) no vale para el humo"
	DirAccess.remove_absolute(sembrado.path_join(marca))
	return motivo


## Las pruebas que escriben y borran datos solo aceptan el perfil de pruebas de este proyecto.
func test_las_pruebas_solo_aceptan_su_propio_perfil(_arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var proyecto: String = "C:/juegos/ajedrez/"
	if not es_el_perfil_de_pruebas("C:\\juegos\\ajedrez\\logs\\appdata\\Godot\\app_userdata\\OCTAVA", proyecto):
		return "el perfil que aparta check.sh si vale"
	for otra: String in ["C:/Users/alguien/AppData/Roaming/Godot/app_userdata/OCTAVA", "D:/logs/appdata/Godot/app_userdata/OCTAVA",
			"C:/juegos/ajedrez/logs/humo/appdata/Godot/app_userdata/OCTAVA", "C:/otro/logs/appdata/Godot/app_userdata/OCTAVA"]:
		if es_el_perfil_de_pruebas(otra, proyecto):
			return "%s no es el perfil de pruebas de este proyecto" % otra
	return ""


## Con mando (o flechas), en la pregunta de rendirse se pasa de «Seguir jugando» a «Si, me rindo» y de vuelta, y el
## foco no se escapa al tablero que hay debajo; en el cartel del final se recorren sus botones de lado a lado.
func test_con_mando_se_contesta_la_pregunta_y_se_recorre_el_cartel_final(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var motivo: String = ""
	for tres_d: bool in [true, false]:
		_antes(tres_d)
		var pantalla: PantallaPartida = await _abrir(arbol, "", {"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "5+3"})
		Tablero.con_teclas = true
		pantalla._pedir_rendicion()
		await _cuadros(arbol, 4)
		var textos: Array[String] = []
		var foco: Callable = func() -> String:
			var dueno: Control = arbol.root.gui_get_focus_owner()
			return (dueno as Button).text if dueno is Button else ("nada" if dueno == null else str(dueno.name))
		var si: String = pantalla.tr("SI_RENDIRME")
		var no: String = pantalla.tr("SEGUIR_JUGANDO")
		for paso: Array in [["", no], ["izquierda", si], ["izquierda", si], ["arriba", si], ["abajo", si], ["derecha", no],
				["derecha", no], ["izquierda", si]]:
			if not str(paso[0]).is_empty():
				_pulsar(arbol, "mando", str(paso[0]))
				await _cuadros(arbol, 1)
			textos.append("%s -> %s" % [paso[0], foco.call()])
			if foco.call() != str(paso[1]):
				motivo = "en la pregunta de rendirse, tras «%s» el foco debia estar en «%s» (%s)" % [paso[0], paso[1], ", ".join(textos)]
				break
		if motivo.is_empty():
			_pulsar(arbol, "mando", "aceptar")
			await _cuadros(arbol, 4)
			if not pantalla.partida.terminada():
				motivo = "con el boton de aceptar sobre «%s» la partida debia terminar" % si
		if motivo.is_empty():
			textos.clear()
			var revisar: String = pantalla.tr("REVISAR_PARTIDA")
			var revancha: String = pantalla.tr("REVANCHA")
			var menu: String = pantalla.tr("MENU")
			for paso: Array in [["", revisar], ["derecha", revancha], ["derecha", menu], ["izquierda", revancha], ["izquierda", revisar]]:
				if not str(paso[0]).is_empty():
					_pulsar(arbol, "mando", str(paso[0]))
					await _cuadros(arbol, 1)
				textos.append("%s -> %s" % [paso[0], foco.call()])
				if foco.call() != str(paso[1]):
					motivo = "en el cartel del final, tras «%s» el foco debia estar en «%s» (%s)" % [paso[0], paso[1], ", ".join(textos)]
					break
		await _despues(arbol, pantalla)
		if not motivo.is_empty():
			return "%s: %s" % ["3D" if tres_d else "2D", motivo]
	return motivo


## En la revision, con mando hay un boton enfocado desde donde moverse con la cruceta (antes no habia ninguno y no se
## llegaba a los botones); si se venia con raton, el primer toque de cruceta pone el foco. Con teclado no se enfoca
## nada: las flechas izquierda y derecha siguen pasando jugadas.
func test_en_la_revision_el_mando_tiene_de_donde_partir(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var motivo: String = ""
	for manera: String in ["mando", "raton", "teclado"]:
		_antes(false)
		Tablero.con_teclas = manera != "raton"
		Tablero.con_mando = manera == "mando"
		arbol.root.gui_release_focus()
		var revision: PantallaRevision = PantallaRevision.new()
		var partida: Partida = Partida.nueva()
		for san: String in "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#".split(" "):
			partida.jugar(Notacion.de_san(partida.posicion, san))
		revision.partida = partida
		arbol.root.add_child(revision)
		await _cuadros(arbol, 4)
		var dueno: Control = arbol.root.gui_get_focus_owner()
		if manera == "mando" and not (dueno is Button and (dueno as Button).text == revision.tr("REV_SIGUIENTE")):
			motivo = "al abrir la revision el foco va al boton de avanzar"
		elif manera != "mando" and dueno != null:
			motivo = "al abrir la revision no se enfoca ningun boton"
		elif manera == "raton":
			_pulsar(arbol, "mando", "abajo")
			await _cuadros(arbol, 1)
			if not arbol.root.gui_get_focus_owner() is Button:
				motivo = "sin nada enfocado, la cruceta debe poner el foco en los botones de la revision"
		if motivo.is_empty() and manera != "teclado":
			_pulsar(arbol, "mando", "derecha")
			await _cuadros(arbol, 1)
			dueno = arbol.root.gui_get_focus_owner()
			if not (dueno is Button and (dueno as Button).text == revision.tr("PZ_POR_QUE")):
				motivo = "desde el boton de avanzar, la cruceta a la derecha lleva al «por que»"
		if motivo.is_empty() and manera == "mando":
			# Cambio de aparato: con un boton enfocado por el mando, la flecha del teclado igual pasa la jugada.
			var iba: int = revision._actual
			_pulsar(arbol, "teclado", "derecha")
			await _cuadros(arbol, 2)
			if revision._actual != iba + 1:
				motivo = "con un boton enfocado, la flecha derecha del teclado debe avanzar la jugada (iba en %d y quedo en %d)" % [iba, revision._actual]
			else:
				_pulsar(arbol, "teclado", "izquierda")
				await _cuadros(arbol, 2)
				if revision._actual != iba:
					motivo = "con un boton enfocado, la flecha izquierda del teclado debe retroceder la jugada"
		if motivo.is_empty() and manera == "teclado":
			var antes: int = revision._actual
			_pulsar(arbol, "teclado", "derecha")
			await _cuadros(arbol, 2)
			_pulsar(arbol, "teclado", "derecha")
			await _cuadros(arbol, 2)
			if revision._actual != antes + 2:
				motivo = "la flecha derecha debe avanzar una jugada cada vez (iba en %d y quedo en %d)" % [antes, revision._actual]
			else:
				_pulsar(arbol, "teclado", "izquierda")
				await _cuadros(arbol, 2)
				if revision._actual != antes + 1 or arbol.root.gui_get_focus_owner() != null:
					motivo = "la flecha izquierda debe retroceder una jugada sin enfocar botones"
		Tablero.con_mando = false
		await _despues(arbol, revision)
		if not motivo.is_empty():
			return "con %s: %s" % [manera, motivo]
	return motivo


## Lo que ya hubiera en el perfil de pruebas (una partida a medias, la guia) vuelve a estar al terminar cada prueba.
func test_las_pruebas_devuelven_la_partida_que_habia(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var habia: Variant = Guardado.leer_json(Guardado.EN_CURSO, null)
	var de_muestra: Dictionary = JSON.parse_string(GUARDADA_060)
	Guardado.escribir_json(Guardado.EN_CURSO, de_muestra)
	_antes(true)
	var limpio: bool = not Guardado.hay_partida_en_curso()
	var pantalla: PantallaPartida = await _abrir(arbol, GUARDADA_070)
	pantalla.guardar_en_curso()
	await _despues(arbol, pantalla)
	var vuelta: Variant = Guardado.leer_json(Guardado.EN_CURSO, null)
	var motivo: String = ""
	if not limpio:
		motivo = "cada prueba debe empezar sin partida a medias"
	elif not (vuelta is Dictionary) or str((vuelta as Dictionary).get("ucis")) != str(de_muestra.get("ucis")):
		motivo = "al terminar, la partida a medias que habia debe volver tal cual"
	if habia == null:
		Guardado.borrar(Guardado.EN_CURSO)
	else:
		Guardado.escribir_json(Guardado.EN_CURSO, habia)
	return motivo
