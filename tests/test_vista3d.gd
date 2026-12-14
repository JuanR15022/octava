extends RefCounted
## Vista 3D: la casilla que se ve es la que se toca (raton por rayo, teclado por cursor), las piezas 3D siguen a la
## posicion, las reglas son las mismas que en 2D, cambiar de vista no pierde la partida, cada calidad cuesta mas que
## la anterior y una captura se rompe en trozos que luego desaparecen.


func _tablero(arbol: SceneTree, fen: String) -> Tablero3D:
	Ajustes.poner("velocidad", 0.0)
	var tablero: Tablero3D = Tablero3D.new()
	tablero.posicion = Posicion.desde_fen(fen)
	tablero.lado = 640.0
	arbol.root.add_child(tablero)
	return tablero


func test_revision_encuadrada_antes_del_primer_cuadro(arbol: SceneTree) -> String:
	var anterior: bool = bool(Ajustes.leer("vista_3d"))
	Ajustes.poner("vista_3d", true)
	## La ventana headless mide 64 x 64 y no reproduce el recorte de la grabacion.
	var ventana: SubViewport = SubViewport.new()
	ventana.size = Vector2i(1600, 900)
	arbol.root.add_child(ventana)
	var revision: PantallaRevision = PantallaRevision.new()
	revision.partida = Partida.nueva()
	ventana.add_child(revision)
	## El contenedor puede entregar el tamano despues del proceso de la camara.
	## No dar un cuadro extra para que _process esconda un primer encuadre incorrecto.
	revision._marco.size = Vector2(1160, 900)
	var tablero: Tablero3D = revision.tablero as Tablero3D
	var motivo: String = ""
	if tablero.lado != 768.0 or tablero._falta_encuadrar():
		motivo = "la revision abre con otra zona: %s en vez de %s" % [tablero._zona_encuadrada, tablero._zona_visible()]
	ventana.free()
	Ajustes.poner("vista_3d", anterior)
	return motivo


func test_el_precalentamiento_no_asoma_sobre_el_tablero(arbol: SceneTree) -> String:
	var calidad: int = int(Ajustes.leer("calidad_3d"))
	Ajustes.poner("calidad_3d", 2)
	var tablero: Tablero3D = _tablero(arbol, Posicion.inicial().fen())
	Ajustes.poner("velocidad", 1.0)
	tablero._precalentar()
	for _i: int in 6:
		await arbol.physics_frame
	var motivo: String = ""
	var trozos: Array[Node] = tablero._efectos3d.find_children("*", "RigidBody3D", true, false)
	if trozos.is_empty():
		motivo = "el precalentado no rompio nada (no prepara los sombreadores de los trozos)"
	for trozo: Node in trozos:
		if (trozo as RigidBody3D).global_position.y > -5.0:
			motivo = "un trozo del precalentado subio a %.2f: el suelo lo empujo hacia el tablero" % (trozo as RigidBody3D).global_position.y
	for chorro: Node in tablero._efectos3d.find_children("*", "GPUParticles3D", true, false):
		if (chorro as Node3D).global_position.y > -5.0:
			motivo = "unas particulas del precalentado nacen sobre el tablero"
	_cerrar(tablero)
	Ajustes.poner("calidad_3d", calidad)
	return motivo


func test_las_mallas_entran_en_su_casilla_desde_el_primer_cuadro(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol, Posicion.inicial().fen())
	var centros: Array[Vector3] = []
	tablero._raiz.child_entered_tree.connect(func(hijo: Node) -> void:
		if hijo is MeshInstance3D:
			centros.append((hijo as MeshInstance3D).position))
	tablero.poner(Posicion.inicial())
	_cerrar(tablero)
	if centros.size() != 32 or centros.has(Vector3.ZERO):
		return "una malla llego al centro antes de ocupar su casilla"
	return ""


