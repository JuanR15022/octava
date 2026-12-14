extends RefCounted
## La guia de inicio de punta a punta, como la vive el jugador la primera vez que abre el programa: presentacion,
## partida de ubicacion contra un rival de campana (con el motor de verdad), revision y ruta de aprendizaje. Se hace
## en 3D y en 2D, con raton y con mando, sobre un perfil que ya trae partidas y ajustes de antes (los guardados viejos
## no pueden hacer que la guia se salte ni perderse por ella).

const Continuar: GDScript = preload("res://tests/test_continuar.gd")

var _c: RefCounted = Continuar.new()
var _nivel_real: String = ""
var _progreso_real: String = ""


## Estas pruebas escriben y borran la partida a medias, partidas guardadas y el estado de la guia: solo corren con la
## carpeta de datos que tools/check.sh aparta para las pruebas (logs/appdata de este mismo proyecto), nunca con otra.
const SOLO_PRUEBAS: String = "esta prueba escribe y borra partidas y la guia: solo corre con el perfil de pruebas (bajo logs/)"


func _perfil_de_pruebas() -> bool:
	return Continuar.es_el_perfil_de_pruebas(OS.get_user_data_dir(), ProjectSettings.globalize_path("res://"))


func _esperar(arbol: SceneTree, condicion: Callable, milisegundos: int) -> bool:
	var inicio: int = Time.get_ticks_msec()
	while not condicion.call() and Time.get_ticks_msec() - inicio < milisegundos:
		await arbol.process_frame
	return condicion.call()


func _boton(raiz: Node, texto: String) -> Button:
	for hijo: Node in raiz.find_children("*", "Button", true, false):
		if (hijo as Button).text == texto and (hijo as Button).is_visible_in_tree():
			return hijo
	return null


## Lleva el foco hasta ese boton solo con la cruceta, como el jugador: sin tomar el foco a la fuerza. En cada paso
## va hacia donde queda el boton (primero por el eje en que mas falta; si por ahi no se avanza, por el otro). Desde
## el tablero, la cruceta mueve el cursor de casillas hasta salirse por el borde. "" si se llega.
func _ir_con_cruceta(arbol: SceneTree, boton: Button) -> String:
	var pasos: Array[String] = []
	for _i: int in 48:
		var foco: Control = arbol.root.gui_get_focus_owner()
		if foco == boton:
			return ""
		if foco == null:
			# Sin nada enfocado, el jugador mueve la cruceta y algo tiene que tomar el foco.
			for direccion: String in ["abajo", "derecha"]:
				_c.call("_pulsar", arbol, "mando", direccion)
				pasos.append("%s sin foco" % direccion)
				await arbol.process_frame
				if arbol.root.gui_get_focus_owner() != null:
					break
			if arbol.root.gui_get_focus_owner() == null:
				return "con mando no hay nada enfocado desde donde ir a «%s», ni lo toma la cruceta" % boton.text
			continue
		var falta: Vector2 = boton.get_global_rect().get_center() - foco.get_global_rect().get_center()
		var horizontal: String = "derecha" if falta.x > 0.0 else "izquierda"
		var vertical: String = "abajo" if falta.y > 0.0 else "arriba"
		var intentos: Array[String] = [horizontal, vertical]
		if absf(falta.x) < absf(falta.y):
			intentos = [vertical, horizontal]
		var avanzo: bool = false
		for direccion: String in intentos:
			# En el tablero el foco no cambia hasta salir por el borde: se insiste hasta nueve casillas.
			var veces: int = 9 if foco.get_parent() is Tablero else 1
			for _k: int in veces:
				_c.call("_pulsar", arbol, "mando", direccion)
				pasos.append("%s desde «%s»" % [direccion, foco.get("text") if foco is Button else foco.name])
				await arbol.process_frame
				if arbol.root.gui_get_focus_owner() != foco:
					avanzo = true
					break
			if avanzo:
				break
		if not avanzo:
			return "con la cruceta no se llega a «%s»: el foco se queda en %s (pasos: %s)" % [boton.text, foco.name, " ".join(pasos)]
	return "con la cruceta no se llega a «%s» en 48 pasos (%s)" % [boton.text, " ".join(pasos)]


