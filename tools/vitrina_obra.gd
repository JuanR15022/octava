extends RefCounted
## Vitrina para la auditoria visual (docs/pulido): fotografia las piezas 3D de cerca y desde arriba, y tiras de
## fotogramas de cada evento del tablero (mover, caballo, captura de cada pieza, enroque, al paso, promocion, jaque,
## mate, arrastre, soltar invalido) en 2D y en 3D. Con ventana (la GPU de verdad), con el perfil aislado de logs/.
## Uso: bash tools/vitrina.sh [carpeta] [que]   que = todo | piezas | eventos

var _salida: String = "logs/vitrina"
var _que: String = "todo"
var _fallos: int = 0
var _ambiente: String = "estudio"
var arbol: SceneTree


func correr(nuevo_arbol: SceneTree) -> void:
	arbol = nuevo_arbol
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--salida="):
			_salida = argumento.get_slice("=", 1)
		elif argumento.begins_with("--que="):
			_que = argumento.get_slice("=", 1)
		elif argumento.begins_with("--ambiente="):
			_ambiente = argumento.get_slice("=", 1)
	if not "/logs/appdata/" in OS.get_user_data_dir().replace("\\", "/"):
		print("VITRINA ABORTADA: usa bash tools/vitrina.sh (perfil aislado)")
		arbol.quit(2)
		return
	if not _que in ["todo", "piezas", "eventos", "caballo", "fondos", "revision", "video"]:
		printerr("VITRINA FALLA: que = todo, piezas, eventos, caballo, fondos, revision o video (no '%s')" % _que)
		arbol.quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_salida)
	Ajustes.restablecer()
	Ajustes.poner("idioma", "es")
	Ajustes.poner("sabe_mover", true)
	Ajustes.poner("calidad_3d", 2)
	if _que == "video":
		Ajustes.poner("silenciar_sin_foco", false)
		var tres: bool = _ambiente != "2d"
		Ajustes.poner("vista_3d", tres)
		if tres:
			Ajustes.poner("fondo_3d", _ambiente)
		await _eventos(tres)
		await _revision(tres)
		if tres:
			var mesa: Tablero = _tablero(true, Posicion.inicial().fen())
			for vista: bool in [false, true]:
				for _i: int in 24:
					await arbol.process_frame
				print("VISTA ", Engine.get_process_frames(), " 3d=", vista)
				mesa = Tablero3D.reemplazar(mesa, vista)
			for _i: int in 30:
				await arbol.process_frame
			mesa.queue_free()
			await arbol.process_frame
	if OS.get_environment("OCTAVA_PIEZAS_3D") != "":
		Ajustes.poner("piezas_3d", OS.get_environment("OCTAVA_PIEZAS_3D"))
	if _que in ["todo", "piezas"]:
		for clase: String in ["madera", "marmol", "pizarra", "pintado"]:
			await _piezas(clase)
	if _que in ["todo", "caballo"]:
		await _caballo()
	if _que in ["todo", "fondos"]:
		await _fondos()
	if _que in ["todo", "eventos"]:
		for tres_d: bool in [true, false]:
			await _eventos(tres_d)
	if _que in ["todo", "revision"]:
		for tres_d: bool in [true, false]:
			await _revision(tres_d)
	if _fallos > 0:
		printerr("VITRINA FALLA: %d imagenes sin guardar" % _fallos)
		arbol.quit(1)
		return
	print("VITRINA OK")
	arbol.quit(0)


func _cuadro() -> Image:
	await arbol.process_frame
	await RenderingServer.frame_post_draw
	return arbol.root.get_texture().get_image()


func _guardar(imagen: Image, nombre: String) -> void:
	var error: Error = imagen.save_png(_salida.path_join(nombre + ".png"))
	if error != OK:
		## Sin la imagen no hay vitrina: no puede terminar en VITRINA OK.
		_fallos += 1
		printerr("Vitrina: no se pudo guardar ", nombre, " (", error_string(error), ")")
		return
	print("Vitrina: ", nombre)


# --- Piezas de cerca -------------------------------------------------------------------------------------------------