func _cerrar(tablero: Tablero) -> void:
	tablero.queue_free()
	Ajustes.poner("velocidad", 1.0)


## Un clic donde se ve la casilla: si hay pieza, en su cabeza (lo que el jugador toca); si no, en el centro.
func _clic(tablero: Tablero3D, casilla: int, presionar: bool) -> void:
	var evento: InputEventMouseButton = InputEventMouseButton.new()
	evento.button_index = MOUSE_BUTTON_LEFT
	evento.pressed = presionar
	evento.position = tablero.pantalla_de_pieza(casilla)
	tablero._al_entrar(evento)


## Pantalla de la cabeza de la opcion i de la promocion (las piezas para elegir no estan en _nodos).
func _cabeza_de_opcion(tablero: Tablero3D, i: int) -> Vector2:
	var casilla: int = tablero._casillas_promocion()[i]
	for clave: Variant in tablero._mallas:
		var nodo: Node2D = clave
		if nodo.is_in_group("octava_promocion") and nodo.position.distance_to(tablero._centro(casilla)) < 1.0:
			var malla: MeshInstance3D = tablero._mallas[clave]
			var tipo: int = Posicion.tipo_de(int(nodo.get_meta("pieza")))
			var mundo: Vector3 = malla.position + Vector3(0.0, Piezas3D.alto(tipo) * 0.8, 0.0)
			return tablero._camara.unproject_position(mundo) * tablero._caja.size / Vector2(tablero._vista.size)
	return tablero.pantalla_de_casilla(casilla)


func _coincide(tablero: Tablero3D) -> String:
	var ocupadas: int = 0
	for casilla: int in 64:
		var p: int = tablero.posicion.pieza(casilla)
		if p == 0:
			continue
		ocupadas += 1
		var malla: MeshInstance3D = tablero.malla_en(casilla)
		if malla == null:
			return "falta la pieza 3D de %s" % Posicion.nombre_casilla(casilla)
		var esperado: Vector3 = tablero._mundo_de(tablero._centro(casilla))
		if Vector2(malla.position.x - esperado.x, malla.position.z - esperado.z).length() > 0.01:
			return "la pieza 3D de %s no esta en su casilla" % Posicion.nombre_casilla(casilla)
	if tablero.piezas_3d() != ocupadas:
		return "hay %d piezas 3D para %d casillas ocupadas" % [tablero.piezas_3d(), ocupadas]
	return ""


func test_cada_casilla_se_toca_donde_se_ve(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol, "4k3/8/8/8/8/8/8/4K3 w - - 0 1")
	await arbol.process_frame
	var motivo: String = ""
	for orientacion: int in 2:
		tablero.girar(orientacion)
		for casilla: int in 64:
			var punto: Vector2 = tablero.pantalla_de_casilla(casilla)
			var vuelta: int = tablero._casilla_en(tablero.cuadricula_de_pantalla(punto, false))
			if vuelta != casilla:
				motivo = "con orientacion %d, %s se ve en %s y al tocarla da %d" % [orientacion, Posicion.nombre_casilla(casilla), punto, vuelta]
	tablero.girar(0)
	# Con blancas abajo, la primera fila queda mas cerca (mas abajo en la imagen) que la octava.
	if tablero.pantalla_de_casilla(Posicion.casilla_de("a1")).y <= tablero.pantalla_de_casilla(Posicion.casilla_de("a8")).y:
		motivo = "con blancas abajo, a1 debe verse abajo"
	# Todo el tablero cabe en la imagen.
	for casilla: String in ["a1", "h1", "a8", "h8"]:
		var punto: Vector2 = tablero.pantalla_de_casilla(Posicion.casilla_de(casilla))
		if not Rect2(Vector2.ZERO, tablero._caja.size).has_point(punto):
			motivo = "%s queda fuera de la imagen" % casilla
	if tablero._casilla_en(tablero.cuadricula_de_pantalla(Vector2(2, 2), false)) != -1:
		motivo = "la esquina de la imagen (la mesa) no es ninguna casilla"
	_cerrar(tablero)
	return motivo