## Pulsa un boton como lo haria el jugador: con un clic en su centro o, con mando, con el boton de aceptar cuando
## tiene el foco. "" si se pudo.
func _activar(arbol: SceneTree, raiz: Node, texto: String, manera: String, ya_enfocado: bool = false) -> String:
	var boton: Button = _boton(raiz, texto)
	if boton == null:
		return "no esta el boton «%s»" % texto
	if manera == "raton":
		var centro: Vector2 = boton.get_global_rect().get_center()
		_c.call("_raton", arbol, centro, true)
		_c.call("_raton", arbol, centro, false)
	else:
		if ya_enfocado and arbol.root.gui_get_focus_owner() != boton:
			return "con mando, «%s» debia tener el foco al abrir la pantalla" % texto
		# Un boton recien creado (una pregunta que acaba de abrirse) aun no tiene sitio: se espera a que se acomode.
		await _c.call("_cuadros", arbol, 3)
		var motivo: String = await _ir_con_cruceta(arbol, boton)
		if not motivo.is_empty():
			return motivo
		_c.call("_pulsar", arbol, "mando", "aceptar")
	await arbol.process_frame
	return ""


func _preparar(tres_d: bool) -> void:
	_c.call("_antes", tres_d)
	_nivel_real = MiNivel.ruta
	_progreso_real = Progreso.ruta
	for ruta: String in ["user://prueba_guia_nivel.json", "user://prueba_guia_progreso.json", GuiaInicio.RUTA, GuiaInicio.EN_CURSO]:
		Guardado.borrar(ruta)
	MiNivel.reiniciar("user://prueba_guia_nivel.json")
	Progreso.reiniciar("user://prueba_guia_progreso.json")
	# Un perfil con historia: ya sabe mover, tiene una partida a medias y otra guardada.
	Ajustes.poner("sabe_mover", true)
	Guardado.escribir_json(Guardado.EN_CURSO, JSON.parse_string(Continuar.GUARDADA_070))
	DirAccess.make_dir_recursive_absolute("user://partidas")
	var vieja: FileAccess = FileAccess.open("user://partidas/prueba_guia_vieja.pgn", FileAccess.WRITE)
	vieja.store_string("[Event \"OCTAVA\"]\n[Result \"1-0\"]\n\n1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7# 1-0\n")
	vieja.close()


func _recoger(arbol: SceneTree, principal: Node) -> void:
	if principal != null:
		principal.queue_free()
	await arbol.process_frame
	await arbol.process_frame
	for ruta: String in ["user://prueba_guia_nivel.json", "user://prueba_guia_progreso.json", GuiaInicio.RUTA, GuiaInicio.EN_CURSO,
			"user://partidas/prueba_guia_vieja.pgn"]:
		Guardado.borrar(ruta)
	MiNivel.reiniciar(_nivel_real)
	Progreso.reiniciar(_progreso_real)
	await _c.call("_despues", arbol, null)


func _recorrer(arbol: SceneTree, tres_d: bool, manera: String) -> String:
	## Deja que salga la pantalla de la prueba anterior antes de sembrar el guardado de esta.
	await _c.call("_cuadros", arbol, 1)
	_preparar(tres_d)
	var principal: Control = (load("res://src/principal.tscn") as PackedScene).instantiate()
	arbol.root.add_child(principal)
	await _c.call("_cuadros", arbol, 2)
	if principal.get("motor") == null:
		await _recoger(arbol, principal)
		# Sin motor no se recorre nada, y eso no es pasar: la prueba falla.
		return "falta Stockfish o no arranca (%s): la guia completa no se pudo recorrer" % Motores.stockfish()
	var motivo: String = await _pasos(arbol, principal, tres_d, manera)
	await _recoger(arbol, principal)
	return motivo


