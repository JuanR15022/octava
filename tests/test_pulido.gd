extends RefCounted
## Pulido (dic 2026): piezas 3D nuevas (caballo modelado, cruz de frente, aristas nitidas), animaciones con peso (arco,
## salto del caballo, torre que salta al rey en el enroque, captura que rompe al tocar, promocion que transforma,
## asentamiento que vuelve a reposo), caida del rey hacia una casilla libre, encuadre sin cortes, sonidos que no se
## repiten y modo sobrio.


class TableroEscucha extends Tablero:
	var golpes: Array[String] = []
	var alturas: Array[float] = []

	func _sonar(evento: String, tipo: int = 1) -> void:
		golpes.append("%s/%d" % [evento, tipo])
		var pieza: Node2D = _nodos[Posicion.casilla_de("g1" if tipo == Posicion.REY else "f1")]
		alturas.append(float(pieza.get_meta("alto", 0.0)))


func test_enroque_suena_al_posarse_cada_pieza(arbol: SceneTree) -> String:
	var velocidad: float = float(Ajustes.leer("velocidad"))
	var motivo: String = ""
	for modo: String in ["normal", "arrastre", "sin_animacion"]:
		Ajustes.poner("velocidad", 0.0 if modo == "sin_animacion" else 1.0)
		motivo = await _comprobar_golpes(arbol, modo)
		if not motivo.is_empty():
			break
	Ajustes.poner("velocidad", velocidad)
	return motivo


func _comprobar_golpes(arbol: SceneTree, modo: String) -> String:
	var tablero: TableroEscucha = TableroEscucha.new()
	tablero.posicion = Posicion.desde_fen("4k3/8/8/8/8/8/8/4K2R w K - 0 1")
	tablero.lado = 640.0
	arbol.root.add_child(tablero)
	await arbol.process_frame
	if modo == "arrastre":
		var rey: Node2D = tablero._nodos[Posicion.casilla_de("e1")]
		rey.position = tablero._centro(Posicion.casilla_de("g1"))
		tablero._volar(rey, 0.4)
	await tablero.animar(Notacion.de_san(tablero.posicion, "O-O"))
	tablero.queue_free()
	var esperados: Array = ["enroque/6"] if modo == "sin_animacion" else ["mover/6", "mover/4"]
	if tablero.golpes != esperados or tablero.alturas.max() > 0.01:
		return "%s: se esperaba %s, se oyo %s a alturas %s" % [modo, esperados, tablero.golpes, tablero.alturas]
	return ""


func test_captura_de_dama_reutiliza_el_sonido_precargado(_arbol: SceneTree) -> String:
	if Sonido._clave("capturar_dama", "madera", Posicion.TORRE) != Sonido._clave("capturar_dama", "madera", Posicion.DAMA):
		return "el sonido de romper la dama se vuelve a fabricar durante el impacto"
	return ""


func _tablero(arbol: SceneTree, fen: String, tres_d: bool) -> Tablero:
	Ajustes.poner("velocidad", 1.0)
	Ajustes.poner("sobrio", false)
	var tablero: Tablero = Tablero3D.crear_con(tres_d)
	tablero.posicion = Posicion.desde_fen(fen)
	tablero.lado = 640.0
	arbol.root.add_child(tablero)
	return tablero


## Juega una jugada y anota, cuadro a cuadro, lo que pide "medir" (recibe el tablero). Devuelve las medidas.
func _durante(arbol: SceneTree, tablero: Tablero, san: String, medir: Callable) -> Array:
	var j: int = Notacion.de_san(tablero.posicion, san)
	var medidas: Array = []
	var terminada: Array[bool] = [false]
	tablero.animacion_terminada.connect(func() -> void: terminada[0] = true, CONNECT_ONE_SHOT)
	tablero.animar(j)
	var limite: int = Time.get_ticks_msec() + 4000
	while not terminada[0] and Time.get_ticks_msec() < limite:
		medidas.append(medir.call(tablero))
		await arbol.process_frame
	if not terminada[0]:
		## Un ERROR hace fallar check.sh: una jugada que no termina no puede pasar por buena.
		push_error("la jugada %s no termino en 4 s (el tablero sigue ocupado)" % san)
	return medidas