func test_girar_y_alejar_la_camara_deja_todo_a_la_vista(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol, "4k3/8/8/8/8/8/8/4K3 w - - 0 1")
	await arbol.process_frame
	var motivo: String = ""
	for pose: Vector3 in [Vector3(45, 82, 1.0), Vector3(-45, 30, 1.0), Vector3(45, 30, 1.3), Vector3(-45, 82, 1.3)]:
		tablero._giro = pose.x
		tablero._altura = pose.y
		tablero._zoom = pose.z
		tablero._encuadrar()
		for casilla: int in 64:
			var punto: Vector2 = tablero.pantalla_de_casilla(casilla)
			if not Rect2(Vector2.ZERO, tablero._caja.size).has_point(punto):
				motivo = "con la camara en %s, %s queda fuera de la imagen" % [pose, Posicion.nombre_casilla(casilla)]
			elif tablero._casilla_en(tablero.cuadricula_de_pantalla(punto, false)) != casilla:
				motivo = "con la camara en %s, tocar %s da otra casilla" % [pose, Posicion.nombre_casilla(casilla)]
	_cerrar(tablero)
	return motivo


func test_el_acercamiento_de_una_captura_no_saca_casillas(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol, "4k3/8/8/8/8/8/8/4K3 w - - 0 1")
	Ajustes.poner("velocidad", 1.0)
	await arbol.process_frame
	var motivo: String = ""
	for punto: Vector3 in [Vector3(3.5, 0, 0.5), Vector3(-3.5, 0, -3.5), Vector3(3.5, 0, 3.5)]:
		tablero._foco_jugada = Vector3(punto.x, 0.0, punto.z) * 0.35
		tablero._zoom_jugada = 0.82
		tablero._mover_camara(0.0)
		for casilla: int in 64:
			if not Rect2(Vector2.ZERO, tablero._caja.size).has_point(tablero.pantalla_de_casilla(casilla)):
				motivo = "acercandose a %s, %s queda fuera de la imagen" % [punto, Posicion.nombre_casilla(casilla)]
	_cerrar(tablero)
	return motivo


