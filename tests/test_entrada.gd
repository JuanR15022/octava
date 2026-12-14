extends RefCounted
## La entrada de verdad: en cada pantalla con tablero se mueve una pieza con eventos reales de raton (arrastrando y
## con dos clics) y de mando (cruceta y boton de aceptar), enviados a la ventana como los envia Windows. Las otras
## pruebas llaman al tablero "por dentro" y por eso no vieron que la pantalla se quedaba con los clics.

const RUTA: String = "user://prueba_entrada.json"
const STOCKFISH: String = "res://motores/stockfish/bin/stockfish.exe"
const MANERAS: Array[String] = ["arrastre", "clics", "mando"]


var _vista_de_antes: bool = false
var _vista_guardada: bool = false


func _antes() -> void:
	Guardado.borrar(RUTA)
	Progreso.reiniciar(RUTA)
	## Estas pruebas apuntan con las cuentas del tablero plano: no dependen de como haya quedado el perfil de pruebas.
	if not _vista_guardada:
		_vista_guardada = true
		_vista_de_antes = bool(Ajustes.leer("vista_3d"))
	Ajustes.poner("vista_3d", false)
	Ajustes.poner("velocidad", 0.0)
	Ajustes.poner("sabe_mover", false)
	Tablero.con_teclas = false


func _despues(pantalla: Node) -> void:
	if pantalla != null:
		pantalla.queue_free()
	Guardado.borrar(RUTA)
	Progreso.reiniciar(RUTA)
	Ajustes.poner("velocidad", 1.0)
	Ajustes.poner("sabe_mover", false)
	Ajustes.poner("vista_3d", _vista_de_antes)
	_vista_guardada = false
	Tablero.con_teclas = false


## Sin ventana de verdad el tamano no lo pone nadie: se fija el de siempre para que las pantallas se acomoden igual.
func _cuadros(arbol: SceneTree, cuantos: int = 3) -> void:
	if arbol.root.size != Vector2i(1600, 900):
		print("  (ventana de pruebas: ", arbol.root.size, " -> 1600x900)")
		arbol.root.size = Vector2i(1600, 900)
	for _i: int in cuantos:
		await arbol.process_frame


func _punto(tablero: Tablero, casilla: int) -> Vector2:
	return tablero.get_global_transform() * tablero._centro(casilla)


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


func _mando(arbol: SceneTree, boton: JoyButton) -> void:
	for presionado: bool in [true, false]:
		var evento: InputEventJoypadButton = InputEventJoypadButton.new()
		evento.button_index = boton
		evento.pressed = presionado
		evento.pressure = 1.0 if presionado else 0.0
		arbol.root.push_input(evento, true)


## Lleva el cursor del tablero hasta esa casilla con la cruceta, como lo haria una persona mirando la pantalla.
func _llevar_cursor(arbol: SceneTree, tablero: Tablero, casilla: int) -> bool:
	for _i: int in 24:
		if tablero._cursor == casilla:
			return true
		if tablero._cursor < 0:
			_mando(arbol, JOY_BUTTON_DPAD_UP)
			continue
		var columnas: int = (casilla & 7) - (tablero._cursor & 7)
		var filas: int = (casilla >> 3) - (tablero._cursor >> 3)
		if tablero.orientacion == 1:
			columnas = -columnas
			filas = -filas
		if columnas != 0:
			_mando(arbol, JOY_BUTTON_DPAD_RIGHT if columnas > 0 else JOY_BUTTON_DPAD_LEFT)
		else:
			_mando(arbol, JOY_BUTTON_DPAD_UP if filas > 0 else JOY_BUTTON_DPAD_DOWN)
	return tablero._cursor == casilla