func test_el_caballo_salta_y_las_demas_hacen_arco(arbol: SceneTree) -> String:
	var tablero: Tablero = _tablero(arbol, "4k3/8/8/8/8/8/8/1N2K2R w - - 0 1", false)
	await arbol.process_frame
	var caballo: Array = await _durante(arbol, tablero, "Nc3", func(t: Tablero) -> float:
		var nodo: Node2D = t._nodos.get(Posicion.casilla_de("c3"))
		return float(nodo.get_meta("alto", 0.0)) if nodo != null else 0.0)
	await _durante(arbol, tablero, "Kd8", func(_t: Tablero) -> float: return 0.0)
	var torre: Array = await _durante(arbol, tablero, "Rh7", func(t: Tablero) -> float:
		var nodo: Node2D = t._nodos.get(Posicion.casilla_de("h7"))
		return float(nodo.get_meta("alto", 0.0)) if nodo != null else 0.0)
	var motivo: String = ""
	# (Medido cuadro a cuadro: el pico real es 0,62 para el caballo y 0,35 para la torre; puede caer entre dos cuadros.)
	if caballo.max() < 0.3:
		motivo = "el caballo debe saltar (alto maximo %.2f)" % caballo.max()
	elif torre.max() < 0.15 or torre.max() > 0.36:
		motivo = "una torre que cruza el tablero hace un arco bajo (%.2f)" % torre.max()
	var nodo_final: Node2D = tablero._nodos.get(Posicion.casilla_de("h7"))
	await arbol.create_timer(0.5).timeout
	if nodo_final.get_meta("aplaste", Vector2.ONE) != Vector2.ONE or float(nodo_final.get_meta("alto", 0.0)) != 0.0:
		motivo = "despues de asentarse la pieza queda en reposo (aplaste %s)" % str(nodo_final.get_meta("aplaste"))
	tablero.queue_free()
	return motivo


func test_en_el_enroque_la_torre_salta_por_encima_del_rey(arbol: SceneTree) -> String:
	var motivo: String = ""
	# Clasicos y de Chess960 (rey en f1 y torre en g1: la torre esta en la casilla de llegada del rey; rey en b1 y torre
	# en c1: la torre esta en el camino del rey).
	for caso: Array in [["4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1", "O-O", "e1", "h1"], ["4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1", "O-O-O", "e1", "a1"],
			["4k3/8/8/8/8/8/8/R4KR1 w GA - 0 1", "O-O", "f1", "g1"], ["4k3/8/8/8/8/8/8/1KR4R w C - 0 1", "O-O", "b1", "c1"]]:
		var san: String = caso[1]
		var tablero: Tablero = _tablero(arbol, caso[0], false)
		await arbol.process_frame
		if Notacion.de_san(tablero.posicion, san) == Posicion.JUGADA_NULA:
			motivo = "%s no es legal en %s" % [san, caso[0]]
			tablero.queue_free()
			continue
		var rey_desde: int = Posicion.casilla_de(caso[2])
		var torre_desde: int = Posicion.casilla_de(caso[3])
		var rey_ref: WeakRef = weakref(tablero._nodos.get(rey_desde))
		var torre_ref: WeakRef = weakref(tablero._nodos.get(torre_desde))
		var cruces: Array = await _durante(arbol, tablero, san, func(t: Tablero) -> Vector2:
			var rey: Node2D = rey_ref.get_ref()
			var torre: Node2D = torre_ref.get_ref()
			if rey == null or torre == null:
				return Vector2(9.0, 9.0)
			return Vector2(absf(rey.position.x - torre.position.x) / (t.lado / 8.0), float(torre.get_meta("alto", 0.0))))
		for cruce: Vector2 in cruces:
			# Si estan a menos de una casilla en horizontal, la torre va por encima del rey (con su peana).
			if cruce.x < 0.69 and cruce.y < Piezas3D.ALTO_MAXIMO - 0.05:
				motivo = "%s %s: la torre atraviesa al rey (a %.2f casillas, a %.2f de alto)" % [caso[0], san, cruce.x, cruce.y]
		tablero.queue_free()
	return motivo


func test_la_captura_rompe_al_tocar_no_al_final(arbol: SceneTree) -> String:
	var tablero: Tablero = _tablero(arbol, "4k3/8/8/3q4/8/8/8/3RK3 w - - 0 1", false)
	await arbol.process_frame
	var victima: WeakRef = weakref(tablero._nodos.get(Posicion.casilla_de("d5")))
	var atacante: WeakRef = weakref(tablero._nodos.get(Posicion.casilla_de("d1")))
	var destino: Vector2 = tablero._centro(Posicion.casilla_de("d5"))
	var lejos_al_romper: Array[float] = [-1.0]
	await _durante(arbol, tablero, "Rxd5", func(t: Tablero) -> float:
		var v: Node2D = victima.get_ref()
		var a: Node2D = atacante.get_ref()
		if lejos_al_romper[0] < 0.0 and a != null and (v == null or v.is_queued_for_deletion()):
			lejos_al_romper[0] = a.position.distance_to(destino) / (t.lado / 8.0)
		return 0.0)
	tablero.queue_free()
	if lejos_al_romper[0] < 0.0:
		return "la capturada no se rompio"
	if lejos_al_romper[0] < 0.005:
		return "la capturada se rompe al llegar la otra, no cuando la toca"
	## El golpe cae al 68 % del tiempo, cuando a la torre (que viene de cuatro casillas) le quedan 0,76: las dos piezas,
	## de casi una casilla de ancho, ya se tocan. Lo que se mide un cuadro despues es eso o menos; el tope de antes
	## (0,6) solo se cumplia con cuadros lentos, y con la maquina libre la prueba fallaba sin que nada hubiera cambiado.
	if lejos_al_romper[0] > 0.8:
		return "la capturada se rompe demasiado pronto (a %.2f casillas)" % lejos_al_romper[0]
	return ""