func test_un_clic_junto_al_cuello_de_una_pieza_no_la_toca(arbol: SceneTree) -> String:
	# Con la camara baja, el aire junto al cuello de la dama de f3 tapaba casillas que se ven (se jugaba Cxf3 por Cf5).
	var tablero: Tablero3D = _tablero(arbol, "4k3/8/8/8/3N4/5q2/8/4K3 w - - 0 1")
	await arbol.process_frame
	tablero._altura = 30.0
	tablero._encuadrar()
	tablero._mover_camara(0.0)
	var dama: Node2D = null
	for nodo: Node2D in tablero._mallas:
		if is_instance_valid(nodo) and Posicion.tipo_de(int(nodo.get_meta("pieza"))) == Posicion.DAMA:
			dama = nodo
	var motivo: String = ""
	var centro: Vector3 = tablero._mundo_de(dama.position)
	## El cuello de la dama, medido en su malla (cada juego de piezas tiene el suyo): lo mas fino de su mitad.
	var alto_cuello: float = 0.6
	for paso: int in 20:
		var altura: float = lerpf(0.3, 0.9, paso / 19.0)
		if Piezas3D.radio_a(Posicion.DAMA, altura) < Piezas3D.radio_a(Posicion.DAMA, alto_cuello):
			alto_cuello = altura
	var cuello_radio: float = Piezas3D.radio_a(Posicion.DAMA, alto_cuello)
	if cuello_radio > Piezas3D.radio(Posicion.DAMA) - 0.1:
		motivo = "la dama no tiene cuello mas fino que su peana (%.2f de %.2f)" % [cuello_radio, Piezas3D.radio(Posicion.DAMA)]
	for lado: float in [-1.0, 1.0]:
		# Al lado del cuello pero dentro del cilindro de la peana: es aire, se juega la casilla de detras.
		var aire: Vector3 = tablero._raiz.global_transform * (centro + Vector3((cuello_radio + 0.06) * lado, alto_cuello, 0.0))
		var pantalla: Vector2 = tablero._camara.unproject_position(aire) * tablero._caja.size / Vector2(tablero._vista.size)
		if tablero.cuadricula_de_pantalla(pantalla) == dama.position:
			motivo = "un clic en el aire junto al cuello de la dama la toca"
		# En el cuello mismo si se toca la dama.
		var cuello: Vector3 = tablero._raiz.global_transform * (centro + Vector3(0.05 * lado, alto_cuello, 0.0))
		pantalla = tablero._camara.unproject_position(cuello) * tablero._caja.size / Vector2(tablero._vista.size)
		if tablero.cuadricula_de_pantalla(pantalla) != dama.position:
			motivo = "un clic en el cuello de la dama no la toca"
	# El hocico del caballo sobresale de su peana y se toca; a su lado (fuera de su grueso) es aire.
	var tabla: PackedFloat32Array = Piezas3D._medidas_de(Posicion.CABALLO)["tabla"]
	var franja: int = 0
	for i: int in Piezas3D.PASOS_RADIO:
		if tabla[i * 4 + 1] > tabla[franja * 4 + 1]:
			franja = i
	var hocico: Vector3 = Vector3(tabla[franja * 4 + 1] - 0.02, Piezas3D.alto(Posicion.CABALLO) * (franja + 0.5) / Piezas3D.PASOS_RADIO, 0.0)
	if hocico.x <= Piezas3D.radio(Posicion.CABALLO) or not Piezas3D.contiene(Posicion.CABALLO, hocico):
		motivo = "el hocico del caballo sobresale de la peana y debe tocarse (%s)" % hocico
	if Piezas3D.contiene(Posicion.CABALLO, hocico + Vector3(0.0, 0.0, tabla[franja * 4 + 2] + 0.1)):
		motivo = "al lado del hocico del caballo es aire: se toca por su forma, no por un circulo"
	for tipo: int in range(1, 7):
		if Piezas3D.radio_a(tipo, 0.05) < 0.25 or Piezas3D.radio_a(tipo, Piezas3D.alto(tipo) + 0.01) != 0.0:
			motivo = "el perfil de la pieza %d no cuadra con su peana o su altura" % tipo
	_cerrar(tablero)
	return motivo


func test_piezas_3d_siguen_a_la_posicion(arbol: SceneTree) -> String:
	var casos: Dictionary = {
		"r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3": ["Nxe5", "Nxe5"],
		"rnbqkbnr/ppp1pppp/8/8/3pP3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 2": ["dxe3"],
		"r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R w KQkq - 0 1": ["O-O", "O-O-O"],
		"1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1": ["axb8=N"],
	}
	var motivo: String = ""
	for fen: Variant in casos:
		var tablero: Tablero3D = _tablero(arbol, str(fen))
		for san: String in casos[fen]:
			var j: int = Notacion.de_san(tablero.posicion, san)
			if j == Posicion.JUGADA_NULA:
				motivo = "jugada de prueba ilegal: %s" % san
				break
			tablero.animar(j)
			await arbol.process_frame
			var falla: String = _coincide(tablero)
			if not falla.is_empty():
				motivo = "%s tras %s" % [falla, san]
		_cerrar(tablero)
	return motivo