func _piezas(clase: String) -> void:
	var mundo: Node3D = Node3D.new()
	arbol.root.add_child(mundo)
	## Algo de 2D en la ventana (si no, Godot avisa de que el MSAA 2D sobra).
	var rotulo: Label = Label.new()
	rotulo.text = clase
	mundo.add_child(rotulo)
	var entorno: Environment = Environment.new()
	entorno.background_mode = Environment.BG_COLOR
	entorno.background_color = Color(0.05, 0.04, 0.035)
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.ambient_light_color = Color(0.6, 0.5, 0.42)
	entorno.ambient_light_energy = 0.25
	entorno.tonemap_mode = Environment.TONE_MAPPER_ACES
	entorno.ssao_enabled = true
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = entorno
	mundo.add_child(we)
	var luz: DirectionalLight3D = DirectionalLight3D.new()
	luz.transform = Transform3D(Basis.looking_at(Vector3(-0.4, -1.0, -0.6)), Vector3.ZERO)
	luz.light_color = Color(1.0, 0.85, 0.7)
	luz.light_energy = 2.2
	luz.shadow_enabled = true
	mundo.add_child(luz)
	var contra: OmniLight3D = OmniLight3D.new()
	contra.position = Vector3(-2, 3, -4)
	contra.light_color = Color(0.55, 0.65, 0.95)
	contra.light_energy = 2.0
	contra.omni_range = 12.0
	mundo.add_child(contra)
	var piso: MeshInstance3D = MeshInstance3D.new()
	var plano: PlaneMesh = PlaneMesh.new()
	plano.size = Vector2(30, 30)
	piso.mesh = plano
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.17, 0.11)
	mat.roughness = 0.6
	piso.material_override = mat
	mundo.add_child(piso)
	for color: int in 2:
		for tipo: int in range(1, 7):
			var pieza: MeshInstance3D = MeshInstance3D.new()
			pieza.mesh = Piezas3D.malla(tipo)
			pieza.material_override = Piezas3D.material(clase, color)
			pieza.set_instance_shader_parameter("relieve", Piezas3D.relieve(tipo))
			pieza.position = Vector3((tipo - 3.5) * 0.95, 0.0, 0.6 - color * 1.2)
			pieza.rotation.y = Tablero3D.giro_de_pieza(tipo, color, 0, 1.0 if color == 0 else -1.0)
			mundo.add_child(pieza)
	var camara: Camera3D = Camera3D.new()
	camara.fov = 32.0
	mundo.add_child(camara)
	camara.current = true
	camara.transform = Transform3D(Basis(), Vector3(0, 1.6, 6.6)).looking_at(Vector3(0, 0.55, 0), Vector3.UP)
	for _i: int in 6:
		await arbol.process_frame
	_guardar(await _cuadro(), "piezas_%s_lado" % clase)
	camara.transform = Transform3D(Basis(), Vector3(0, 7.5, 2.2)).looking_at(Vector3(0, 0.0, 0), Vector3.UP)
	for _i: int in 3:
		await arbol.process_frame
	_guardar(await _cuadro(), "piezas_%s_arriba" % clase)
	camara.fov = 22.0
	camara.transform = Transform3D(Basis(), Vector3(-1.2, 1.25, 2.6)).looking_at(Vector3(-1.4, 0.72, 0.6), Vector3.UP)
	for _i: int in 3:
		await arbol.process_frame
	_guardar(await _cuadro(), "piezas_%s_caballo" % clase)
	mundo.queue_free()
	await arbol.process_frame


# --- El caballo desde cuatro angulos ------------------------------------------------------------------------------------