func _pasos(arbol: SceneTree, principal: Control, tres_d: bool, manera: String) -> String:
	var pantalla_actual: Callable = func() -> Node: return principal.get("_pantalla")
	# 1. La entrada se salta con cualquier tecla y, la primera vez, lo que sigue es la guia (aunque haya guardados).
	_c.call("_pulsar", arbol, "teclado", "aceptar")
	if not await _esperar(arbol, func() -> bool: return pantalla_actual.call() is PantallaGuia, 3000):
		return "con un perfil sin guia hecha (y con guardados viejos), lo primero debe ser la guia de inicio"
	await _c.call("_cuadros", arbol, 2)
	var motivo: String = await _activar(arbol, pantalla_actual.call(), principal.tr("GUIA_JUGAR"), manera, true)
	if not motivo.is_empty():
		return motivo
	# 2. La partida de ubicacion: clasificada, contra un rival de campana, en la vista elegida.
	if not await _esperar(arbol, func() -> bool: return pantalla_actual.call() is PantallaPartida, 3000):
		return "«Jugar la partida de ubicacion» no abrio la partida"
	var juego: PantallaPartida = pantalla_actual.call()
	await _c.call("_cuadros", arbol, 3)
	if not bool(juego.config.get("guia", false)) or not juego.clasificada() or Rivales.por_id(str(juego.config.get("rival", ""))).is_empty():
		return "la partida de la guia debe ser clasificada y contra un rival de campana"
	if Tablero3D.es_3d(juego.tablero) != tres_d:
		return "la partida de la guia no abrio en la vista elegida"
	if not juego.hay_bot():
		return "la partida de la guia se quedo sin rival (el motor no arranco)"
	if not await _esperar(arbol, func() -> bool:
			return juego.tablero.mueve_humano[juego.partida.turno()] and not juego.tablero.ocupado_del_todo(), 60000):
		return "el rival no hizo su primera jugada"
	await _c.call("_cuadros", arbol, 3)
	motivo = _c.call("_se_ve_bien", juego.tablero)
	if not motivo.is_empty():
		return "partida guiada: " + motivo
	var antes: int = juego.partida.jugadas.size()
	motivo = await _c.call("_mover", arbol, juego, "clics" if manera == "raton" else "mando")
	if not motivo.is_empty():
		return "partida guiada: " + motivo
	if not await _esperar(arbol, func() -> bool: return juego.partida.jugadas.size() >= antes + 2, 60000):
		return "el rival no contesto a la jugada del jugador"
	if not await _esperar(arbol, func() -> bool: return not juego.tablero.ocupado_del_todo(), 5000):
		return "el tablero se quedo ocupado tras la jugada del rival"
	# 3. Se rinde (con su confirmacion) y la guia pasa sola a la revision.
	motivo = await _activar(arbol, juego, principal.tr("RENDIRSE"), manera)
	if motivo.is_empty():
		motivo = await _activar(arbol, juego, principal.tr("SI_RENDIRME"), manera)
	if not motivo.is_empty():
		return motivo
	if not await _esperar(arbol, func() -> bool: return pantalla_actual.call() is PantallaRevision, 5000):
		return "al terminar la partida guiada debe abrirse su revision"
	var revision: PantallaRevision = pantalla_actual.call()
	if not await _esperar(arbol, func() -> bool: return not revision._informe.is_empty(), 120000):
		return "la revision de la partida guiada no termino de analizar"
	await _c.call("_cuadros", arbol, 3)
	if Tablero3D.es_3d(revision.tablero) != tres_d:
		return "la revision de la guia no abrio en la vista elegida"
	motivo = _c.call("_se_ve_bien", revision.tablero)
	if not motivo.is_empty():
		return "revision guiada: " + motivo
	# 4. De la revision al resumen con la ruta, y de ahi al primer paso.
	motivo = await _activar(arbol, revision, principal.tr("GUIA_RESUMEN"), manera)
	if not motivo.is_empty():
		return motivo
	if not await _esperar(arbol, func() -> bool: return pantalla_actual.call() is PantallaGuia, 3000):
		return "tras la revision debe salir el resumen con la ruta"
	await _c.call("_cuadros", arbol, 2)
	motivo = await _activar(arbol, pantalla_actual.call(), principal.tr("GUIA_PRACTICAR"), manera, true)
	if not motivo.is_empty():
		return motivo
	if not await _esperar(arbol, func() -> bool: return pantalla_actual.call() is PantallaEstudio, 3000):
		return "«Empezar el primer paso» debe abrir el primer ejercicio de la ruta"
	# 5. Hecha, no vuelve a salir sola; y lo que habia de antes sigue ahi.
	var guia: GuiaInicio = GuiaInicio.new()
	if guia.etapa() != "hecho" or guia.mostrar_al_abrir():
		return "terminada la guia, no debe volver a salir al abrir"
	if guia.partida() == null:
		return "la guia debe conservar la partida de ubicacion"
	var en_curso: Variant = Guardado.leer_json(Guardado.EN_CURSO, null)
	if not (en_curso is Dictionary) or ((en_curso as Dictionary).get("ucis", []) as Array).size() != 12:
		return "la partida a medias de antes de la guia se perdio"
	if not FileAccess.file_exists("user://partidas/prueba_guia_vieja.pgn"):
		return "las partidas guardadas de antes de la guia se perdieron"
	return ""