func test_raton_clic_clic_arrastre_y_promocion(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol, Posicion.FEN_INICIAL)
	await arbol.process_frame
	var elegidas: Array[int] = []
	tablero.jugada_elegida.connect(func(j: int) -> void: elegidas.append(j))
	var e2: int = Posicion.casilla_de("e2")
	_clic(tablero, e2, true)
	_clic(tablero, e2, false)
	var motivo: String = ""
	if tablero._destinos.size() != 2:
		motivo = "el peon de e2 debe mostrar 2 destinos en 3D, muestra %d" % tablero._destinos.size()
	var destinos_antes: bool = bool(Ajustes.leer("destinos"))
	Ajustes.poner("destinos", true)
	tablero.actualizar_marcas()
	var formas: Color = tablero.marcas_de(Posicion.casilla_de("e4"))[2]
	Ajustes.poner("destinos", destinos_antes)
	if formas.r < 0.5:
		motivo = "e4 debe verse marcada como destino"
	_clic(tablero, Posicion.casilla_de("e4"), true)
	if elegidas.size() != 1 or Notacion.uci(tablero.posicion, elegidas[0]) != "e2e4":
		motivo = "clic en e2 y luego en e4 debe elegir e2e4"
	# Clic en la cabeza de una pieza: al soltar en el mismo punto no se juega la casilla de detras.
	elegidas.clear()
	tablero._deseleccionar()
	_clic(tablero, Posicion.casilla_de("d2"), true)
	_clic(tablero, Posicion.casilla_de("d2"), false)
	if not elegidas.is_empty() or tablero._seleccion != Posicion.casilla_de("d2"):
		motivo = "un clic en el peon de d2 solo lo elige (no juega la casilla que queda detras de su cabeza)"
	tablero._deseleccionar()
	# La cabeza del caballo de g1 tapa parte de g2... pero tocar la pieza siempre da su casilla.
	elegidas.clear()
	_clic(tablero, Posicion.casilla_de("g1"), true)
	if tablero._seleccion != Posicion.casilla_de("g1"):
		motivo = "tocar el caballo de g1 debe elegirlo"
	# Arrastre: soltar en f3 (casilla vacia: su centro).
	var suelta: InputEventMouseButton = InputEventMouseButton.new()
	suelta.button_index = MOUSE_BUTTON_LEFT
	suelta.position = tablero.pantalla_de_casilla(Posicion.casilla_de("f3"))
	tablero._al_entrar(suelta)
	if elegidas.size() != 1 or Notacion.uci(tablero.posicion, elegidas[0]) != "g1f3":
		motivo = "arrastrar el caballo a f3 debe elegir g1f3"
	_cerrar(tablero)
	var corona: Tablero3D = _tablero(arbol, "8/P3k3/8/8/8/8/8/4K3 w - - 0 1")
	await arbol.process_frame
	var promociones: Array[int] = []
	corona.jugada_elegida.connect(func(j: int) -> void: promociones.append(j))
	_clic(corona, Posicion.casilla_de("a7"), true)
	_clic(corona, Posicion.casilla_de("a8"), false)
	if not promociones.is_empty() or corona._promocion.is_empty():
		motivo = "al coronar en 3D hay que preguntar la pieza antes de jugar"
	else:
		var esperada: int = int((corona._promocion["jugadas"] as Array)[1])
		if not corona.ocupado_del_todo():
			motivo = "con la eleccion de la promocion abierta no se puede cambiar de vista (se perderia)"
		# Dos reyes, el peon y las cuatro piezas para elegir.
		if corona.piezas_3d() != 7:
			motivo = "deben verse las cuatro piezas para elegir (hay %d piezas 3D)" % corona.piezas_3d()
		# Se toca la pieza que se ve (su cabeza), no el centro de la casilla, que puede tapar la pieza de delante.
		var evento: InputEventMouseButton = InputEventMouseButton.new()
		evento.button_index = MOUSE_BUTTON_LEFT
		evento.pressed = true
		evento.position = _cabeza_de_opcion(corona, 1)
		corona._al_entrar(evento)
		if promociones.size() != 1 or promociones[0] != esperada:
			motivo = "elegir la segunda pieza debe jugar esa promocion"
	_cerrar(corona)
	return motivo