## Hace la jugada j de esa manera con eventos de verdad. "" si el tablero aviso exactamente esa jugada.
func _jugar_con(arbol: SceneTree, tablero: Tablero, j: int, manera: String) -> String:
	var avisadas: Array[int] = []
	var apuntar: Callable = func(elegida: int) -> void: avisadas.append(elegida)
	tablero.jugada_elegida.connect(apuntar)
	var desde: int = Posicion.desde_de(j)
	var hacia: int = tablero._hacia_visible(j)
	var a: Vector2 = _punto(tablero, desde)
	var b: Vector2 = _punto(tablero, hacia)
	var motivo: String = ""
	## Lo que habia justo antes de soltar: si el arrastre falla, el motivo lo cuenta.
	var detalle: String = ""
	match manera:
		"arrastre":
			_raton(arbol, a, true)
			if tablero._arrastrada == null:
				motivo = "al presionar sobre la pieza no se levanta"
			_mover_raton(arbol, a, a.lerp(b, 0.5))
			if motivo.is_empty() and tablero._arrastrada != null \
					and tablero._arrastrada.position.distance_to(tablero._centro(desde)) < 1.0:
				motivo = "la pieza no sigue al raton"
			_mover_raton(arbol, a.lerp(b, 0.5), b)
			detalle = "al soltar: casilla %d (se queria %d), elegida %d, destinos %s, en el aire %s, ocupado %s, lado %s, sitio %s" % [
				tablero._casilla_en(tablero.get_global_transform().affine_inverse() * b), hacia, tablero._seleccion,
				str(tablero._destinos), tablero._arrastrada != null, tablero.ocupado, tablero.lado, tablero.global_position]
			_raton(arbol, b, false)
		"clics":
			_raton(arbol, a, true)
			_raton(arbol, a, false)
			if not tablero._destinos.has(hacia):
				motivo = "tras el primer clic deben verse las casillas a donde puede ir"
			_raton(arbol, b, true)
			_raton(arbol, b, false)
		"mando":
			Tablero.con_teclas = true
			tablero.tomar_foco()
			await _cuadros(arbol)
			if not tablero.tiene_foco():
				motivo = "con mando el tablero debe tomar el foco"
			elif not _llevar_cursor(arbol, tablero, desde):
				motivo = "la cruceta no lleva el cursor a la pieza"
			else:
				_mando(arbol, JOY_BUTTON_A)
				if tablero._seleccion != desde:
					motivo = "el boton de aceptar no elige la pieza"
				elif not _llevar_cursor(arbol, tablero, hacia):
					motivo = "la cruceta no lleva el cursor al destino"
				else:
					_mando(arbol, JOY_BUTTON_A)
	tablero.jugada_elegida.disconnect(apuntar)
	if motivo.is_empty() and (avisadas.size() != 1 or avisadas[0] != j):
		motivo = "el tablero no aviso la jugada (avisos: %s)%s" % [str(avisadas), "" if detalle.is_empty() else "; " + detalle]
	return motivo


func _esperar_tablero(arbol: SceneTree, tablero: Tablero) -> bool:
	for _i: int in 120:
		if tablero.interactivo and not tablero.ocupado:
			await _cuadros(arbol)
			return true
		await arbol.create_timer(0.03).timeout
	return false


func test_partida_con_raton_y_mando(arbol: SceneTree) -> String:
	var motivo: String = ""
	for manera: String in MANERAS:
		_antes()
		var pantalla: PantallaPartida = PantallaPartida.new()
		pantalla.config = {"modo": "amigo", "nivel": 1, "color": 0, "ritmo": "sin"}
		arbol.root.add_child(pantalla)
		await _cuadros(arbol)
		var pista: Label = pantalla.tablero._pista
		if pista == null or not pista.visible or pista.text.is_empty() or pista.text.begins_with("PISTA_"):
			motivo = "la primera vez se explica como mover"
		if motivo.is_empty():
			motivo = await _jugar_con(arbol, pantalla.tablero, Notacion.de_san(pantalla.partida.posicion, "e4"), manera)
		await _cuadros(arbol)
		if motivo.is_empty() and pantalla.partida.jugadas.size() != 1:
			motivo = "la jugada debe quedar hecha en la partida"
		if motivo.is_empty() and (pantalla.tablero._pista.visible or not bool(Ajustes.leer("sabe_mover"))):
			motivo = "tras la primera jugada la pista de como mover se va"
		_despues(pantalla)
		await _cuadros(arbol)
		if not motivo.is_empty():
			return "partida, %s: %s" % [manera, motivo]
	return ""


func test_puzzles_con_raton_y_mando(arbol: SceneTree) -> String:
	var motivo: String = ""
	for manera: String in MANERAS:
		_antes()
		var pantalla: PantallaPuzzle = PantallaPuzzle.new()
		pantalla.modo = "puzzles"
		arbol.root.add_child(pantalla)
		if not await _esperar_tablero(arbol, pantalla.tablero) or pantalla.sesion == null:
			motivo = "el puzzle no quedo listo para jugar"
		else:
			var antes: String = pantalla.sesion.posicion.fen()
			motivo = await _jugar_con(arbol, pantalla.tablero, pantalla.sesion.esperada(), manera)
			await _cuadros(arbol, 4)
			if motivo.is_empty() and pantalla.sesion.posicion.fen() == antes:
				motivo = "la jugada buena debe avanzar el puzzle"
		_despues(pantalla)
		await _cuadros(arbol)
		if not motivo.is_empty():
			return "puzzles, %s: %s" % [manera, motivo]
	return ""