func test_guia_completa_en_3d_con_raton(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	return await _recorrer(arbol, true, "raton")


func test_guia_completa_en_2d_con_mando(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	return await _recorrer(arbol, false, "mando")


func test_guia_completa_en_3d_con_mando(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	return await _recorrer(arbol, true, "mando")


func test_guia_completa_en_2d_con_raton(arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	return await _recorrer(arbol, false, "raton")


## La guia sale la primera vez aunque el perfil tenga historia; saltada o terminada, no vuelve sola; y desde Ajustes
## («Volver a ver la guia de inicio») se puede abrir otra vez.
func test_la_guia_sale_la_primera_vez_y_solo_esa(_arbol: SceneTree) -> String:
	if not _perfil_de_pruebas():
		return SOLO_PRUEBAS
	var ruta: String = "user://prueba_guia_primera_%d.json" % Time.get_ticks_usec()
	var sabe: bool = bool(Ajustes.leer("sabe_mover"))
	Ajustes.poner("sabe_mover", true)
	var motivo: String = ""
	var nueva: GuiaInicio = GuiaInicio.new(ruta)
	if not nueva.mostrar_al_abrir():
		motivo = "sin archivo de guia, debe salir aunque el jugador ya sepa mover"
	nueva.comenzar()
	if motivo.is_empty() and not GuiaInicio.new(ruta).mostrar_al_abrir():
		motivo = "una guia empezada y sin terminar debe seguir al volver a abrir"
	nueva.saltar()
	if motivo.is_empty() and GuiaInicio.new(ruta).mostrar_al_abrir():
		motivo = "una guia saltada no vuelve a salir sola"
	# Desde Ajustes: vuelve a empezar.
	var otra: GuiaInicio = GuiaInicio.new(ruta)
	otra.pasar("hecho")
	otra.comenzar()
	if motivo.is_empty() and (not otra.activa() or otra.etapa() != "presentacion"):
		motivo = "«Volver a ver la guia de inicio» debe abrirla desde la presentacion"
	# El perfil de Juan queda marcado asi para su proxima apertura.
	Guardado.escribir_json(ruta, {"activa": true, "etapa": "presentacion"})
	if motivo.is_empty() and not GuiaInicio.new(ruta).mostrar_al_abrir():
		motivo = "un perfil marcado con la guia activa debe mostrarla al abrir"
	Guardado.borrar(ruta)
	Ajustes.poner("sabe_mover", sabe)
	return motivo