func test_teclado_y_mando_en_3d(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol, Posicion.FEN_INICIAL)
	await arbol.process_frame
	var elegidas: Array[int] = []
	tablero.jugada_elegida.connect(func(j: int) -> void: elegidas.append(j))
	var acciones: Array[String] = ["ui_up", "ui_accept", "ui_up", "ui_up", "ui_accept"]
	tablero._cursor = Posicion.casilla_de("d1")
	# d1 -> d2 (elige el peon) -> d3 -> d4 (lo juega).
	for accion: String in acciones:
		var evento: InputEventAction = InputEventAction.new()
		evento.action = accion
		evento.pressed = true
		tablero._al_entrar(evento)
	Tablero.con_teclas = false
	_cerrar(tablero)
	if elegidas.size() != 1 or Notacion.uci(Posicion.inicial(), elegidas[0]) != "d2d4":
		return "con teclado se debe poder jugar d2d4 en 3D"
	return ""


func test_cambiar_de_vista_no_pierde_la_partida(arbol: SceneTree) -> String:
	var antes: bool = bool(Ajustes.leer("vista_3d"))
	Ajustes.poner("vista_3d", false)
	Ajustes.poner("velocidad", 0.0)
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = {"modo": "amigo", "nivel": 1, "color": 0, "ritmo": "sin"}
	arbol.root.add_child(pantalla)
	await arbol.process_frame
	var motivo: String = ""
	for san: String in ["e4", "e5", "Nf3"]:
		pantalla.tablero.jugada_elegida.emit(Notacion.de_san(pantalla.partida.posicion, san))
		await arbol.process_frame
	var fen: String = pantalla.partida.posicion.fen()
	Ajustes.poner("vista_3d", true)
	for _i: int in 3:
		await arbol.process_frame
	if not Tablero3D.es_3d(pantalla.tablero):
		motivo = "al encender la vista 3D la partida debe pasar al tablero 3D"
	elif pantalla.tablero.posicion.fen() != fen or pantalla.partida.posicion.fen() != fen:
		motivo = "el tablero 3D debe mostrar la misma posicion"
	elif pantalla.tablero._ultima != pantalla.partida.jugadas[-1]:
		motivo = "el tablero 3D debe marcar la ultima jugada"
	else:
		# Se sigue jugando en 3D y la jugada llega a la partida.
		pantalla.tablero.jugada_elegida.emit(Notacion.de_san(pantalla.partida.posicion, "Nc6"))
		await arbol.process_frame
		if pantalla.partida.jugadas.size() != 4:
			motivo = "una jugada en el tablero 3D debe llegar a la partida"
	# Una pieza elegida (con sus destinos) sigue elegida al cambiar de vista.
	var d2: int = Posicion.casilla_de("d2")
	pantalla.tablero._seleccion = d2
	pantalla.tablero._cursor = Posicion.casilla_de("c3")
	pantalla.tablero._destinos = {Posicion.casilla_de("d3"): Notacion.de_san(pantalla.partida.posicion, "d3"),
		Posicion.casilla_de("d4"): Notacion.de_san(pantalla.partida.posicion, "d4")}
	Ajustes.poner("vista_3d", false)
	for _i: int in 3:
		await arbol.process_frame
	if motivo.is_empty() and (pantalla.tablero._seleccion != d2 or pantalla.tablero._destinos.size() != 2):
		motivo = "al cambiar de vista la pieza elegida y sus destinos deben seguir elegidos"
	if motivo.is_empty() and pantalla.tablero._cursor != Posicion.casilla_de("c3"):
		motivo = "al cambiar de vista el cursor de teclado o mando sigue donde estaba"
	if motivo.is_empty() and (Tablero3D.es_3d(pantalla.tablero) or pantalla.tablero.posicion.fen() != pantalla.partida.posicion.fen()):
		motivo = "volver a 2D debe dejar la misma partida en el tablero plano"
	if motivo.is_empty() and pantalla.find_children("*", "Tablero", true, false).size() != 1:
		motivo = "debe quedar un solo tablero en la pantalla"
	pantalla.queue_free()
	await arbol.process_frame
	Ajustes.poner("vista_3d", antes)
	Ajustes.poner("velocidad", 1.0)
	return motivo