func test_la_promocion_transforma_y_deja_la_pieza_nueva(arbol: SceneTree) -> String:
	var tablero: Tablero = _tablero(arbol, "8/4P2k/8/8/8/8/8/4K3 w - - 0 1", true)
	await arbol.process_frame
	# Durante la jugada y la transformacion (que sigue despues), el tamano de lo que haya en e8.
	var medir: Callable = func(t: Tablero) -> float:
		var nodo: Node2D = t._nodos.get(Posicion.casilla_de("e8"))
		return (nodo.get_meta("aplaste", Vector2.ONE) as Vector2).y if nodo != null else 1.0
	var vista: Array = await _durante(arbol, tablero, "e8=Q", medir)
	var escalas: Array = vista.duplicate()
	var hasta: int = Time.get_ticks_msec() + 800
	while Time.get_ticks_msec() < hasta:
		vista.append(medir.call(tablero))
		await arbol.process_frame
	var dama: Node2D = tablero._nodos.get(Posicion.casilla_de("e8"))
	await arbol.create_timer(0.5).timeout
	var motivo: String = ""
	if escalas.is_empty():
		motivo = "la jugada no se animo"
	elif dama == null or Posicion.tipo_de(int(dama.get_meta("pieza"))) != Posicion.DAMA:
		motivo = "en e8 tiene que quedar una dama"
	elif vista.min() > 0.5 or vista.max() < 1.02:
		motivo = "la dama nueva crece desde pequena y pasa un poco de su tamano (de %.2f a %.2f)" % [vista.min(), vista.max()]
	elif (dama.get_meta("aplaste", Vector2.ONE) as Vector2) != Vector2.ONE:
		motivo = "al final la dama queda en su tamano"
	elif (tablero as Tablero3D).piezas_3d() != 3:
		motivo = "quedan %d piezas 3D (el peon tiene que irse)" % (tablero as Tablero3D).piezas_3d()
	tablero.queue_free()
	return motivo


func test_el_rey_cae_hacia_una_casilla_libre(arbol: SceneTree) -> String:
	var motivo: String = ""
	# Rey negro en e8 con piezas a la derecha (f8, f7): tiene que caer hacia la izquierda.
	var tablero: Tablero3D = _tablero(arbol, "3rkb2/5p2/8/8/8/8/8/4K3 w - - 0 1", true)
	await arbol.process_frame
	Ajustes.poner("velocidad", 0.0)
	await tablero.caer_rey(1, false)
	var rey: Node2D = tablero._nodos.get(Posicion.casilla_de("e8"))
	var hacia: Vector3 = rey.get_meta("caida_hacia", Vector3.ZERO)
	var mundo: Vector3 = tablero._mundo_de(tablero._centro(Posicion.casilla_de("e8")))
	var cae_en: int = tablero._casilla_en(tablero._cuadricula_de(mundo + hacia))
	if cae_en < 0 or tablero.posicion.pieza(cae_en) != 0:
		motivo = "el rey cae sobre una casilla ocupada o fuera del tablero"
	tablero.queue_free()
	# Encerrado del todo: se recuesta, no se tumba encima de nadie.
	var encerrado: Tablero3D = _tablero(arbol, "8/8/8/2ppp3/2pkp3/2ppp3/8/4K3 w - - 0 1", true)
	await arbol.process_frame
	Ajustes.poner("velocidad", 0.0)
	await encerrado.caer_rey(1, false)
	var tope: float = float((encerrado._nodos.get(Posicion.casilla_de("d4")) as Node2D).get_meta("caida_tope", 1.0))
	if tope > 0.5:
		motivo = "sin sitio el rey se recuesta (se tumbo %.2f)" % tope
	encerrado.queue_free()
	Ajustes.poner("velocidad", 1.0)
	if Engine.time_scale != 1.0:
		motivo = "el tiempo vuelve a su paso"
		Engine.time_scale = 1.0
	return motivo


## Las piezas torneadas por codigo (el juego "torneado"; el clasico y el caballo tienen sus pruebas en test_piezas_3d).
func test_piezas_3d_torneadas_y_cruz(arbol: SceneTree) -> String:
	await arbol.process_frame
	Ajustes.poner("piezas_3d", "torneado")
	var motivo: String = _torneadas()
	Ajustes.poner("piezas_3d", str(Ajustes.DEFECTO["piezas_3d"]))
	return motivo