func test_aperturas_con_raton_y_mando(arbol: SceneTree) -> String:
	var motivo: String = ""
	for manera: String in MANERAS:
		_antes()
		var pantalla: PantallaAperturas = PantallaAperturas.new()
		arbol.root.add_child(pantalla)
		pantalla.mostrar(AperturasIdeas.por_clave("siciliana"))
		pantalla.practicar_linea()
		if not await _esperar_tablero(arbol, pantalla.tablero) or not pantalla._practicando:
			motivo = "la practica no quedo lista para jugar"
		else:
			var paso: int = pantalla._paso
			motivo = await _jugar_con(arbol, pantalla.tablero, pantalla._jugadas[paso], manera)
			await _cuadros(arbol, 4)
			if motivo.is_empty() and pantalla._paso == paso and pantalla._practicando:
				motivo = "la jugada de la linea debe avanzar la practica"
		_despues(pantalla)
		await _cuadros(arbol)
		if not motivo.is_empty():
			return "aperturas, %s: %s" % [manera, motivo]
	return ""


func test_lecciones_con_raton_y_mando(arbol: SceneTree) -> String:
	var motivo: String = ""
	for manera: String in MANERAS:
		_antes()
		var pantalla: PantallaLecciones = PantallaLecciones.new()
		arbol.root.add_child(pantalla)
		pantalla.abrir(Lecciones.LISTA[0])
		var vueltas: int = 0
		while pantalla._validas.is_empty() and vueltas < 12:
			vueltas += 1
			pantalla._siguiente()
		if pantalla._validas.is_empty() or not await _esperar_tablero(arbol, pantalla.tablero):
			motivo = "la leccion no llego a un paso con jugada"
		else:
			motivo = await _jugar_con(arbol, pantalla.tablero, pantalla._validas[0], manera)
			await _cuadros(arbol, 4)
			if motivo.is_empty() and pantalla._boton_siguiente.disabled:
				motivo = "tras la jugada buena se puede seguir"
		_despues(pantalla)
		await _cuadros(arbol)
		if not motivo.is_empty():
			return "lecciones, %s: %s" % [manera, motivo]
	return ""


func test_finales_con_raton_y_mando(arbol: SceneTree) -> String:
	var ruta: String = ProjectSettings.globalize_path(STOCKFISH)
	if not FileAccess.file_exists(ruta):
		print("  (saltada: falta ", STOCKFISH, ")")
		return ""
	var motivo: String = ""
	for manera: String in MANERAS:
		_antes()
		var motor: MotorUci = MotorUci.new()
		if not motor.iniciar(ruta):
			return "no arranco el motor"
		var pantalla: PantallaFinales = PantallaFinales.new()
		pantalla.motor = motor
		arbol.root.add_child(pantalla)
		pantalla.empezar(Finales.por_clave("dos_torres"))
		if not await _esperar_tablero(arbol, pantalla.tablero):
			motivo = "el final no quedo listo para jugar"
		else:
			var jugada: int = pantalla.partida.posicion.legales()[0]
			motivo = await _jugar_con(arbol, pantalla.tablero, jugada, manera)
			await _cuadros(arbol, 4)
			if motivo.is_empty() and pantalla.partida.jugadas.is_empty():
				motivo = "la jugada debe quedar hecha en el final"
		pantalla.queue_free()
		await _cuadros(arbol, 3)
		motor.cerrar()
		_despues(null)
		if not motivo.is_empty():
			return "finales, %s: %s" % [manera, motivo]
	return ""


