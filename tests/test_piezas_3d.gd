extends RefCounted
## Juegos de piezas de la vista 3D (0.7.2): el clasico esculpido (CC0) y el torneado por codigo; el caballo con volumen
## de verdad desde cualquier lado; medidas sacadas de la malla (raton, camara); cambiar de juego en Ajustes cambia las
## piezas del tablero abierto; el relieve fino solo en las piezas que lo traen.


func _con_juego(juego: String, prueba: Callable) -> String:
	Ajustes.poner("piezas_3d", juego)
	var motivo: String = prueba.call()
	Ajustes.poner("piezas_3d", str(Ajustes.DEFECTO["piezas_3d"]))
	return motivo


## Caja de los vertices de una malla entre dos alturas.
func _caja_entre(malla: ArrayMesh, desde: float, hasta: float) -> AABB:
	var caja: AABB = AABB()
	var hay: bool = false
	for superficie: int in malla.get_surface_count():
		for v: Vector3 in malla.surface_get_arrays(superficie)[Mesh.ARRAY_VERTEX]:
			if v.y >= desde and v.y <= hasta:
				caja = caja.expand(v) if hay else AABB(v, Vector3.ZERO)
				hay = true
	return caja


func test_el_caballo_tiene_volumen_desde_cualquier_lado(_arbol: SceneTree) -> String:
	for juego: String in Piezas3D.JUEGOS_3D:
		var motivo: String = _con_juego(juego, func() -> String:
			var caballo: ArrayMesh = Piezas3D.malla(Posicion.CABALLO)
			var cabeza: AABB = _caja_entre(caballo, 0.55, 2.0)
			# De frente no es una lamina: la cabeza tiene grueso de verdad (mas de un cuarto de casilla) y largo de hocico.
			if cabeza.size.z < 0.28:
				return "la cabeza del caballo es una lamina (grueso %.2f)" % cabeza.size.z
			if cabeza.size.x < 0.45:
				return "al caballo le falta hocico (largo %.2f)" % cabeza.size.x
			# El hocico se afina hacia la punta: una silueta extruida mide lo mismo de grueso en toda la cabeza.
			var punta: AABB = AABB()
			var hay: bool = false
			for v: Vector3 in caballo.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if v.y > 0.55 and v.x > cabeza.end.x - 0.08:
					punta = punta.expand(v) if hay else AABB(v, Vector3.ZERO)
					hay = true
			if not hay or punta.size.z > cabeza.size.z * 0.8:
				return "el hocico del caballo no se afina (grueso %.2f de %.2f)" % [punta.size.z, cabeza.size.z]
			# Mira a +X: el hocico sobresale por delante mas que la crin por detras.
			if cabeza.end.x < -cabeza.position.x:
				return "el caballo no mira a +X"
			return "")
		if motivo != "":
			return "%s: %s" % [juego, motivo]
	return ""