func _torneadas() -> String:
	var medidas: String = ""
	for tipo: int in range(1, 7):
		var alto: float = Piezas3D.malla(tipo).get_aabb().end.y
		if absf(alto - Piezas3D.alto(tipo)) > 0.08:
			medidas += " %d: %.2f (declarado %.2f)" % [tipo, alto, Piezas3D.alto(tipo)]
	if medidas != "":
		return "alto de malla distinto del declarado (el raton la tocaria mal):" + medidas
	# La cruz del rey es plana en x de la pieza: girada con su color, queda de frente a la camara (normal en z).
	var rey: ArrayMesh = Piezas3D.malla(Posicion.REY)
	var cruz: AABB = AABB()
	var primera: bool = true
	var arreglo: Array = rey.surface_get_arrays(rey.get_surface_count() - 1)
	for v: Vector3 in arreglo[Mesh.ARRAY_VERTEX]:
		if primera:
			cruz = AABB(v, Vector3.ZERO)
			primera = false
		cruz = cruz.expand(v)
	if cruz.size.x > cruz.size.z * 0.6:
		return "la cruz del rey es plana en x (ancho %.2f, grueso %.2f)" % [cruz.size.z, cruz.size.x]
	# Aristas nitidas: el canto de la peana tiene dos normales distintas en el mismo punto.
	var normales: Array = Piezas3D._normales_de(Piezas3D._peana(0.3))
	var nitidas: int = 0
	for par: Array in normales:
		if (par[0] as Vector2).angle_to(par[1]) != 0.0:
			nitidas += 1
	if nitidas < 2:
		return "la peana tiene aristas nitidas (bisel), no todo suavizado"
	return ""


func test_los_golpes_no_suenan_igual_dos_veces_seguidas(arbol: SceneTree) -> String:
	await arbol.process_frame
	if Sonido._clave("mover", "madera", 1, 0) != "mover/madera/1" or Sonido._clave("mover", "madera", 1, 2) == "mover/madera/1":
		return "la version 0 conserva su nombre y las otras llevan el suyo"
	if Sonido._clave("jaque", "madera", 1, 2) != "jaque":
		return "los sonidos fijos no tienen versiones"
	var a: PackedByteArray = Sonido._fabricar("mover", "madera", 1.0, 0).data
	var b: PackedByteArray = Sonido._fabricar("mover", "madera", 1.0, 1).data
	if a == b:
		return "las versiones de un golpe tienen que sonar distinto"
	# Eleccion de version: nunca la misma dos veces seguidas (aunque en headless no suene nada).
	var anterior: int = -1
	for _i: int in 30:
		var elegida: int = Sonido._azar.randi_range(0, Sonido.VARIANTES - 2)
		if elegida >= anterior and anterior >= 0:
			elegida += 1
		if elegida == anterior:
			return "se repitio la misma version"
		anterior = elegida
	return ""


func test_modo_sobrio_sin_inclinarse_ni_rebotar(arbol: SceneTree) -> String:
	var tablero: Tablero = _tablero(arbol, "4k3/8/8/8/8/8/8/1N2K3 w - - 0 1", false)
	Ajustes.poner("sobrio", true)
	await arbol.process_frame
	var medidas: Array = await _durante(arbol, tablero, "Nc3", func(t: Tablero) -> Vector2:
		var nodo: Node2D = t._nodos.get(Posicion.casilla_de("c3"))
		return Vector2(float(nodo.get_meta("inclinacion", 0.0)), float(nodo.get_meta("alto", 0.0))) if nodo != null else Vector2.ZERO)
	await arbol.create_timer(0.3).timeout
	var nodo: Node2D = tablero._nodos.get(Posicion.casilla_de("c3"))
	var motivo: String = ""
	for m: Vector2 in medidas:
		if absf(m.x) > 0.0001:
			motivo = "en modo sobrio la pieza no se inclina"
		if m.y > 0.3:
			motivo = "en modo sobrio el salto es bajo (%.2f)" % m.y
	if nodo.get_meta("aplaste", Vector2.ONE) != Vector2.ONE:
		motivo = "en modo sobrio la pieza no rebota al llegar"
	Ajustes.poner("sobrio", false)
	tablero.queue_free()
	return motivo


func test_el_acercamiento_del_mate_no_corta_la_fila_de_cerca(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol, "4k3/8/8/8/8/8/8/4K3 w - - 0 1", true)
	await arbol.process_frame
	# Forzar el acercamiento mas fuerte sobre una esquina y mirar que las esquinas y las copas sigan dentro.
	tablero._foco_jugada = Vector3(3.5, 0.0, 3.5) * 0.35
	tablero._zoom_jugada = 0.7
	tablero._mover_camara(0.0)
	var zona: Rect2 = tablero._zona_visible()
	var motivo: String = ""
	for punto: Vector3 in tablero._esquinas():
		var en_pantalla: Vector2 = tablero._camara.unproject_position(punto)
		if not zona.grow(1.0).has_point(en_pantalla):
			motivo = "con el acercamiento, %s queda fuera de la imagen" % punto
	tablero.queue_free()
	return motivo


