extends RefCounted
## Las pantallas de "Aprender" usadas como las usa una persona: resolver, fallar, pedir pista, practicar una
## apertura, pasar una leccion y entrar a los finales.

const RUTA: String = "user://prueba_aprender_pantallas.json"


func _antes() -> void:
	Guardado.borrar(RUTA)
	Progreso.reiniciar(RUTA)
	Ajustes.poner("velocidad", 0.0)


func _despues(pantalla: Node) -> void:
	if pantalla != null:
		pantalla.queue_free()
	Guardado.borrar(RUTA)
	Progreso.reiniciar(RUTA)
	Ajustes.poner("velocidad", 1.0)


func _un_momento(arbol: SceneTree, segundos: float = 0.12) -> void:
	await arbol.create_timer(segundos).timeout


## Espera a que el tablero quede listo para jugar (con tope): un tiempo fijo falla cuando la maquina va cargada.
func _hasta_interactivo(arbol: SceneTree, tablero: Tablero, limite: float = 3.0) -> void:
	var fin: int = Time.get_ticks_msec() + int(limite * 1000.0)
	while not tablero.interactivo and Time.get_ticks_msec() < fin:
		await arbol.process_frame


func test_portada_de_aprender(arbol: SceneTree) -> String:
	_antes()
	var portada: PantallaAprender = PantallaAprender.new()
	arbol.root.add_child(portada)
	var pedidas: Array[String] = []
	portada.abrir.connect(func(que: String) -> void: pedidas.append(que))
	var botones: Array[Node] = portada.find_children("*", "Button", true, false)
	# "Volver", el boton de la ruta y una tarjeta por cada forma de entrenar.
	if botones.size() != 8:
		_despues(portada)
		return "la portada debe tener la ruta, 6 tarjetas y el boton de volver (hay %d botones)" % botones.size()
	for boton: Node in botones.slice(2):
		(boton as Button).pressed.emit()
	_despues(portada)
	if pedidas != ["diario", "puzzles", "aperturas", "errores", "lecciones", "finales"]:
		return "cada tarjeta abre lo suyo: %s" % str(pedidas)
	return ""


func test_resolver_puzzle_en_pantalla(arbol: SceneTree) -> String:
	_antes()
	var pantalla: PantallaPuzzle = PantallaPuzzle.new()
	pantalla.modo = "puzzles"
	arbol.root.add_child(pantalla)
	await _un_momento(arbol)
	await _hasta_interactivo(arbol, pantalla.tablero)
	var motivo: String = ""
	if pantalla.sesion == null or not pantalla.tablero.interactivo:
		_despues(pantalla)
		return "al abrir hay un puzzle listo para jugar"
	if pantalla.tablero.posicion.fen() != pantalla.sesion.posicion.fen():
		motivo = "el tablero muestra la posicion tras la jugada del rival"
	var nivel: int = Progreso.numero("nivel")
	var vueltas: int = 0
	while motivo.is_empty() and not pantalla.sesion.resuelto and vueltas < 20:
		vueltas += 1
		await pantalla._al_elegir(pantalla.sesion.esperada())
		await _un_momento(arbol, 0.05)
	if motivo.is_empty() and (not pantalla.sesion.resuelto or Progreso.numero("resueltos") != 1 or Progreso.numero("nivel") <= nivel):
		motivo = "resolver a la primera cuenta y sube el nivel"
	if motivo.is_empty() and (pantalla._boton_porque.disabled or pantalla.tablero.interactivo):
		motivo = "al resolver se puede preguntar por que y el tablero queda quieto"
	if motivo.is_empty():
		pantalla._por_que()
		if pantalla._explicacion.text.is_empty():
			motivo = "el por que debe decir algo"
	# Segundo puzzle: fallar primero baja el nivel aunque despues se resuelva.
	if motivo.is_empty():
		pantalla.siguiente()
		await _un_momento(arbol)
		var antes: int = Progreso.numero("nivel")
		var mala: int = 0
		for j: int in pantalla.sesion.posicion.legales():
			var prueba: Posicion = pantalla.sesion.posicion.copia()
			prueba.hacer(j)
			if j != pantalla.sesion.esperada() and not prueba.legales().is_empty():
				mala = j
				break
		await pantalla._al_elegir(mala)
		if Progreso.numero("nivel") >= antes or Progreso.numero("fallados") != 1 or Progreso.numero("seguidos") != 0:
			motivo = "fallar baja el nivel y corta la cuenta de aciertos"
		elif pantalla.tablero.posicion.fen() != pantalla.sesion.posicion.fen():
			motivo = "tras fallar el tablero vuelve a la posicion del puzzle"
		else:
			pantalla._pista()
			if pantalla.tablero.marcas.size() != 1:
				motivo = "la pista marca de donde sale la pieza"
			pantalla._solucion()
			await _un_momento(arbol, 0.6)
			if motivo.is_empty() and (not pantalla.sesion.resuelto or Progreso.numero("resueltos") != 1):
				motivo = "ver la solucion termina el puzzle sin contarlo como resuelto"
	_despues(pantalla)
	return motivo