## El caballo solo, blanco y negro, desde los cuatro sitios desde donde lo ve el jugador: la camara de la partida (58
## grados, de frente), de lado, tres cuartos de frente y por detras (la orbita). Una hoja de 4 x 2.
func _caballo() -> void:
	var mundo: Node3D = Node3D.new()
	arbol.root.add_child(mundo)
	var rotulo: Label = Label.new()
	rotulo.text = "caballo"
	mundo.add_child(rotulo)
	var entorno: Environment = Environment.new()
	entorno.background_mode = Environment.BG_COLOR
	entorno.background_color = Color(0.05, 0.04, 0.035)
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.ambient_light_color = Color(0.6, 0.5, 0.42)
	entorno.ambient_light_energy = 0.3
	entorno.tonemap_mode = Environment.TONE_MAPPER_ACES
	entorno.ssao_enabled = true
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = entorno
	mundo.add_child(we)
	var luz: DirectionalLight3D = DirectionalLight3D.new()
	luz.transform = Transform3D(Basis.looking_at(Vector3(-0.4, -1.0, -0.6)), Vector3.ZERO)
	luz.light_color = Color(1.0, 0.85, 0.7)
	luz.light_energy = 2.2
	luz.shadow_enabled = true
	mundo.add_child(luz)
	var contra: OmniLight3D = OmniLight3D.new()
	contra.position = Vector3(-2, 3, -4)
	contra.light_color = Color(0.55, 0.65, 0.95)
	contra.light_energy = 2.0
	contra.omni_range = 12.0
	mundo.add_child(contra)
	var piso: MeshInstance3D = MeshInstance3D.new()
	var plano: PlaneMesh = PlaneMesh.new()
	plano.size = Vector2(30, 30)
	piso.mesh = plano
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.17, 0.11)
	mat.roughness = 0.6
	piso.material_override = mat
	mundo.add_child(piso)
	var pieza: MeshInstance3D = MeshInstance3D.new()
	pieza.mesh = Piezas3D.malla(Posicion.CABALLO)
	pieza.set_instance_shader_parameter("relieve", Piezas3D.relieve(Posicion.CABALLO))
	mundo.add_child(pieza)
	var camara: Camera3D = Camera3D.new()
	camara.fov = 24.0
	mundo.add_child(camara)
	camara.current = true
	## [giro de la pieza en grados (0 = de perfil mirando a la derecha), altura de la camara en grados].
	var vistas: Array = [[-90.0, 58.0], [0.0, 12.0], [-50.0, 25.0], [140.0, 30.0]]
	var lado: int = 320
	var hoja: Image = null
	for color: int in 2:
		pieza.material_override = Piezas3D.material("madera", color)
		for k: int in vistas.size():
			pieza.rotation_degrees.y = float(vistas[k][0])
			var altura: float = deg_to_rad(float(vistas[k][1]))
			camara.transform = Transform3D(Basis(), Vector3(0, 0.62 + sin(altura) * 4.4, cos(altura) * 4.4)).looking_at(
				Vector3(0, 0.62, 0), Vector3.UP)
			for _i: int in 4:
				await arbol.process_frame
			var imagen: Image = await _cuadro()
			var corto: int = mini(imagen.get_width(), imagen.get_height())
			var recorte: Image = imagen.get_region(Rect2i((imagen.get_width() - corto) / 2, (imagen.get_height() - corto) / 2, corto, corto))
			recorte.resize(lado, lado, Image.INTERPOLATE_LANCZOS)
			if hoja == null:
				hoja = Image.create(lado * 4, lado * 2, false, recorte.get_format())
			hoja.blit_rect(recorte, Rect2i(0, 0, lado, lado), Vector2i(k * lado, color * lado))
	_guardar(hoja, "caballo_4_angulos")
	mundo.queue_free()
	await arbol.process_frame


# --- Los ambientes del tablero 3D ---------------------------------------------------------------------------------------

## Cada ambiente con la camara de la partida y con la camara baja (la orbita, donde se ve el cuarto), en calidad alta; y
## el primero en las cuatro calidades.
func _fondos() -> void:
	## Detras, el fondo del programa como lo pone Principal (la mesa sigue, borrosa, fuera de la imagen 3D).
	Ajustes.poner("vista_3d", true)
	var telon: ColorRect = ColorRect.new()
	telon.size = Vector2(arbol.root.size)
	var pintura: ShaderMaterial = ShaderMaterial.new()
	pintura.shader = load("res://src/ui/fondo.gdshader")
	telon.material = pintura
	arbol.root.add_child(telon)
	var tablero: Tablero3D = _tablero(true, "r1bq1rk1/pp2bppp/2n1pn2/2pp4/3P1B2/2PBPN2/PP1N1PPP/R2QK2R w KQ - 0 8")
	for ambiente: String in Fondo3D.AMBIENTES:
		Ajustes.poner("fondo_3d", ambiente)
		var tonos: Dictionary = Fondo3D.telon()
		pintura.set_shader_parameter("mezcla", float(tonos.get("mezcla", 0.0)))
		if not tonos.is_empty():
			pintura.set_shader_parameter("fondo", Vector3((tonos["fondo"] as Color).r, (tonos["fondo"] as Color).g, (tonos["fondo"] as Color).b))
			pintura.set_shader_parameter("luz", Vector3((tonos["luz"] as Color).r, (tonos["luz"] as Color).g, (tonos["luz"] as Color).b))
			pintura.set_shader_parameter("mesa", tonos["mesa"])
		else:
			pintura.set_shader_parameter("fondo", null)
			pintura.set_shader_parameter("luz", null)
		for calidad: int in ([0, 1, 2, 3] if ambiente == Fondo3D.AMBIENTES[0] else [2]):
			Ajustes.poner("calidad_3d", calidad)
			tablero.aplicar_ajustes()
			for _i: int in 40:
				await arbol.process_frame
				Fondo3D.enfocar(pintura, Fondo3D.foco, Vector2(arbol.root.size))
				Fondo3D.prolongar(pintura, Fondo3D.imagen if not tonos.is_empty() else null)
			_guardar(await _cuadro(), "fondo_%s_%d" % [ambiente, calidad])
		Ajustes.poner("calidad_3d", 2)
		tablero.aplicar_ajustes()
		tablero._giro = 38.0
		tablero._altura = 24.0
		for _i: int in 40:
			await arbol.process_frame
		_guardar(await _cuadro(), "fondo_%s_orbita" % ambiente)
		tablero._giro = 0.0
		tablero._altura = Tablero3D.INCLINACION
	Ajustes.poner("fondo_3d", str(Ajustes.DEFECTO["fondo_3d"]))
	Ajustes.poner("vista_3d", false)
	telon.queue_free()
	tablero.queue_free()
	await arbol.process_frame


