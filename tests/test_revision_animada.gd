extends RefCounted
## Revision (0.7.2): al pasar de jugada la pieza viaja (adelante y atras, capturas y enroques, en 2D y en 3D) y nunca
## se hace cola: un salto, o un paso que llega con la pieza anterior en viaje, corta y pone la posicion.

const JUGADAS: Array[String] = ["e4", "d5", "exd5", "Nf6", "Nf3", "Nxd5", "Bc4", "e6", "O-O"]


func _abrir(arbol: SceneTree, tres_d: bool, jugadas: Array[String] = JUGADAS) -> PantallaRevision:
	Ajustes.poner("vista_3d", tres_d)
	Ajustes.poner("velocidad", 1.0)
	var pantalla: PantallaRevision = PantallaRevision.new()
	pantalla.partida = Partida.nueva()
	for san: String in jugadas:
		pantalla.partida.jugar_san(san)
	pantalla.size = Vector2(1280, 720)
	arbol.root.add_child(pantalla)
	return pantalla


func _cerrar(arbol: SceneTree, pantalla: PantallaRevision) -> void:
	pantalla.queue_free()
	Ajustes.poner("vista_3d", Ajustes.DEFECTO["vista_3d"])
	await arbol.process_frame


func _despues(pantalla: PantallaRevision, i: int) -> Posicion:
	var p: Posicion = pantalla.partida.posicion_inicial()
	for n: int in i + 1:
		p.hacer(pantalla.partida.jugadas[n])
	return p


## Espera a que el tablero quede quieto. Devuelve los milisegundos que tardo (-1 si no acabo en 3 s).
func _quieto(arbol: SceneTree, tablero: Tablero) -> int:
	var inicio: int = Time.get_ticks_msec()
	while tablero.ocupado_del_todo():
		if Time.get_ticks_msec() - inicio > 3000:
			return -1
		await arbol.process_frame
	return Time.get_ticks_msec() - inicio


## "" si el tablero muestra justo esa posicion: la misma clave, una pieza por casilla ocupada y cada una en su centro.
func _igual(tablero: Tablero, p: Posicion) -> String:
	if tablero.posicion.clave() != p.clave():
		return "el tablero no quedo en la posicion de la jugada"
	for casilla: int in 64:
		var nodo: Node2D = tablero._nodos.get(casilla)
		if (p.pieza(casilla) != 0) != (nodo != null and is_instance_valid(nodo)):
			return "sobra o falta una pieza en %s" % Posicion.nombre_casilla(casilla)
		if nodo != null and (int(nodo.get_meta("pieza")) != p.pieza(casilla) or nodo.position.distance_to(tablero._centro(casilla)) > 0.5):
			return "la pieza de %s no es la suya o no quedo en su centro" % Posicion.nombre_casilla(casilla)
	return ""


func _recorrido(arbol: SceneTree, tres_d: bool) -> String:
	var pantalla: PantallaRevision = _abrir(arbol, tres_d)
	var tablero: Tablero = pantalla.tablero
	var motivo: String = ""
	if Tablero3D.es_3d(tablero) != tres_d:
		motivo = "la revision no abrio en la vista pedida"
	## Adelante, de una en una: cada jugada viaja (incluye capturas y el enroque) y queda donde debe.
	for i: int in JUGADAS.size():
		if not motivo.is_empty():
			break
		pantalla._mostrar(i)
		tablero = pantalla.tablero
		var destino: int = tablero._hacia_visible(pantalla.partida.jugadas[i])
		if not tablero.ocupado:
			motivo = "la jugada %s debe animarse al avanzar" % JUGADAS[i]
		elif tablero.posicion.clave() != _despues(pantalla, i).clave():
			motivo = "al avanzar, la posicion debe ser ya la de %s" % JUGADAS[i]
		elif (tablero._nodos[destino] as Node2D).position.distance_to(tablero._centro(destino)) < 1.0:
			motivo = "la pieza de %s aparecio en su destino en vez de viajar" % JUGADAS[i]
		else:
			var tardo: int = await _quieto(arbol, tablero)
			if tardo < 0 or tardo > 900:
				motivo = "la animacion de %s debe ser corta (tardo %d ms)" % [JUGADAS[i], tardo]
			else:
				motivo = _igual(tablero, _despues(pantalla, i))
	## Atras, de una en una: la pieza vuelve viajando; la capturada y la torre del enroque reaparecen en su sitio.
	for i: int in range(JUGADAS.size() - 2, -2, -1):
		if not motivo.is_empty():
			break
		var deshecha: int = pantalla.partida.jugadas[i + 1]
		pantalla._mostrar(i)
		var origen: int = Posicion.desde_de(deshecha)
		if not tablero.ocupado:
			motivo = "al volver de %s la pieza debe animarse" % JUGADAS[i + 1]
		elif (tablero._nodos[origen] as Node2D).position.distance_to(tablero._centro(origen)) < 1.0:
			motivo = "al volver de %s la pieza aparecio en su casilla en vez de viajar" % JUGADAS[i + 1]
		else:
			var tardo: int = await _quieto(arbol, tablero)
			if tardo < 0 or tardo > 900:
				motivo = "la vuelta de %s debe ser corta (tardo %d ms)" % [JUGADAS[i + 1], tardo]
			else:
				motivo = _igual(tablero, _despues(pantalla, i))
	await _cerrar(arbol, pantalla)
	return motivo