func test_cambiar_un_ajuste_a_media_jugada_no_rompe_nada(arbol: SceneTree) -> String:
	# Pasaba al tocar el boton de la voz mientras se animaba una jugada: aplicar_ajustes vuelve a poner la posicion
	# y la animacion que esperaba tocaba piezas ya borradas.
	var motivo: String = ""
	for tres_d: bool in [false, true]:
		Ajustes.poner("velocidad", 1.0)
		var tablero: Tablero = Tablero3D.crear_con(tres_d)
		tablero.posicion = Posicion.desde_fen("r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3")
		arbol.root.add_child(tablero)
		await arbol.process_frame
		var terminadas: Array[int] = []
		tablero.animacion_terminada.connect(func() -> void: terminadas.append(1))
		tablero.animar(Notacion.de_san(tablero.posicion, "Nxe5"))
		await arbol.process_frame
		tablero.aplicar_ajustes()
		# Alguien sigue esperando la animacion: nadie mueve ni se cambia de vista todavia.
		if not tablero.ocupado or tablero._puede_mover():
			motivo = "con una animacion pendiente nadie puede mover (%s)" % ("3D" if tres_d else "2D")
		if not tablero.ocupado_del_todo():
			motivo = "con una animacion pendiente el tablero no se puede soltar (%s)" % ("3D" if tres_d else "2D")
		var fin: int = Time.get_ticks_msec() + 2000
		while Time.get_ticks_msec() < fin and terminadas.is_empty():
			await arbol.process_frame
		if terminadas.is_empty():
			motivo = "la animacion cortada debe avisar que termino (%s)" % ("3D" if tres_d else "2D")
		elif tablero.ocupado_del_todo():
			motivo = "cuando vuelve la animacion cortada el tablero ya se puede soltar"
		elif tablero.ocupado:
			motivo = "tras cortar la animacion el tablero no debe quedar ocupado"
		else:
			# Ni la pieza capturada ni ninguna otra se queda dibujada de mas.
			var dibujadas: int = 0
			for hijo: Node in tablero.get_children():
				if hijo.has_meta("pieza") and not hijo.is_queued_for_deletion():
					dibujadas += 1
			var ocupadas: int = 0
			for casilla: int in 64:
				ocupadas += int(tablero.posicion.pieza(casilla) != 0)
			if dibujadas != ocupadas:
				motivo = "tras cortar la animacion hay %d piezas dibujadas para %d casillas (%s)" % [dibujadas, ocupadas, "3D" if tres_d else "2D"]
		_cerrar(tablero)
	return motivo


func test_cada_calidad_cuesta_mas_que_la_anterior(arbol: SceneTree) -> String:
	var antes: int = int(Ajustes.leer("calidad_3d"))
	var tablero: Tablero3D = _tablero(arbol, Posicion.FEN_INICIAL)
	var costos: Array[int] = []
	for nivel: int in 4:
		Ajustes.poner("calidad_3d", nivel)
		tablero.aplicar_ajustes()
		costos.append(Calidad3D.costo(tablero._vista, tablero._entorno))
	Ajustes.poner("calidad_3d", antes)
	_cerrar(tablero)
	for i: int in range(1, 4):
		if costos[i] <= costos[i - 1]:
			return "la calidad %d no cuesta mas que la %d: %s" % [i, i - 1, costos]
	if Calidad3D.FRAGMENTOS[0] >= Calidad3D.FRAGMENTOS[3]:
		return "en baja deben salir menos trozos que en ultra"
	return ""