func test_revision_cabe_en_720(arbol: SceneTree) -> String:
	await arbol.process_frame
	var revision: PantallaRevision = PantallaRevision.new()
	var partida: Partida = Partida.nueva()
	for san: String in "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#".split(" "):
		partida.jugar(Notacion.de_san(partida.posicion, san))
	revision.partida = partida
	# La pantalla ocupa toda su caja: se mete en una de 1280 x 720 (la ventana de las pruebas es mas grande).
	var caja720: Control = Control.new()
	caja720.size = Vector2(1280, 720)
	arbol.root.add_child(caja720)
	caja720.add_child(revision)
	revision.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for _i: int in 6:
		await arbol.process_frame
	var motivo: String = ""
	# Nada se sale de la pantalla: ni el tablero ni ningun boton, campo o lista del lateral.
	var pantalla: Rect2 = Rect2(Vector2.ZERO, Vector2(1280, 720)).grow(1.0)
	if revision.size.x > 1281.0 or revision.size.y > 721.0:
		motivo = "la revision pide mas de 1280 x 720 (mide %s)" % revision.size
	var lado_tablero: float = revision.tablero.lado + 2.0 * revision.tablero._marco()
	var caja_tablero: Rect2 = Rect2(revision.tablero.global_position - Vector2.ONE * revision.tablero._marco(), Vector2.ONE * lado_tablero)
	if motivo == "" and not pantalla.encloses(caja_tablero):
		motivo = "el tablero se sale de la pantalla de 1280 x 720: %s" % caja_tablero
	var pendientes: Array[Node] = [revision]
	while not pendientes.is_empty() and motivo == "":
		var nodo: Node = pendientes.pop_back()
		pendientes.append_array(nodo.get_children())
		if nodo is Control and (nodo as Control).is_visible_in_tree() and (nodo is BaseButton or nodo is ItemList or nodo is LineEdit):
			var caja: Rect2 = (nodo as Control).get_global_rect()
			if caja.size.x > 0.0 and not pantalla.encloses(caja):
				motivo = "%s se sale de la pantalla de 1280 x 720: %s" % [nodo.name, caja]
	if motivo != "":
		pass
	elif revision._grafica.custom_minimum_size.y > 720.0 * 0.13 + 1.0:
		motivo = "en 720 de alto la grafica cede sitio (mide %.0f)" % revision._grafica.custom_minimum_size.y
	elif revision._lista.custom_minimum_size.y < 60.0:
		motivo = "la lista de jugadas tiene un alto minimo (no un renglon cortado)"
	elif revision._detalle.fit_content:
		motivo = "el detalle se desplaza si no cabe: no empuja el tablero fuera"
	caja720.queue_free()
	return motivo


func test_cambiar_la_posicion_mientras_cae_una_pieza_soltada(arbol: SceneTree) -> String:
	var tablero: Tablero = _tablero(arbol, "4k3/8/8/8/8/8/8/1N2K3 w - - 0 1", true)
	await arbol.process_frame
	# Como al soltar con el raton: la pieza ya esta sobre su destino, todavia en el aire.
	var caballo: Node2D = tablero._nodos.get(Posicion.casilla_de("b1"))
	caballo.position = tablero._centro(Posicion.casilla_de("c3"))
	caballo.set_meta("alto", 0.5)
	var terminada: Array[bool] = [false]
	tablero.animacion_terminada.connect(func() -> void: terminada[0] = true, CONNECT_ONE_SHOT)
	tablero.animar(Notacion.de_san(tablero.posicion, "Nc3"))
	tablero.poner(Posicion.desde_fen("4k3/8/8/8/8/8/8/4K3 w - - 0 1"))
	# Por tiempo, no por cuadros: con muchos fps 30 cuadros no alcanzan para que acabe una animacion.
	await arbol.create_timer(0.6).timeout
	var motivo: String = ""
	if not terminada[0] or tablero.ocupado:
		motivo = "la animacion cortada tiene que terminar y soltar el tablero"
	tablero.queue_free()
	return motivo


func test_las_orejas_del_caballo_se_pueden_tocar(_arbol: SceneTree) -> String:
	# La franja de las orejas (lo mas alto del caballo): en su centro se toca; bien a un lado, no.
	var alto: float = Piezas3D.alto(Posicion.CABALLO)
	var tabla: PackedFloat32Array = Piezas3D._medidas_de(Posicion.CABALLO)["tabla"]
	var i: int = (Piezas3D.PASOS_RADIO - 2) * 4
	var oreja: Vector3 = Vector3((tabla[i] + tabla[i + 1]) * 0.5, alto * (Piezas3D.PASOS_RADIO - 1.5) / Piezas3D.PASOS_RADIO, 0.0)
	if not Piezas3D.contiene(Posicion.CABALLO, oreja):
		return "un clic en la oreja del caballo tiene que tocar el caballo"
	if Piezas3D.contiene(Posicion.CABALLO, oreja + Vector3(0.0, 0.0, 0.3)):
		return "lejos de la oreja (de lado) no se toca el caballo"
	if Piezas3D.contiene(Posicion.CABALLO, oreja + Vector3(0.0, 0.2, 0.0)):
		return "por encima de las orejas no hay caballo"
	return ""