func test_cada_jugada_viaja_adelante_y_atras_en_2d(arbol: SceneTree) -> String:
	return await _recorrido(arbol, false)


func test_cada_jugada_viaja_adelante_y_atras_en_3d(arbol: SceneTree) -> String:
	return await _recorrido(arbol, true)


func _sin_cola(arbol: SceneTree, tres_d: bool) -> String:
	var pantalla: PantallaRevision = _abrir(arbol, tres_d)
	var tablero: Tablero = pantalla.tablero
	var motivo: String = ""
	## Tecla sostenida: muchos pasos sin esperar. La primera viaja; las demas cortan y ponen la posicion.
	for i: int in 7:
		pantalla._mostrar(i)
		if tablero.posicion.clave() != _despues(pantalla, i).clave():
			motivo = "con pasos seguidos el tablero se atraso en la jugada %d" % i
			break
	if motivo.is_empty() and tablero._animando > 1:
		motivo = "se hizo cola de animaciones (%d a la vez)" % tablero._animando
	if motivo.is_empty():
		motivo = _igual(tablero, _despues(pantalla, 6))
	var tardo: int = await _quieto(arbol, tablero)
	if motivo.is_empty() and (tardo < 0 or tardo > 600):
		motivo = "tras siete pasos seguidos el tablero debe quedar libre enseguida (tardo %d ms)" % tardo
	if motivo.is_empty():
		motivo = _igual(tablero, _despues(pantalla, 6))
	## Lo mismo hacia atras.
	if motivo.is_empty():
		for i: int in range(5, 0, -1):
			pantalla._mostrar(i)
		motivo = _igual(tablero, _despues(pantalla, 1))
		await _quieto(arbol, tablero)
	## Un salto (clic en la lista, la grafica, el siguiente momento) no viaja: pone la posicion.
	if motivo.is_empty():
		pantalla._mostrar(8)
		if tablero.ocupado_del_todo():
			motivo = "un salto de varias jugadas no se anima"
		else:
			motivo = _igual(tablero, _despues(pantalla, 8))
	## Un paso que llega con la pieza todavia en viaje corta: nada queda a medias.
	if motivo.is_empty():
		pantalla._mostrar(7)
		await arbol.process_frame
		pantalla._mostrar(6)
		if tablero.posicion.clave() != _despues(pantalla, 6).clave():
			motivo = "el paso que corta debe dejar su posicion"
		await _quieto(arbol, tablero)
		if motivo.is_empty():
			motivo = _igual(tablero, _despues(pantalla, 6))
	await _cerrar(arbol, pantalla)
	return motivo


## Cortar una captura a medio viaje (la que captura va en camino y la capturada aun no se rompe) no deja a la capturada
## dibujada sobre la posicion nueva.
func _corte_de_captura(arbol: SceneTree, tres_d: bool) -> String:
	var pantalla: PantallaRevision = _abrir(arbol, tres_d)
	var tablero: Tablero = pantalla.tablero
	pantalla._mostrar(1)
	await _quieto(arbol, tablero)
	pantalla._mostrar(2)
	await arbol.process_frame
	var motivo: String = "" if tablero.ocupado else "la captura exd5 debe estar en viaje"
	pantalla._mostrar(3)
	if motivo.is_empty():
		motivo = _igual(tablero, _despues(pantalla, 3))
	var piezas: int = 0
	for casilla: int in 64:
		piezas += int(_despues(pantalla, 3).pieza(casilla) != 0)
	var dibujadas: int = 0
	for hijo: Node in tablero.get_children():
		if hijo is Node2D and hijo.has_meta("pieza") and not hijo.is_queued_for_deletion():
			dibujadas += 1
	if motivo.is_empty() and dibujadas != piezas:
		motivo = "tras cortar la captura quedan %d piezas dibujadas y la posicion tiene %d" % [dibujadas, piezas]
	if motivo.is_empty() and tres_d and (tablero as Tablero3D).piezas_3d() != piezas:
		motivo = "tras cortar la captura quedan %d piezas 3D y la posicion tiene %d" % [(tablero as Tablero3D).piezas_3d(), piezas]
	await _quieto(arbol, tablero)
	if motivo.is_empty():
		motivo = _igual(tablero, _despues(pantalla, 3))
	await _cerrar(arbol, pantalla)
	return motivo