func test_puzzle_del_dia_cuenta_una_vez(arbol: SceneTree) -> String:
	_antes()
	var motivo: String = ""
	for vez: int in 2:
		var pantalla: PantallaPuzzle = PantallaPuzzle.new()
		pantalla.modo = "diario"
		arbol.root.add_child(pantalla)
		await _un_momento(arbol)
		var vueltas: int = 0
		while pantalla.sesion != null and not pantalla.sesion.resuelto and vueltas < 20:
			vueltas += 1
			await pantalla._al_elegir(pantalla.sesion.esperada())
			await _un_momento(arbol, 0.05)
		pantalla.queue_free()
		if Progreso.numero("diarios") != 1 or not Progreso.diario_hecho(Repaso.hoy()):
			motivo = "el puzzle del dia cuenta una sola vez (vuelta %d: %d)" % [vez + 1, Progreso.numero("diarios")]
	if motivo.is_empty() and not Logros.ganado("diario_1"):
		motivo = "resolver el puzzle del dia da su logro"
	_despues(null)
	return motivo


func test_refutacion_del_intento_restaura_el_puzzle(arbol: SceneTree) -> String:
	var motor: MotorUci = MotorUci.new()
	if not motor.iniciar(Motores.stockfish()):
		return "no inició Stockfish"
	_antes()
	var pantalla: PantallaPuzzle = PantallaPuzzle.new()
	pantalla.modo = "diario"
	pantalla.motor = motor
	arbol.root.add_child(pantalla)
	await _hasta_interactivo(arbol, pantalla.tablero)
	var fen: String = pantalla.sesion.posicion.fen()
	var mala: int = Posicion.JUGADA_NULA
	for j: int in pantalla.sesion.posicion.legales():
		var q: Posicion = pantalla.sesion.posicion.copia()
		q.hacer(j)
		if j != pantalla.sesion.esperada() and not q.legales().is_empty():
			mala = j
			break
	var motivo: String = ""
	if not pantalla.tablero.interactivo or mala == Posicion.JUGADA_NULA:
		motivo = "el puzzle debe permitir un intento natural"
	else:
		# Si aún queda una respuesta UCI anterior, no puede sustituir la refutación nueva.
		motor.buscar(Posicion.inicial().fen(), PackedStringArray(), "infinite")
		motor.detener()
		await pantalla._al_elegir(mala)
		pantalla._boton_variante.pressed.emit()
		await _hasta_interactivo(arbol, pantalla.tablero, 8.0)
		if pantalla._explicacion.text.is_empty() or pantalla._explicacion.text == tr("PZ_VARIANTE_NO_DISPONIBLE"):
			motivo = "el intento debe mostrar la respuesta comprobada del rival"
		elif not pantalla.tablero.interactivo or pantalla.tablero.posicion.fen() != fen or pantalla.sesion.resuelto:
			motivo = "la demostración debe devolver el puzzle activo a su posición"
	_despues(pantalla)
	await arbol.process_frame
	motor.cerrar()
	return motivo