func test_enroque_960_con_el_rey_quieto_la_torre_salta(arbol: SceneTree) -> String:
	# Rey en g1 y torre en h1: el rey no se mueve; la torre igual hace su salto (no aparece de golpe en f1).
	var tablero: Tablero = _tablero(arbol, "4k3/8/8/8/8/8/8/R5KR w HA - 0 1", false)
	await arbol.process_frame
	var torre: WeakRef = weakref(tablero._nodos.get(Posicion.casilla_de("h1")))
	var altos: Array = await _durante(arbol, tablero, "O-O", func(_t: Tablero) -> float:
		var nodo: Node2D = torre.get_ref()
		return float(nodo.get_meta("alto", 0.0)) if nodo != null else 0.0)
	tablero.queue_free()
	if altos.is_empty() or altos.max() < 1.0:
		return "la torre tiene que saltar por encima del rey (alto maximo %s)" % str(altos.max() if not altos.is_empty() else 0.0)
	return ""


func test_la_promocion_cortada_no_deja_el_peon_dibujado(arbol: SceneTree) -> String:
	var tablero: Tablero = _tablero(arbol, "8/4P2k/8/8/8/8/8/4K3 w - - 0 1", false)
	await arbol.process_frame
	var peon: WeakRef = weakref(tablero._nodos.get(Posicion.casilla_de("e7")))
	var terminada: Array[bool] = [false]
	tablero.animacion_terminada.connect(func() -> void: terminada[0] = true, CONNECT_ONE_SHOT)
	tablero.animar(Notacion.de_san(tablero.posicion, "e8=Q"))
	var limite: int = Time.get_ticks_msec() + 3000
	# (En _nodos, e8 es primero el peon que viaja; la dama aparece al llegar y entonces empieza la transformacion.)
	while Time.get_ticks_msec() < limite and (tablero._nodos.get(Posicion.casilla_de("e8")) == null
			or Posicion.tipo_de(int((tablero._nodos.get(Posicion.casilla_de("e8")) as Node2D).get_meta("pieza"))) != Posicion.DAMA):
		await arbol.process_frame
	await arbol.process_frame
	if peon.get_ref() == null:
		tablero.queue_free()
		return "la transformacion tenia que estar en marcha (el peon ya no estaba)"
	tablero.poner(Posicion.desde_fen("4k3/8/8/8/8/8/8/4K3 w - - 0 1"))
	for _i: int in 4:
		await arbol.process_frame
	var motivo: String = ""
	var peon_sigue: bool = peon.get_ref() != null
	await arbol.create_timer(1.0).timeout
	if peon_sigue:
		motivo = "al cambiar la posicion en mitad de la promocion el peon viejo se borra en el acto"
	elif not terminada[0]:
		motivo = "la animacion cortada termina"
	tablero.queue_free()
	return motivo


func test_la_version_del_golpe_sale_de_las_que_ya_estan_hechas(_arbol: SceneTree) -> String:
	var base: String = Sonido._clave("mover", "pulido", 1)
	var guardado: Dictionary = {"cache": Sonido._cache.duplicate(), "preparando": Sonido._preparando.duplicate()}
	# Hechas la 0 y la 1; la 2 "se esta haciendo" (asi no se fabrica nada de verdad en la prueba).
	Sonido._cache[Sonido._clave("mover", "pulido", 1, 0)] = AudioStreamWAV.new()
	Sonido._cache[Sonido._clave("mover", "pulido", 1, 1)] = AudioStreamWAV.new()
	Sonido._preparando[Sonido._clave("mover", "pulido", 1, 2)] = true
	Sonido._ultima_variante.erase(base)
	var anterior: int = -1
	var motivo: String = ""
	for _i: int in 20:
		var elegida: int = Sonido._elegir_variante("mover", "pulido", 1)
		if elegida == anterior:
			motivo = "sono la misma version dos veces seguidas (%d)" % elegida
		if elegida == 2:
			motivo = "eligio una version que todavia no esta hecha"
		anterior = elegida
	Sonido._cache = guardado["cache"]
	Sonido._preparando = guardado["preparando"]
	Sonido._ultima_variante.erase(base)
	return motivo


func test_volver_a_tomar_una_pieza_que_rebota_no_pierde_la_altura(arbol: SceneTree) -> String:
	var tablero: Tablero = _tablero(arbol, "4k3/8/8/8/8/8/8/1N2K3 w - - 0 1", false)
	await arbol.process_frame
	var caballo: Node2D = tablero._nodos.get(Posicion.casilla_de("b1"))
	tablero._asentar(caballo, Vector2.RIGHT, 1.0)
	await arbol.process_frame
	tablero._alzar(caballo, Tablero.ALTO_EN_LA_MANO)
	# Por tiempo, no por cuadros: con muchos fps 30 cuadros no alcanzan para que acabe una animacion.
	await arbol.create_timer(0.6).timeout
	var alto: float = float(caballo.get_meta("alto", 0.0))
	tablero.queue_free()
	if absf(alto - Tablero.ALTO_EN_LA_MANO) > 0.01:
		return "tomada mientras rebota, la pieza tiene que quedar en la mano (alto %.2f)" % alto
	return ""