func test_cortar_una_captura_no_deja_la_pieza_capturada_en_2d(arbol: SceneTree) -> String:
	return await _corte_de_captura(arbol, false)


func test_cortar_una_captura_no_deja_la_pieza_capturada_en_3d(arbol: SceneTree) -> String:
	return await _corte_de_captura(arbol, true)


func test_pasos_seguidos_y_saltos_no_hacen_cola_en_2d(arbol: SceneTree) -> String:
	return await _sin_cola(arbol, false)


func test_pasos_seguidos_y_saltos_no_hacen_cola_en_3d(arbol: SceneTree) -> String:
	return await _sin_cola(arbol, true)


## Chess960: rey en e1 y torre ya en f1. Al deshacer el enroque corto la torre no se mueve y esta en el camino de
## vuelta del rey (g1 -> e1): el rey la salta por encima, no la atraviesa.
func test_al_volver_de_un_enroque_960_el_rey_salta_la_torre_quieta(arbol: SceneTree) -> String:
	Ajustes.poner("velocidad", 1.0)
	var tablero: Tablero = Tablero.new()
	var antes: Posicion = Posicion.desde_fen("4k3/8/8/8/8/8/8/4KR2 w F - 0 1")
	tablero.posicion = antes.copia()
	tablero.lado = 480.0
	arbol.root.add_child(tablero)
	var enroque: int = 0
	for j: int in antes.legales():
		if Posicion.es_enroque(j):
			enroque = j
	if enroque == 0:
		tablero.queue_free()
		return "la posicion de prueba debe permitir el enroque"
	var despues: Posicion = antes.copia()
	despues.hacer(enroque)
	tablero.poner(despues, enroque)
	tablero.desandar(enroque, antes)
	var rey: Node2D = tablero._nodos.get(Posicion.casilla_de("e1"))
	var torre: Node2D = tablero._nodos.get(Posicion.casilla_de("f1"))
	var motivo: String = ""
	if rey == null or torre == null or not tablero.ocupado:
		motivo = "al deshacer el enroque el rey debe volver viajando y la torre seguir en f1"
	var alto_al_cruzar: float = -1.0
	var inicio: int = Time.get_ticks_msec()
	while motivo.is_empty() and tablero.ocupado_del_todo() and Time.get_ticks_msec() - inicio < 3000:
		await arbol.process_frame
		if is_instance_valid(rey) and absf(rey.position.x - torre.position.x) < tablero.lado / 16.0:
			alto_al_cruzar = maxf(alto_al_cruzar, float(rey.get_meta("alto", 0.0)))
	if motivo.is_empty() and alto_al_cruzar < Piezas3D.ALTO_MAXIMO:
		motivo = "el rey debe pasar por encima de la torre quieta (alto al cruzar: %.2f)" % alto_al_cruzar
	if motivo.is_empty():
		motivo = _igual(tablero, antes)
	tablero.queue_free()
	await arbol.process_frame
	return motivo


func test_con_animaciones_apagadas_la_jugada_se_pone_de_golpe(arbol: SceneTree) -> String:
	var pantalla: PantallaRevision = _abrir(arbol, false)
	Ajustes.poner("velocidad", 0.0)
	var motivo: String = ""
	pantalla._mostrar(0)
	await arbol.process_frame
	pantalla._mostrar(1)
	await arbol.process_frame
	pantalla._mostrar(0)
	if pantalla.tablero.ocupado_del_todo():
		motivo = "sin animaciones el tablero no queda ocupado"
	else:
		motivo = _igual(pantalla.tablero, _despues(pantalla, 0))
	Ajustes.poner("velocidad", 1.0)
	await _cerrar(arbol, pantalla)
	return motivo