# --- Eventos del tablero ----------------------------------------------------------------------------------------------

func _tablero(tres_d: bool, fen: String) -> Tablero:
	var tablero: Tablero = Tablero3D.crear_con(tres_d)
	tablero.posicion = Posicion.desde_fen(fen)
	var ventana: Vector2 = Vector2(arbol.root.size)
	tablero.lado = minf(ventana.x, ventana.y) * 0.8
	tablero.position = (ventana - Vector2(tablero.lado, tablero.lado)) * 0.5
	arbol.root.add_child(tablero)
	return tablero


## Graba los cuadros de una accion durante unos segundos y arma una tira con 8 de ellos, repartidos en el tiempo.
func _tira(nombre: String, tablero: Tablero, segundos: float, accion: Callable) -> void:
	for _i: int in 10:
		await arbol.process_frame
	if _que == "video":
		## Movie Maker fija el paso. Usar el reloj de pared recortaria las animaciones en una GPU lenta.
		print("EVENTO ", Engine.get_process_frames(), " ", nombre)
		accion.call()
		for i: int in ceili(segundos * 30.0):
			await arbol.process_frame
			if i == 5:
				await RenderingServer.frame_post_draw
				_guardar(arbol.root.get_texture().get_image(), nombre)
		return
	var cuadros: Array[Image] = []
	var tiempos: Array[float] = []
	var inicio: int = Time.get_ticks_msec()
	accion.call()
	while Time.get_ticks_msec() - inicio < segundos * 1000.0:
		var imagen: Image = await _cuadro()
		var margen: float = tablero.lado * 0.12
		var zona: Rect2i = Rect2i(Vector2i(tablero.position - Vector2(margen, margen)), Vector2i(Vector2(tablero.lado, tablero.lado) + Vector2(margen, margen) * 2.0))
		zona = zona.intersection(Rect2i(Vector2i.ZERO, imagen.get_size()))
		var recorte: Image = imagen.get_region(zona)
		recorte.resize(360, int(360.0 * zona.size.y / zona.size.x), Image.INTERPOLATE_BILINEAR)
		cuadros.append(recorte)
		tiempos.append((Time.get_ticks_msec() - inicio) / 1000.0)
	var elegidos: Array[Image] = []
	for k: int in 8:
		## Mas cuadros al principio (el golpe de una captura pasa en 0,2 s) y menos al final (restos, asentamiento).
		var objetivo: float = segundos * pow(k / 7.0, 1.8)
		var mejor: int = 0
		for i: int in tiempos.size():
			if absf(tiempos[i] - objetivo) < absf(tiempos[mejor] - objetivo):
				mejor = i
		elegidos.append(cuadros[mejor])
	var w: int = elegidos[0].get_width()
	var h: int = elegidos[0].get_height()
	var hoja: Image = Image.create(w * 4, h * 2, false, elegidos[0].get_format())
	for k: int in 8:
		hoja.blit_rect(elegidos[k], Rect2i(0, 0, w, h), Vector2i((k % 4) * w, (k / 4) * h))
	_guardar(hoja, nombre)


## Pasar de jugada en la revision: la pieza viaja hacia adelante (animar) y hacia atras (desandar), con el ritmo de la
## revision. Tiras de medio segundo: se ve el viaje entero.
func _revision(tres_d: bool) -> void:
	var sufijo: String = "3d" if tres_d else "2d"
	var casos: Array = [
		["captura", "r1bqkb1r/ppp1pppp/2n2n2/3p4/3PP3/2N5/PPP2PPP/R1BQKBNR w KQkq - 0 4", "exd5"],
		["enroque", "r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 0 4", "O-O"],
	]
	for caso: Array in casos:
		var tablero: Tablero = _tablero(tres_d, caso[1])
		tablero.calma = PantallaRevision.CALMA
		var antes: Posicion = tablero.posicion.copia()
		var j: int = Notacion.de_san(tablero.posicion, caso[2])
		await _tira("revision_%s_%s_adelante" % [sufijo, caso[0]], tablero, 0.5, func() -> void: tablero.animar(j))
		await _tira("revision_%s_%s_atras" % [sufijo, caso[0]], tablero, 0.5, func() -> void: tablero.desandar(j, antes))
		tablero.queue_free()
		if _que != "video":
			await arbol.process_frame