## Con el mando, el boton de cancelar suelta la pieza elegida y, si no hay ninguna, vuelve atras.
func test_cancelar_con_mando(arbol: SceneTree) -> String:
	_antes()
	var pantalla: PantallaPuzzle = PantallaPuzzle.new()
	pantalla.modo = "puzzles"
	arbol.root.add_child(pantalla)
	var salidas: Array[int] = []
	pantalla.salir.connect(func() -> void: salidas.append(1))
	var motivo: String = ""
	if not await _esperar_tablero(arbol, pantalla.tablero) or pantalla.sesion == null:
		motivo = "el puzzle no quedo listo"
	else:
		var tablero: Tablero = pantalla.tablero
		Tablero.con_teclas = true
		tablero.tomar_foco()
		await _cuadros(arbol)
		var desde: int = Posicion.desde_de(pantalla.sesion.esperada())
		if not _llevar_cursor(arbol, tablero, desde):
			motivo = "la cruceta no lleva el cursor a la pieza"
		else:
			_mando(arbol, JOY_BUTTON_A)
			_mando(arbol, JOY_BUTTON_B)
			if tablero._seleccion >= 0 or not salidas.is_empty():
				motivo = "cancelar con una pieza elegida solo la suelta"
			else:
				_mando(arbol, JOY_BUTTON_B)
				if salidas.size() != 1:
					motivo = "cancelar sin nada elegido vuelve atras"
	_despues(pantalla)
	await _cuadros(arbol)
	return motivo


## Un tablero de adorno (menu, ajustes, revision) no se queda con los clics ni con el foco.
func test_tablero_de_adorno_no_estorba(arbol: SceneTree) -> String:
	_antes()
	var tablero: Tablero = Tablero.new()
	tablero.interactivo = false
	arbol.root.add_child(tablero)
	await _cuadros(arbol)
	var zona: Control = tablero.get_node("zona")
	var motivo: String = ""
	if zona.mouse_filter != Control.MOUSE_FILTER_IGNORE or zona.focus_mode != Control.FOCUS_NONE:
		motivo = "un tablero que no se juega no recibe raton ni foco"
	elif tablero._pista != null and tablero._pista.visible:
		motivo = "un tablero de adorno no explica como mover"
	tablero.queue_free()
	_despues(null)
	return motivo


## Con el mando no hay raton: cada pantalla tiene que dejar algo con el foco nada mas abrirse, y la cruceta tiene
## que poder llevarlo a otro sitio. Si no, el jugador se queda atascado.
func test_ninguna_pantalla_deja_al_mando_sin_foco(arbol: SceneTree) -> String:
	Tablero.con_teclas = true
	var pantallas: Dictionary = {
		"menu": PantallaMenu.new(), "ajustes": PantallaAjustes.new(), "aprender": PantallaAprender.new(),
		"rivales": PantallaRivales.new(), "partidas": PantallaPartidas.new(), "album": PantallaAlbum.new(),
	}
	var motivo: String = ""
	for nombre: String in pantallas:
		var pantalla: Control = pantallas[nombre]
		if not motivo.is_empty():
			pantalla.free()
			continue
		arbol.root.add_child(pantalla)
		await _cuadros(arbol, 4)
		var primero: Control = arbol.root.gui_get_focus_owner()
		if primero == null or not pantalla.is_ancestor_of(primero):
			motivo = "%s: al abrirse nada tiene el foco" % nombre
		else:
			var se_movio: bool = false
			for boton: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT]:
				_mando(arbol, boton)
				await _cuadros(arbol, 2)
				if arbol.root.gui_get_focus_owner() != primero:
					se_movio = true
					break
			if not se_movio:
				motivo = "%s: la cruceta no mueve el foco" % nombre
		pantalla.queue_free()
		await _cuadros(arbol, 2)
	return motivo


## Al acabar la partida el cartel queda con el foco: con el mando se puede revisar, pedir revancha o salir.
func test_el_cartel_del_final_queda_a_mano(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = PantallaPartida.new()
	arbol.root.add_child(pantalla)
	pantalla.empezar({"modo": "amigo", "nivel": 2, "color": 0, "ritmo": "5+3"})
	await _cuadros(arbol)
	for san: String in "f3 e5 g4 Qh4#".split(" "):
		await pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
	# El rey cae antes de que salga el cartel.
	for _i: int in 400:
		if pantalla._final.visible:
			break
		await arbol.process_frame
	await _cuadros(arbol, 4)
	var foco: Control = arbol.root.gui_get_focus_owner()
	var motivo: String = ""
	if not pantalla._final.visible or foco == null or not pantalla._final.is_ancestor_of(foco):
		motivo = "tras el mate el foco debe quedar en el cartel del final"
	pantalla.queue_free()
	await _cuadros(arbol, 2)
	return motivo