func test_tus_errores_en_pantalla(arbol: SceneTree) -> String:
	_antes()
	var vacia: PantallaPuzzle = PantallaPuzzle.new()
	vacia.modo = "errores"
	arbol.root.add_child(vacia)
	await _un_momento(arbol)
	var motivo: String = "" if vacia.sesion == null and vacia._boton_siguiente.disabled else "sin errores la pantalla lo dice y no ofrece nada"
	vacia.queue_free()
	Progreso.agregar_error({"fen": "4k3/8/2p5/8/8/8/8/3QK3 w - - 0 1", "mejor": "d1d4", "jugada": "d1d5",
		"linea": [], "refutacion": ["c6d5"], "eval_mala": {"cp": -900}, "eval_buena": {"cp": 900}}, Repaso.hoy())
	var pantalla: PantallaPuzzle = PantallaPuzzle.new()
	pantalla.modo = "errores"
	arbol.root.add_child(pantalla)
	await _un_momento(arbol)
	if motivo.is_empty() and (pantalla.sesion == null or not pantalla._estado.text.contains("d5")):
		motivo = "el ejercicio recuerda lo que se jugo en la partida"
	if motivo.is_empty():
		await pantalla._al_elegir(pantalla.sesion.esperada())
		if Progreso.numero("corregidos") != 1 or not Progreso.errores_de_hoy(Repaso.hoy()).is_empty():
			motivo = "corregir el error lo saca de la lista de hoy"
		pantalla._por_que()
		if motivo.is_empty() and not pantalla._explicacion.text.contains("cxd5"):
			motivo = "el por que del error nombra la respuesta del rival: " + pantalla._explicacion.text
	_despues(pantalla)
	return motivo


func test_practicar_una_apertura(arbol: SceneTree) -> String:
	_antes()
	var pantalla: PantallaAperturas = PantallaAperturas.new()
	arbol.root.add_child(pantalla)
	var motivo: String = ""
	if pantalla._lista.item_count != AperturasIdeas.LISTA.size() or pantalla._idea.text.is_empty():
		motivo = "la lista trae todas las aperturas y muestra la idea de la primera"
	pantalla._filtrar("sicil")
	if motivo.is_empty() and (pantalla._lista.item_count < 5 or pantalla._lista.item_count > 20):
		motivo = "el buscador filtra por nombre (%d)" % pantalla._lista.item_count
	pantalla._filtrar("")
	# La Siciliana se practica con negras: las blancas juegan solas y el jugador contesta.
	pantalla.mostrar(AperturasIdeas.por_clave("siciliana"))
	pantalla.practicar_linea()
	await _un_momento(arbol)
	await _hasta_interactivo(arbol, pantalla.tablero)
	if motivo.is_empty() and (not pantalla.tablero.interactivo or pantalla._paso != 1 or pantalla.tablero.orientacion != 1):
		motivo = "al practicar con negras, las blancas abren y el tablero se ve desde las negras"
	if motivo.is_empty():
		await pantalla._al_elegir(Notacion.de_san(pantalla._posicion, "e5"))
		if pantalla._fallos != 1 or pantalla.tablero.marcas.is_empty() or pantalla._paso != 1:
			motivo = "una jugada que no es de la linea cuenta como fallo y marca la casilla"
		await pantalla._al_elegir(Notacion.de_san(pantalla._posicion, "c5"))
		await _un_momento(arbol)
		var carta: Dictionary = Progreso.carta("ap:siciliana")
		if motivo.is_empty() and (pantalla._practicando or carta.is_empty() or int(carta["n"]) != 0):
			motivo = "terminar con fallos deja la carta para manana"
	# Sin fallos: la carta se da por aprendida y hay logro.
	if motivo.is_empty():
		pantalla.mostrar(AperturasIdeas.por_clave("italiana"))
		pantalla.practicar_linea()
		await _un_momento(arbol)
		var vueltas: int = 0
		while pantalla._practicando and vueltas < 20:
			vueltas += 1
			await pantalla._al_elegir(pantalla._jugadas[pantalla._paso])
			await _un_momento(arbol)
		if int(Progreso.carta("ap:italiana").get("n", 0)) != 1 or not Logros.ganado("apertura_1"):
			motivo = "completar la linea de memoria la aprende y da el logro"
		elif Progreso.vencidas("ap:", Repaso.hoy()).size() != 0 or Progreso.vencidas("ap:", Repaso.hoy() + 1).size() != 2:
			motivo = "las dos lineas practicadas tocan manana"
	_despues(pantalla)
	return motivo