func test_la_captura_se_rompe_y_se_limpia(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol, "r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3")
	Ajustes.poner("velocidad", 1.0)
	var sobrio: bool = bool(Ajustes.leer("sobrio"))
	Ajustes.poner("sobrio", false)
	await arbol.process_frame
	var motivo: String = ""
	await tablero.animar(Notacion.de_san(tablero.posicion, "Nxe5"))
	var trozos: Array[Node] = tablero._efectos3d.find_children("*", "RigidBody3D", true, false)
	if trozos.size() != Calidad3D.FRAGMENTOS[Calidad3D.nivel()]:
		motivo = "la captura debe partir la pieza en %d trozos, hay %d" % [Calidad3D.FRAGMENTOS[Calidad3D.nivel()], trozos.size()]
	var falla: String = _coincide(tablero)
	if not falla.is_empty():
		motivo = falla
	var fin: int = Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < fin and tablero._efectos3d.get_child_count() > 0:
		await arbol.process_frame
	if tablero._efectos3d.get_child_count() > 0:
		motivo = "los trozos de la captura deben desaparecer solos"
	Ajustes.poner("sobrio", sobrio)
	_cerrar(tablero)
	return motivo


func test_mate_tumba_al_rey_y_suelta_la_camara_lenta(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol, "r1bqkb1r/pppp1Qpp/2n2n2/4p3/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 0 4")
	Ajustes.poner("velocidad", 1.0)
	await arbol.process_frame
	var rey: int = tablero.posicion.reyes[1]
	var tarea: Callable = func() -> void: await tablero.caer_rey(1, true)
	tarea.call()
	var motivo: String = ""
	if not tablero.ocupado_del_todo():
		motivo = "mientras cae el rey el tablero esta ocupado (no se cambia de vista a medias)"
	var fin: int = Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < fin and tablero.ocupado_del_todo():
		await arbol.process_frame
	if Engine.time_scale != 1.0:
		motivo = "la camara lenta del mate debe terminar"
		Engine.time_scale = 1.0
	var malla: MeshInstance3D = tablero.malla_en(rey)
	if malla == null or malla.transform.basis.y.dot(Vector3.UP) > 0.3:
		motivo = "el rey vencido debe quedar tumbado"
	_cerrar(tablero)
	return motivo


func test_fluidez_de_la_exhibicion_en_3d(arbol: SceneTree) -> String:
	var antes: bool = bool(Ajustes.leer("vista_3d"))
	Ajustes.poner("vista_3d", true)
	var anteriores: int = Engine.max_fps
	Engine.max_fps = 60
	var menu: PantallaMenu = PantallaMenu.new()
	await arbol.process_frame
	var anterior: int = Time.get_ticks_usec()
	arbol.root.add_child(menu)
	menu._empezar_exhibicion()
	menu._espera = 0.0
	var muestras: Array[float] = []
	for _cuadro: int in 180:
		menu._espera = minf(menu._espera, 0.3)
		await arbol.process_frame
		var ahora: int = Time.get_ticks_usec()
		muestras.append((ahora - anterior) / 1000.0)
		anterior = ahora
	var era_3d: bool = Tablero3D.es_3d(menu.tablero)
	menu.queue_free()
	Engine.max_fps = anteriores
	Ajustes.poner("vista_3d", antes)
	if not era_3d:
		return "con la vista 3D encendida el menu debe usar el tablero 3D"
	var primero: float = muestras[0]
	muestras.sort()
	print("FLUIDEZ 3D menu | cuadros=%d | primero=%.2f ms | p95=%.2f ms | máx=%.2f ms" % [muestras.size(), primero,
		muestras[floori((muestras.size() - 1) * 0.95)], muestras.back()])
	if OS.has_environment("OCTAVA_EXIGIR_FLUIDEZ") and muestras[floori((muestras.size() - 1) * 0.95)] > 20.0:
		return "la exhibicion en 3D pasa de 20 ms en el p95"
	return ""