func test_el_caballo_no_tiene_caras_al_reves(_arbol: SceneTree) -> String:
	# Cada triangulo mira hacia donde dicen sus normales: una cara al reves desaparece vista de frente (el caballo
	# viejo, visto desde delante, se quedaba en dos orejas flotando).
	var caballo: ArrayMesh = Piezas3D.malla(Posicion.CABALLO)
	var al_reves: int = 0
	var total: int = 0
	for superficie: int in caballo.get_surface_count():
		var datos: Array = caballo.surface_get_arrays(superficie)
		var v: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = datos[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = datos[Mesh.ARRAY_INDEX]
		for k: int in range(0, idx.size(), 3):
			var cara: Vector3 = (v[idx[k + 1]] - v[idx[k]]).cross(v[idx[k + 2]] - v[idx[k]])
			if cara.length_squared() < 1e-12:
				continue
			total += 1
			# En Godot la cara de delante va en sentido horario: su normal geometrica es la contraria de este producto.
			if (-cara).dot(n[idx[k]] + n[idx[k + 1]] + n[idx[k + 2]]) < 0.0:
				al_reves += 1
	if total < 1000:
		return "el caballo tiene muy pocos triangulos para ser un modelo (%d)" % total
	if al_reves > total / 100:
		return "%d de %d triangulos del caballo miran al reves" % [al_reves, total]
	return ""


func test_las_medidas_salen_de_la_malla(_arbol: SceneTree) -> String:
	for juego: String in Piezas3D.JUEGOS_3D:
		var motivo: String = _con_juego(juego, func() -> String:
			for tipo: int in range(1, 7):
				var caja: AABB = Piezas3D.malla(tipo).get_aabb()
				if absf(caja.end.y - Piezas3D.alto(tipo)) > 0.08 or absf(caja.position.y) > 0.01:
					return "la pieza %d mide %.2f (de %.2f) y su alto declarado es %.2f" % [tipo, caja.end.y, caja.position.y, Piezas3D.alto(tipo)]
				if Piezas3D.alto(tipo) > Piezas3D.ALTO_MAXIMO + 0.001:
					return "la pieza %d es mas alta que ALTO_MAXIMO (los saltos del enroque la atravesarian)" % tipo
				var ancho: float = maxf(maxf(-caja.position.x, caja.end.x), maxf(-caja.position.z, caja.end.z))
				if Piezas3D.alcance(tipo) < ancho - 0.03 or Piezas3D.alcance(tipo) > 0.5:
					return "el alcance de la pieza %d (%.2f) no cuadra con su malla (%.2f) o se sale de su casilla" % [tipo, Piezas3D.alcance(tipo), ancho]
				if Piezas3D.radio(tipo) < 0.2 or Piezas3D.radio(tipo) > Piezas3D.alcance(tipo) + 0.001:
					return "el radio de la peana de la pieza %d no cuadra (%.2f)" % [tipo, Piezas3D.radio(tipo)]
				# El raton: dentro en el eje a media altura de la peana, fuera por encima y lejos de lado.
				if not Piezas3D.contiene(tipo, Vector3(0.0, 0.05, 0.0)) or Piezas3D.contiene(tipo, Vector3(0.0, Piezas3D.alto(tipo) + 0.05, 0.0)) \
						or Piezas3D.contiene(tipo, Vector3(0.0, 0.05, 0.6)):
					return "la forma de la pieza %d para el raton no cuadra con su malla" % tipo
			return "")
		if motivo != "":
			return "%s: %s" % [juego, motivo]
	return ""


func test_los_modelos_traen_relieve_y_las_torneadas_no(_arbol: SceneTree) -> String:
	var motivo: String = _con_juego("clasico", func() -> String:
		for tipo: int in range(1, 7):
			if Piezas3D.relieve(tipo) != 1.0:
				return "en el juego clasico la pieza %d es un modelo con relieve" % tipo
			var datos: Array = Piezas3D.malla(tipo).surface_get_arrays(0)
			if datos[Mesh.ARRAY_TANGENT] == null or datos[Mesh.ARRAY_TEX_UV] == null or datos[Mesh.ARRAY_COLOR] == null:
				return "el modelo de la pieza %d no trae tangentes, UV o color (el relieve y la madera los necesitan)" % tipo
		return "")
	if motivo != "":
		return motivo
	motivo = _con_juego("torneado", func() -> String:
		for tipo: int in range(1, 7):
			if Piezas3D.relieve(tipo) != (1.0 if tipo == Posicion.CABALLO else 0.0):
				return "en el juego torneado solo el caballo es un modelo (pieza %d)" % tipo
		return "")
	if motivo != "":
		return motivo
	var material: ShaderMaterial = Piezas3D.material("madera", 0)
	if not material.get_shader_parameter("mapa_relieve") is Texture2D or not material.get_shader_parameter("mapa_ao") is Texture2D:
		return "el material de las piezas no trae sus mapas de relieve y de sombra"
	return ""


func test_un_juego_que_no_existe_es_el_clasico(_arbol: SceneTree) -> String:
	return _con_juego("no_hay", func() -> String:
		return "" if Piezas3D.juego() == "clasico" else "un valor raro en el ajuste no puede dejar el tablero sin piezas")


func test_cambiar_de_juego_cambia_las_piezas_del_tablero_abierto(arbol: SceneTree) -> String:
	Ajustes.poner("velocidad", 0.0)
	Ajustes.poner("piezas_3d", "clasico")
	var tablero: Tablero3D = Tablero3D.new()
	tablero.posicion = Posicion.desde_fen("4k3/8/8/8/8/8/8/R3K1N1 w - - 0 1")
	tablero.lado = 640.0
	arbol.root.add_child(tablero)
	await arbol.process_frame
	var torre: MeshInstance3D = tablero.malla_en(Posicion.casilla_de("a1"))
	var caballo: MeshInstance3D = tablero.malla_en(Posicion.casilla_de("g1"))
	var motivo: String = ""
	var antes: Mesh = torre.mesh
	var caballo_antes: Mesh = caballo.mesh
	if float(torre.get_instance_shader_parameter("relieve")) != 1.0:
		motivo = "la torre clasica lleva su relieve"
	Ajustes.poner("piezas_3d", "torneado")
	tablero.aplicar_ajustes()
	torre = tablero.malla_en(Posicion.casilla_de("a1"))
	caballo = tablero.malla_en(Posicion.casilla_de("g1"))
	if torre.mesh == antes or torre.mesh != Piezas3D.malla(Posicion.TORRE):
		motivo = "al elegir el juego torneado la torre del tablero abierto cambia de malla"
	elif float(torre.get_instance_shader_parameter("relieve")) != 0.0:
		motivo = "la torre torneada no usa el mapa de relieve del modelo"
	elif caballo.mesh != caballo_antes:
		motivo = "el caballo es el mismo en los dos juegos"
	Ajustes.poner("piezas_3d", str(Ajustes.DEFECTO["piezas_3d"]))
	tablero.aplicar_ajustes()
	torre = tablero.malla_en(Posicion.casilla_de("a1"))
	if motivo == "" and torre.mesh != antes:
		motivo = "al volver al clasico la torre vuelve a su malla"
	tablero.queue_free()
	Ajustes.poner("velocidad", 1.0)
	return motivo


func test_los_trozos_de_una_captura_no_llevan_fieltro(arbol: SceneTree) -> String:
	Ajustes.poner("velocidad", 1.0)
	Ajustes.poner("sobrio", false)
	var tablero: Tablero3D = Tablero3D.new()
	tablero.posicion = Posicion.desde_fen("4k3/8/8/3q4/8/8/8/3RK3 w - - 0 1")
	tablero.lado = 640.0
	arbol.root.add_child(tablero)
	await arbol.process_frame
	tablero._quebrar(tablero.posicion.pieza(Posicion.casilla_de("d5")), Vector3.ZERO)
	var motivo: String = "la captura no dejo trozos"
	for grupo: Node in tablero._efectos3d.get_children():
		for trozo: Node in grupo.get_children():
			if trozo is RigidBody3D:
				for hijo: Node in trozo.get_children():
					if hijo is MeshInstance3D:
						motivo = "" if float((hijo as MeshInstance3D).get_instance_shader_parameter("fieltro")) == 0.0 \
							else "un trozo de pieza rota sale con fieltro verde"
	tablero.queue_free()
	return motivo