func _eventos(tres_d: bool) -> void:
	var sufijo: String = "3d" if tres_d else "2d"
	var casos: Array = [
		["mover_peon", "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", "e4", 1.0],
		["mover_caballo", "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", "Nf3", 1.0],
		["mover_dama_lejos", "4k3/8/8/8/8/8/8/Q3K3 w - - 0 1", "Qa8+", 1.4],
		["captura_peon", "4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1", "exd5", 2.0],
		["captura_dama", "4k3/8/8/3q4/8/8/8/3RK3 w - - 0 1", "Rxd5", 2.0],
		["captura_caballo", "4k3/8/8/3n4/8/4N3/8/4K3 w - - 0 1", "Nxd5", 2.0],
		["captura_alfil", "4k3/8/8/3b4/2B5/8/8/4K3 w - - 0 1", "Bxd5", 2.0],
		["captura_torre", "4k3/8/8/3r4/8/8/8/3QK3 w - - 0 1", "Qxd5", 2.0],
		["captura_con_rey", "4k3/8/8/3p4/4K3/8/8/8 w - - 0 1", "Kxd5", 2.0],
		["enroque_corto", "r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R w KQkq - 0 1", "O-O", 1.2],
		["enroque_largo", "r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R w KQkq - 0 1", "O-O-O", 1.2],
		["al_paso", "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1", "exd6", 2.0],
		["promocion", "8/4P2k/8/8/8/8/8/4K3 w - - 0 1", "e8=Q", 1.6],
		["jaque", "4k3/8/8/8/8/8/8/R3K3 w - - 0 1", "Ra8+", 1.6],
	]
	for caso: Array in casos:
		var tablero: Tablero = _tablero(tres_d, caso[1])
		var j: int = Notacion.de_san(tablero.posicion, caso[2])
		await _tira("%s_%s" % [sufijo, caso[0]], tablero, float(caso[3]), func() -> void: tablero.animar(j))
		tablero.queue_free()
		## En video el siguiente tablero entra en el mismo cuadro para evitar un parpadeo negro.
		if _que != "video":
			await arbol.process_frame
	# Mate: la jugada y el rey que cae.
	var mate: Tablero = _tablero(tres_d, "r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 0 1")
	var jm: int = Notacion.de_san(mate.posicion, "Qxf7#")
	await _tira("%s_mate" % sufijo, mate, 3.5, func() -> void:
		await mate.animar(jm)
		mate.caer_rey(1, true))
	mate.queue_free()
	if _que != "video":
		await arbol.process_frame
	# Arrastre: tomar el caballo, llevarlo a medio camino y soltarlo en una casilla invalida.
	var arrastre: Tablero = _tablero(tres_d, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
	await _tira("%s_arrastre_invalido" % sufijo, arrastre, 1.6, func() -> void:
		var desde: Vector2 = arrastre._centro(Posicion.casilla_de("g1"))
		var malo: Vector2 = arrastre._centro(Posicion.casilla_de("g4"))
		arrastre._al_presionar(desde)
		for paso: int in 18:
			if arrastre._arrastrada != null:
				arrastre._arrastrada.position = desde.lerp(malo, paso / 17.0)
			if _que == "video":
				await arbol.process_frame
			else:
				await arbol.create_timer(1.0 / 30.0).timeout
		arrastre._al_soltar(malo))
	if _que == "video":
		arrastre.jugada_elegida.connect(arrastre.animar)
		await _tira("%s_arrastre_valido" % sufijo, arrastre, 1.3, func() -> void:
			var origen: Vector2 = arrastre._centro(Posicion.casilla_de("g1"))
			var destino: Vector2 = arrastre._centro(Posicion.casilla_de("f3"))
			arrastre._al_presionar(origen)
			for paso: int in 18:
				if arrastre._arrastrada != null:
					arrastre._arrastrada.position = origen.lerp(destino, paso / 17.0)
				await arbol.process_frame
			arrastre._al_soltar(destino))
		if arrastre.posicion.pieza(Posicion.casilla_de("f3")) == 0:
			_fallos += 1
			printerr("No se completo el arrastre a f3")
	arrastre.queue_free()
	if _que != "video":
		await arbol.process_frame