func test_volver_a_tomar_una_pieza_que_regresa_la_deja_en_la_mano(arbol: SceneTree) -> String:
	var tablero: Tablero = _tablero(arbol, "4k3/8/8/8/8/8/8/1N2K3 w - - 0 1", false)
	await arbol.process_frame
	var b1: int = Posicion.casilla_de("b1")
	var caballo: Node2D = tablero._nodos.get(b1)
	# Se solto lejos (casilla invalida) y vuelve; a medio camino se agarra otra vez.
	tablero._seleccion = b1
	tablero._arrastrada = caballo
	caballo.position = tablero._centro(Posicion.casilla_de("g4"))
	caballo.set_meta("alto", Tablero.ALTO_EN_LA_MANO)
	tablero._soltar_arrastre(true, true)
	await arbol.process_frame
	await arbol.process_frame
	tablero._arrastrada = caballo
	var en_mano: Vector2 = Vector2(400, 300)
	caballo.position = en_mano
	tablero._alzar(caballo, Tablero.ALTO_EN_LA_MANO)
	# Por tiempo, no por cuadros: con muchos fps 30 cuadros no alcanzan para que acabe una animacion.
	await arbol.create_timer(0.6).timeout
	var motivo: String = ""
	if caballo.has_meta("asiento"):
		motivo = "el regreso tiene que quedar cancelado al volver a agarrarla"
	elif caballo.position != en_mano:
		motivo = "el regreso siguio moviendo la pieza que se volvio a agarrar"
	elif absf(float(caballo.get_meta("alto", 0.0)) - Tablero.ALTO_EN_LA_MANO) > 0.01:
		motivo = "el regreso le bajo la altura a la pieza que se volvio a agarrar"
	tablero._arrastrada = null
	tablero.queue_free()
	return motivo


func test_una_jugada_nueva_cancela_el_regreso_y_la_transformacion(arbol: SceneTree) -> String:
	var motivo: String = ""
	# Regreso de un soltar invalido y, mientras vuelve, la jugada legal por clic.
	var tablero: Tablero = _tablero(arbol, "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", false)
	await arbol.process_frame
	var e2: int = Posicion.casilla_de("e2")
	var peon: Node2D = tablero._nodos.get(e2)
	tablero._seleccion = e2
	tablero._arrastrada = peon
	peon.position = tablero._centro(Posicion.casilla_de("e5"))
	peon.set_meta("alto", Tablero.ALTO_EN_LA_MANO)
	tablero._soltar_arrastre(true, true)
	await arbol.process_frame
	await _durante(arbol, tablero, "e4", func(_t: Tablero) -> float: return 0.0)
	# Por tiempo, no por cuadros: con muchos fps 30 cuadros no alcanzan para que acabe una animacion.
	await arbol.create_timer(0.6).timeout
	if peon.position.distance_to(tablero._centro(Posicion.casilla_de("e4"))) > 1.0:
		motivo = "el regreso pudo mas que la jugada: el peon quedo en %s" % peon.position
	tablero.queue_free()
	# Promocion y, mientras la dama aparece, se la agarra: la transformacion la suelta y el peon se va.
	var otro: Tablero = _tablero(arbol, "8/4P2k/8/8/8/8/8/4K3 w - - 0 1", false)
	await arbol.process_frame
	var viejo: WeakRef = weakref(otro._nodos.get(Posicion.casilla_de("e7")))
	otro.animar(Notacion.de_san(otro.posicion, "e8=Q"))
	var limite: int = Time.get_ticks_msec() + 3000
	# (En _nodos, e8 es primero el peon que viaja; la dama aparece al llegar.)
	while Time.get_ticks_msec() < limite and (otro._nodos.get(Posicion.casilla_de("e8")) == null
			or Posicion.tipo_de(int((otro._nodos.get(Posicion.casilla_de("e8")) as Node2D).get_meta("pieza"))) != Posicion.DAMA):
		await arbol.process_frame
	await arbol.process_frame
	var dama: Node2D = otro._nodos.get(Posicion.casilla_de("e8"))
	otro._arrastrada = dama
	otro._alzar(dama, Tablero.ALTO_EN_LA_MANO)
	await arbol.process_frame
	otro._soltar_arrastre(false)
	dama.set_meta("alto", 0.0)
	await arbol.create_timer(0.9).timeout
	if motivo == "" and viejo.get_ref() != null:
		motivo = "el peon de la promocion se queda si la dama se agarra antes de terminar"
	elif motivo == "" and (dama.get_meta("aplaste", Vector2.ONE) != Vector2.ONE or float(dama.get_meta("giro", 0.0)) != 0.0 or float(dama.get_meta("alto", 0.0)) != 0.0):
		motivo = "la transformacion siguio escribiendo la dama despues de agarrarla"
	otro.queue_free()
	return motivo