func test_pasar_una_leccion(arbol: SceneTree) -> String:
	_antes()
	var pantalla: PantallaLecciones = PantallaLecciones.new()
	arbol.root.add_child(pantalla)
	var motivo: String = ""
	for leccion: Dictionary in Lecciones.LISTA:
		pantalla.abrir(leccion)
		var pasos: Array = leccion["pasos"]
		for i: int in pasos.size():
			if pantalla._texto.text.is_empty() or pantalla._texto.text.begins_with("LEC_"):
				motivo = "falta el texto del paso %d de %s" % [i + 1, str(leccion["clave"])]
			var validas: PackedInt32Array = Lecciones.jugadas_de(pasos[i])
			if not validas.is_empty():
				if not pantalla._boton_siguiente.disabled:
					motivo = "no se puede seguir sin hacer la jugada (%s)" % str(leccion["clave"])
				await pantalla._al_elegir(validas[0])
			if pantalla._boton_siguiente.disabled:
				motivo = "tras la jugada buena se puede seguir (%s paso %d)" % [str(leccion["clave"]), i + 1]
			pantalla._siguiente()
		if not Progreso.marcado("lecciones", str(leccion["clave"])):
			motivo = "la leccion %s debe quedar hecha" % str(leccion["clave"])
		if not motivo.is_empty():
			break
	if motivo.is_empty() and (not Logros.ganado("lecciones_todas") or Progreso.racha_viva(Repaso.hoy()) != 1):
		motivo = "terminar todas da el logro y cuenta para la racha"
	_despues(pantalla)
	return motivo


func test_finales_sin_motor_y_con_motor(arbol: SceneTree) -> String:
	_antes()
	var sin_motor: PantallaFinales = PantallaFinales.new()
	arbol.root.add_child(sin_motor)
	var motivo: String = ""
	if sin_motor.tablero.interactivo or sin_motor._lista.item_count != Finales.LISTA.size():
		motivo = "sin motor se ve la lista pero no se puede jugar"
	sin_motor.queue_free()
	var ruta: String = ProjectSettings.globalize_path("res://motores/stockfish/bin/stockfish.exe")
	if not motivo.is_empty() or not FileAccess.file_exists(ruta):
		_despues(null)
		return motivo
	var motor: MotorUci = MotorUci.new()
	if not motor.iniciar(ruta):
		_despues(null)
		return "no arranco el motor"
	var pantalla: PantallaFinales = PantallaFinales.new()
	pantalla.motor = motor
	arbol.root.add_child(pantalla)
	# Mate con dos torres en escalera: el rival contesta y al final hay mate.
	pantalla.empezar(Finales.por_clave("dos_torres"))
	var jugadas: int = 0
	while motivo.is_empty() and not pantalla._acabado and jugadas < 30:
		jugadas += 1
		var mejor: int = _mejor_de_escalera(pantalla.partida.posicion)
		await pantalla._al_elegir(mejor)
		var espera: int = 0
		while pantalla._esperando and espera < 100:
			espera += 1
			await _un_momento(arbol, 0.05)
		await _un_momento(arbol, 0.05)
	if motivo.is_empty() and not Progreso.marcado("finales", "dos_torres"):
		motivo = "dar mate con las dos torres logra el final (jugadas: %d)" % jugadas
	# Si el motor contesta algo imposible o deja de contestar, el ejercicio se detiene con aviso y se puede reiniciar.
	if motivo.is_empty():
		pantalla.empezar(Finales.por_clave("dama"))
		pantalla._esperando = true
		pantalla._esperando_desde = Time.get_ticks_msec() - PantallaFinales.ESPERA_MAXIMA_MS - 1
		await _un_momento(arbol, 0.05)
		if pantalla._esperando or not pantalla._acabado or pantalla.tablero.interactivo:
			motivo = "si el motor no contesta, el final se detiene con aviso"
		pantalla.empezar(Finales.por_clave("dama"))
		if pantalla._acabado or not pantalla.tablero.interactivo:
			motivo = "tras el aviso se puede empezar de nuevo"
	pantalla.queue_free()
	await _un_momento(arbol)
	motor.cerrar()
	_despues(null)
	return motivo


## Busca mate en 1; si no hay, la jugada que deja al rey rival con menos casillas sin regalar nada.
func _mejor_de_escalera(p: Posicion) -> int:
	var mejor: int = 0
	var menos: int = 999
	for j: int in p.legales():
		var q: Posicion = p.copia()
		q.hacer(j)
		var respuestas: PackedInt32Array = q.legales()
		if respuestas.is_empty():
			if q.en_jaque(q.turno):
				return j
			continue
		var regala: bool = false
		for r: int in respuestas:
			if q.pieza(Posicion.hacia_de(r)) != 0:
				regala = true
		if regala:
			continue
		var nota: int = respuestas.size() * 10 - (5 if q.en_jaque(q.turno) else 0)
		if nota < menos:
			menos = nota
			mejor = j
	return mejor