func test_cambiar_de_vista_a_media_jugada_espera_y_cambia(arbol: SceneTree) -> String:
	var pantalla: PantallaRevision = _abrir(arbol, false)
	var motivo: String = ""
	pantalla._mostrar(0)
	Ajustes.poner("vista_3d", true)
	if Tablero3D.es_3d(pantalla.tablero):
		motivo = "el tablero no se cambia con una pieza en viaje"
	var inicio: int = Time.get_ticks_msec()
	while not Tablero3D.es_3d(pantalla.tablero) and Time.get_ticks_msec() - inicio < 3000:
		await arbol.process_frame
	if motivo.is_empty() and not Tablero3D.es_3d(pantalla.tablero):
		motivo = "al llegar la pieza, la vista debe cambiar a la pedida"
	if motivo.is_empty():
		motivo = _igual(pantalla.tablero, _despues(pantalla, 0))
	if motivo.is_empty() and not is_equal_approx(pantalla.tablero.calma, PantallaRevision.CALMA):
		motivo = "el tablero nuevo conserva el ritmo de la revision"
	await _cerrar(arbol, pantalla)
	return motivo


## 0.8.1: en la revision 3D, con «La camara acompana» encendido, pasar jugadas no acerca la camara en cada captura o
## jaque (al jugar si, y tambien despues de cambiar de vista).
func test_en_la_revision_la_camara_no_se_acerca_en_capturas_ni_jaques(arbol: SceneTree) -> String:
	Ajustes.poner("camara_3d", true)
	Ajustes.poner("sobrio", false)
	var jugadas: Array[String] = ["e4", "d5", "exd5", "Qxd5", "Bb5+"]
	var pantalla: PantallaRevision = _abrir(arbol, true, jugadas)
	var motivo: String = ""
	for _vuelta: int in 2:
		var tablero: Tablero3D = pantalla.tablero as Tablero3D
		if tablero == null or tablero.acercar_en_jugadas:
			motivo = "el tablero de la revision debe tener la camara quieta en las jugadas"
			break
		## exd5 y Qxd5 son capturas, Bb5+ es un jaque sin captura.
		pantalla._mostrar(-1)
		await _quieto(arbol, tablero)
		for i: int in jugadas.size():
			pantalla._mostrar(i)
			for _n: int in 6:
				await arbol.process_frame
				if tablero._zoom_jugada != 1.0 or tablero._foco_jugada != Vector3.ZERO:
					motivo = "la camara se acerco al pasar a %s en la revision" % jugadas[i]
			await _quieto(arbol, tablero)
		if not motivo.is_empty():
			break
		## Cambiar a 2D y volver a 3D conserva la camara quieta.
		for tres_d: bool in [false, true]:
			Ajustes.poner("vista_3d", tres_d)
			var inicio: int = Time.get_ticks_msec()
			while Tablero3D.es_3d(pantalla.tablero) != tres_d and Time.get_ticks_msec() - inicio < 3000:
				await arbol.process_frame
			if Tablero3D.es_3d(pantalla.tablero) != tres_d:
				motivo = "no se pudo cambiar de vista durante la revision"
				break
		if not motivo.is_empty():
			break
	await _cerrar(arbol, pantalla)
	if motivo.is_empty():
		motivo = await _comprobar_que_al_jugar_se_acerca(arbol)
	Ajustes.poner("camara_3d", Ajustes.DEFECTO["camara_3d"])
	Ajustes.poner("sobrio", Ajustes.DEFECTO["sobrio"])
	return motivo


func _comprobar_que_al_jugar_se_acerca(arbol: SceneTree) -> String:
	## Al jugar, el mismo tablero 3D si se acerca en una captura.
	var jugar: Tablero3D = Tablero3D.crear_con(true) as Tablero3D
	jugar.posicion = _despues_san(["e4", "d5"])
	jugar.lado = 480.0
	arbol.root.add_child(jugar)
	await arbol.process_frame
	jugar.animar(Notacion.de_san(jugar.posicion, "exd5"))
	var acerco: bool = false
	for _n: int in 20:
		await arbol.process_frame
		if jugar._zoom_jugada < 1.0:
			acerco = true
			break
	await _quieto(arbol, jugar)
	jugar.queue_free()
	if not acerco:
		return "al jugar en 3D, una captura debe seguir acercando la camara"
	return ""


func _despues_san(sans: Array) -> Posicion:
	var p: Posicion = Posicion.inicial()
	for san: String in sans:
		p.hacer(Notacion.de_san(p, san))
	return p