func test_una_jugada_nueva_empieza_con_la_pieza_entera(arbol: SceneTree) -> String:
	# Recien promovida (encogida y de canto) y el motor la vuelve a mover enseguida: queda entera, no invisible.
	var tablero: Tablero = _tablero(arbol, "8/4P2k/8/8/8/8/8/4K3 w - - 0 1", false)
	await arbol.process_frame
	tablero.animar(Notacion.de_san(tablero.posicion, "e8=Q"))
	var limite: int = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < limite and (tablero._nodos.get(Posicion.casilla_de("e8")) == null
			or Posicion.tipo_de(int((tablero._nodos.get(Posicion.casilla_de("e8")) as Node2D).get_meta("pieza"))) != Posicion.DAMA):
		await arbol.process_frame
	await arbol.process_frame
	var dama: Node2D = tablero._nodos.get(Posicion.casilla_de("e8"))
	await _durante(arbol, tablero, "Kh6", func(_t: Tablero) -> float: return 0.0)
	await _durante(arbol, tablero, "Qe6+", func(_t: Tablero) -> float: return 0.0)
	await arbol.create_timer(0.8).timeout
	var motivo: String = ""
	if float(dama.get_meta("giro", 0.0)) != 0.0 or dama.get_meta("aplaste", Vector2.ONE) != Vector2.ONE:
		motivo = "la dama quedo de canto o encogida (giro %.2f, aplaste %s)" % [float(dama.get_meta("giro", 0.0)), str(dama.get_meta("aplaste"))]
	tablero.queue_free()
	return motivo


func test_el_peon_que_corona_arrastrado_se_posa_para_elegir(arbol: SceneTree) -> String:
	var tablero: Tablero = _tablero(arbol, "8/4P2k/8/8/8/8/8/4K3 w - - 0 1", false)
	await arbol.process_frame
	var e7: int = Posicion.casilla_de("e7")
	var peon: Node2D = tablero._nodos.get(e7)
	tablero._seleccion = e7
	tablero._destinos = {}
	for j: int in tablero.posicion.legales():
		if Posicion.desde_de(j) == e7:
			var lista: Array = tablero._destinos.get(Posicion.hacia_de(j), [])
			lista.append(j)
			tablero._destinos[Posicion.hacia_de(j)] = lista
	tablero._arrastrada = peon
	tablero._alzar(peon, Tablero.ALTO_EN_LA_MANO)
	await arbol.process_frame
	tablero._al_soltar(tablero._centro(Posicion.casilla_de("e8")))
	await arbol.create_timer(0.4).timeout
	var alto: float = float(peon.get_meta("alto", 0.0))
	var eligiendo: bool = not tablero._promocion.is_empty()
	tablero.queue_free()
	if not eligiendo:
		return "soltar en e8 tiene que abrir la eleccion de pieza"
	if alto > 0.001:
		return "el peon tiene que posarse mientras se elige (alto %.2f)" % alto
	return ""


## Las almenas de la torre son piezas cerradas: cada arista la comparten dos caras, tambien en el bisel de las tapas
## de los lados (antes la tapa conservaba la esquina que el bisel le quita al anillo y ese borde quedaba abierto).
## Solo queda abierta la base, que va apoyada sobre el borde torneado de la torre.
func test_las_almenas_de_la_torre_cierran_con_su_bisel(_arbol: SceneTree) -> String:
	var obra: SurfaceTool = Piezas3D._obra()
	var base: float = 0.965
	Piezas3D._almena(obra, 0.178, 0.262, base, Piezas3D.ALTO[Posicion.TORRE], 0.3, 1.3)
	var malla: ArrayMesh = ArrayMesh.new()
	obra.commit(malla)
	var caras: PackedVector3Array = malla.get_faces()
	var veces: Dictionary = {}
	var extremos: Dictionary = {}
	for i: int in range(0, caras.size(), 3):
		for k: int in 3:
			var a: Vector3 = caras[i + k].snappedf(0.0001)
			var b: Vector3 = caras[i + (k + 1) % 3].snappedf(0.0001)
			var clave: String = str(a) + str(b) if str(a) < str(b) else str(b) + str(a)
			veces[clave] = int(veces.get(clave, 0)) + 1
			extremos[clave] = [a, b]
	if veces.is_empty():
		return "la almena no tiene caras"
	for clave: Variant in veces:
		var a: Vector3 = extremos[clave][0]
		var b: Vector3 = extremos[clave][1]
		var en_la_base: bool = absf(a.y - base) < 0.001 and absf(b.y - base) < 0.001
		if int(veces[clave]) != 2 and not en_la_base:
			return "la arista %s - %s de la almena queda suelta (la comparten %d caras)" % [a, b, veces[clave]]
	return ""
