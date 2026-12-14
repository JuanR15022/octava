class_name PantallaPuzzle
extends PantallaEstudio
## Resolver puzzles. Tres modos con la misma pantalla: "puzzles" (a tu nivel, por tema), "diario" (el del dia)
## y "errores" (las jugadas que fallaste en tus partidas). El primer intento es el que cuenta para el nivel.

var modo: String = "puzzles"
## Tema con el que se abre (la ruta de aprendizaje manda aqui a practicar uno en concreto).
var tema_inicial: String = ""
var ubicacion_guiada: bool = false
var sesion: SesionPuzzle
var motor: MotorUci
var _azar: RandomNumberGenerator = RandomNumberGenerator.new()
var _tema: String = ""
var _hoy: int = 0
var _anotado: bool = false
var _cambio: int = 0
var _ultima: int = 0
var _error: Dictionary = {}
var _enunciado: Label
var _estado: Label
var _datos: Label
var _explicacion: Label
var _boton_pista: Button
var _boton_solucion: Button
var _boton_siguiente: Button
var _boton_porque: Button
var _boton_variante: Button
var _intento: Dictionary = {}
var _consulta: Dictionary = {}
var _respuesta: Dictionary = {}


func _ready() -> void:
	_hoy = Repaso.hoy()
	_azar.randomize()
	var titulo: String = tr("APR_DIARIO_T") if modo == "diario" else (tr("APR_ERRORES_T") if modo == "errores" else tr("APR_PUZZLES_T"))
	armar(tr("GUIA_PUZZLES") if ubicacion_guiada else titulo)
	if ubicacion_guiada:
		_boton_volver.text = tr("GUIA_VOLVER_PARTIDA")
		var nota: Label = parrafo()
		nota.text = tr("GUIA_PUZZLES_NOTA")
		_columna.add_child(nota)
	elif modo == "puzzles":
		var temas: OptionButton = OptionButton.new()
		for tema: String in Puzzles.TEMAS:
			temas.add_item(TranslationServer.translate(Puzzles.clave_de_tema(tema)))
		if Puzzles.TEMAS.has(tema_inicial):
			_tema = tema_inicial
			temas.select(Puzzles.TEMAS.find(tema_inicial))
		temas.item_selected.connect(func(i: int) -> void:
			_tema = Puzzles.TEMAS[i]
			siguiente())
		_columna.add_child(Estilo.fila(tr("PZ_TEMA"), temas, 280))
	_enunciado = parrafo(22)
	_enunciado.add_theme_font_override("font", Estilo.serif())
	_columna.add_child(_enunciado)
	_estado = parrafo(20)
	_estado.custom_minimum_size.y = 30
	_columna.add_child(_estado)
	_datos = parrafo(17, Estilo.TEXTO_SUAVE)
	_columna.add_child(_datos)
	_explicacion = parrafo(18)
	_explicacion.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columna.add_child(_explicacion)
	var ayudas: HBoxContainer = HBoxContainer.new()
	ayudas.add_theme_constant_override("separation", 10)
	_columna.add_child(ayudas)
	_boton_pista = Estilo.boton(tr("PZ_PISTA"), _pista)
	_boton_solucion = Estilo.boton(tr("PZ_SOLUCION"), _solucion)
	_boton_porque = Estilo.boton(tr("PZ_POR_QUE"), _por_que)
	for boton: Button in [_boton_pista, _boton_solucion, _boton_porque]:
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ayudas.add_child(boton)
	_boton_variante = Estilo.boton(tr("PZ_OTRA_RESPUESTA"), _consultar_variante)
	_columna.add_child(_boton_variante)
	if motor != null:
		motor.info.connect(_al_info_variante)
		motor.mejor_jugada.connect(_al_finalizar_variante)
		motor.caido.connect(_al_caer_motor)
	_boton_siguiente = Estilo.boton_principal(tr("PZ_SIGUIENTE"), siguiente)
	_boton_siguiente.visible = modo != "diario"
	_columna.add_child(_boton_siguiente)
	tablero.jugada_elegida.connect(_al_elegir)
	siguiente()
	if modo == "diario" and Progreso.diario_hecho(_hoy):
		# Se puede volver a mirar, pero ya no cuenta otra vez.
		_anotado = true
		decir(_estado, tr("PZ_DIARIO_YA"), Estilo.TEXTO_SUAVE)


func _process(_delta: float) -> void:
	if motor != null and not _consulta.is_empty():
		motor.procesar()
		if not motor.vivo():
			_al_caer_motor()
		elif not _consulta.is_empty():
			if Time.get_ticks_msec() >= int(_consulta["limite"]):
				motor.detener()
				_al_caer_motor()
			elif not bool(_consulta["enviada"]) and not motor.ocupado:
				_iniciar_busqueda()


func _exit_tree() -> void:
	if motor != null and not _consulta.is_empty():
		motor.detener()
	Voz.callar()


## Carga el ejercicio que toca segun el modo.
func siguiente() -> void:
	if ubicacion_guiada and Progreso.numero("resueltos") + Progreso.numero("fallados") >= 10:
		salir.emit()
		return
	var puzzle: Dictionary = {}
	_error = {}
	match modo:
		"diario":
			puzzle = Puzzles.del_dia(_hoy)
		"errores":
			var pendientes: Array[Dictionary] = Progreso.errores_de_hoy(_hoy)
			if not pendientes.is_empty():
				_error = pendientes[0]
				puzzle = Errores.puzzle_de(_error)
		_:
			puzzle = Puzzles.elegir(Progreso.numero("nivel"), _tema, Progreso.datos()["hechos"], _azar)
	cargar(puzzle)


func cargar(puzzle: Dictionary) -> void:
	_ficha += 1
	if motor != null and not _consulta.is_empty():
		motor.detener()
	_consulta = {}
	_intento = {}
	_boton_variante.hide()
	var ficha: int = _ficha
	_anotado = false
	_cambio = 0
	_ultima = 0
	tablero.desmarcar()
	_explicacion.text = ""
	_estado.text = ""
	sesion = SesionPuzzle.nueva(puzzle) if not puzzle.is_empty() else null
	_boton_porque.disabled = true
	_boton_pista.disabled = sesion == null
	_boton_solucion.disabled = sesion == null
	if sesion == null:
		tablero.interactivo = false
		tablero.poner(Posicion.inicial())
		decir(_enunciado, tr("PZ_SIN_ERRORES") if modo == "errores" else tr("PZ_SIN_DATOS"), Estilo.TEXTO_SUAVE)
		_boton_siguiente.disabled = true
		_refrescar()
		return
	_boton_siguiente.disabled = false
	var color_jugador: int = sesion.color if sesion.previa == 0 else 1 - sesion.color
	tablero.orientacion = color_jugador
	tablero.mueve_humano = [color_jugador == 0, color_jugador == 1]
	tablero.interactivo = false
	tablero.poner(sesion.posicion_de_partida())
	decir(_enunciado, tr("PZ_MUEVEN_BLANCAS") if color_jugador == 0 else tr("PZ_MUEVEN_NEGRAS"))
	if modo == "errores":
		var p: Posicion = sesion.posicion_de_partida()
		var jugada: int = Notacion.de_uci(p, str(_error.get("jugada", "")))
		if jugada != Posicion.JUGADA_NULA:
			decir(_estado, tr("PZ_ERROR_JUGASTE") % Notacion.san(p, jugada, letras()), Estilo.TEXTO_SUAVE)
	_refrescar()
	if sesion.previa != 0:
		await esperar(0.45)
		if ficha != _ficha:
			return
		sesion.abrir()
		_ultima = sesion.previa
		await tablero.animar(sesion.previa)
		if ficha != _ficha:
			return
	tablero.interactivo = true


func _refrescar() -> void:
	var lineas: PackedStringArray = PackedStringArray()
	if modo == "puzzles":
		var nivel: String = tr("PZ_TU_NIVEL") % Progreso.numero("nivel")
		if _cambio != 0:
			nivel += "  (%+d)" % _cambio
		lineas.append(nivel)
	if ubicacion_guiada:
		lineas.append(tr("GUIA_PUZZLES_CUENTA") % mini(10, Progreso.numero("resueltos") + Progreso.numero("fallados")))
	lineas.append(tr("PZ_SEGUIDOS") % Progreso.numero("seguidos"))
	if sesion != null and sesion.resuelto and int(sesion.puzzle.get("nivel", 0)) > 0:
		lineas.append(tr("PZ_NIVEL_PUZZLE") % int(sesion.puzzle["nivel"]))
		var nombres: PackedStringArray = PackedStringArray()
		for tema: String in sesion.puzzle.get("temas", PackedStringArray()):
			if Puzzles.TEMAS.has(tema):
				nombres.append(TranslationServer.translate(Puzzles.clave_de_tema(tema)))
		if not nombres.is_empty():
			lineas.append(tr("PZ_TEMAS_DE") % ", ".join(nombres))
	_datos.text = "\n".join(lineas)


## Anota el resultado una sola vez por ejercicio: lo que cuenta es el primer intento.
func _anotar(acierto: bool) -> void:
	if _anotado or sesion == null:
		return
	_anotado = true
	match modo:
		"puzzles":
			_cambio = Progreso.anotar_puzzle(str(sesion.puzzle["id"]), int(sesion.puzzle["nivel"]), acierto, _hoy)
		"diario":
			Progreso.anotar_puzzle(str(sesion.puzzle["id"]), int(sesion.puzzle["nivel"]), acierto, _hoy, false)
		"errores":
			Progreso.anotar_error(str(_error.get("fen", "")), acierto, _hoy)
	var temas_del_puzzle: Variant = sesion.puzzle.get("temas")
	if modo != "errores" and (temas_del_puzzle is Array or temas_del_puzzle is PackedStringArray):
		Progreso.anotar_temas(Array(temas_del_puzzle), acierto)
	Progreso.guardar()
	_refrescar()


func _al_elegir(j: int) -> void:
	if sesion == null or sesion.resuelto:
		return
	var ficha: int = _ficha
	var resultado: SesionPuzzle.Intento = sesion.intentar(j)
	if resultado == SesionPuzzle.Intento.MAL:
		Sonido.tocar("fallo")
		decir(_estado, tr("PZ_MAL"), Estilo.ROJO)
		tablero.poner(sesion.posicion, _ultima)
		if sesion.posicion.es_legal(j):
			_intento = {"p": sesion.posicion.copia(), "j": j}
			_mostrar_boton_variante(true)
		_anotar(false)
		return
	tablero.desmarcar()
	tablero.interactivo = false
	_ultima = j
	await tablero.animar(j)
	if ficha != _ficha:
		return
	if resultado == SesionPuzzle.Intento.RESUELTO:
		_terminar()
		return
	decir(_estado, tr("PZ_BIEN"), Estilo.VERDE)
	await esperar(0.3)
	if ficha != _ficha:
		return
	var respuesta: int = sesion.responder()
	if respuesta != Posicion.JUGADA_NULA:
		_ultima = respuesta
		await tablero.animar(respuesta)
		if ficha != _ficha:
			return
	if sesion.resuelto:
		_terminar()
	else:
		tablero.interactivo = true


func _terminar() -> void:
	tablero.interactivo = false
	tablero.desmarcar()
	var limpio: bool = sesion.limpio()
	var ya_contado: bool = _anotado and modo == "diario" and Progreso.diario_hecho(_hoy)
	_anotar(limpio)
	if modo == "diario" and not ya_contado:
		Progreso.anotar_diario(_hoy)
	Sonido.tocar("acierto")
	decir(_estado, tr("PZ_RESUELTO") if limpio else tr("PZ_RESUELTO_CON_AYUDA"), Estilo.VERDE if limpio else Estilo.ORO)
	_boton_pista.disabled = true
	_boton_solucion.disabled = true
	_boton_porque.disabled = false
	_mostrar_boton_variante(not _intento.is_empty())
	_mostrar_solucion(false)
	_refrescar()
	cerrar_ejercicio()
	if _boton_siguiente.visible:
		Estilo.enfocar(_boton_siguiente)


## Primera pista: de donde sale la pieza. Segunda: a donde va.
func _pista() -> void:
	if sesion == null or sesion.resuelto or not tablero.interactivo:
		return
	var j: int = sesion.esperada()
	if j == Posicion.JUGADA_NULA:
		return
	sesion.pistas += 1
	_anotar(false)
	tablero.marcar([Posicion.desde_de(j)] if sesion.pistas == 1 else [Posicion.desde_de(j), tablero._hacia_visible(j)])


func _solucion() -> void:
	if sesion == null or sesion.resuelto or not tablero.interactivo:
		return
	var ficha: int = _ficha
	sesion.pistas += 1
	_anotar(false)
	tablero.interactivo = false
	tablero.desmarcar()
	while not sesion.resuelto:
		var j: int = sesion.esperada()
		if j == Posicion.JUGADA_NULA or sesion.intentar(j) == SesionPuzzle.Intento.MAL:
			break
		_ultima = j
		await tablero.animar(j)
		if ficha != _ficha:
			return
		await esperar(0.35)
		if ficha != _ficha:
			return
		var respuesta: int = sesion.responder()
		if respuesta != Posicion.JUGADA_NULA:
			_ultima = respuesta
			await tablero.animar(respuesta)
			if ficha != _ficha:
				return
			await esperar(0.35)
			if ficha != _ficha:
				return
	_terminar()


## La explicacion sale de hechos: la posicion, la jugada clave y la linea de la solucion.
func _por_que() -> void:
	_mostrar_solucion(true)


func _mostrar_solucion(con_voz: bool) -> void:
	if sesion == null:
		return
	var texto: String = ""
	if modo == "errores":
		texto = Errores.explicar(_error, letras())
	else:
		var p: Posicion = sesion.posicion_de_partida()
		var ucis: PackedStringArray = sesion.puzzle["ucis"]
		var indice: int = 0
		if sesion.previa != 0:
			p.hacer(sesion.previa)
			indice = 1
		texto = PorQue.explicar_buena(PorQue.hechos(p, Notacion.de_uci(p, ucis[indice]), ucis.slice(indice + 1), {"completa": true}, letras()))
	_explicacion.text = texto
	if con_voz:
		Hablar.decir("por_que", texto, "entrenador")


func _mostrar_boton_variante(es_intento: bool) -> void:
	_boton_variante.text = tr("PZ_REVISAR_INTENTO" if es_intento else "PZ_OTRA_RESPUESTA")
	_boton_variante.visible = motor != null and motor.vivo()
	_boton_variante.disabled = false


func _consultar_variante() -> void:
	if sesion == null or motor == null or not motor.vivo() or not _consulta.is_empty():
		return
	if not sesion.resuelto and not tablero.interactivo:
		return
	var p: Posicion
	var j: int
	var respuesta_original: int = Posicion.JUGADA_NULA
	if _intento.is_empty():
		p = sesion.posicion_de_partida()
		var ucis: PackedStringArray = sesion.puzzle["ucis"]
		var indice: int = 0
		if sesion.previa != 0:
			p.hacer(sesion.previa)
			indice = 1
		if indice >= ucis.size():
			return
		j = Notacion.de_uci(p, ucis[indice])
		if p.es_legal(j) and indice + 1 < ucis.size():
			var q: Posicion = p.copia()
			q.hacer(j)
			respuesta_original = Notacion.de_uci(q, ucis[indice + 1])
	else:
		p = _intento["p"]
		j = int(_intento["j"])
	if not p.es_legal(j):
		return
	var siguiente: Posicion = p.copia()
	siguiente.hacer(j)
	var respuestas: PackedStringArray = []
	for opcion: int in siguiente.legales():
		if opcion != respuesta_original:
			respuestas.append(Notacion.uci(siguiente, opcion))
	if respuestas.is_empty():
		_explicacion.text = tr("PZ_SIN_OTRA_RESPUESTA")
		return
	_consulta = {"p": p, "j": j, "intento": not _intento.is_empty(), "ficha": _ficha,
		"restringida": respuesta_original != Posicion.JUGADA_NULA, "fen": siguiente.fen(),
		"ajedrez960": siguiente.ajedrez960, "respuestas": respuestas, "enviada": false,
		"limite": Time.get_ticks_msec() + 9000}
	_respuesta = {}
	_boton_variante.disabled = true
	tablero.interactivo = false


func _iniciar_busqueda() -> void:
	# Se drena el bestmove de la pantalla anterior antes de enviar opciones de esta búsqueda.
	_consulta["enviada"] = true
	motor.opcion("UCI_LimitStrength", false)
	motor.opcion("UCI_Chess960", bool(_consulta["ajedrez960"]))
	motor.opcion("MultiPV", 1)
	motor.buscar(str(_consulta["fen"]), PackedStringArray(),
		"nodes 24000 searchmoves " + " ".join(_consulta["respuestas"]))


func _al_info_variante(datos: Dictionary) -> void:
	if bool(_consulta.get("enviada", false)) and str(datos.get("cota", "")).is_empty():
		_respuesta = datos


func _al_finalizar_variante(uci: String) -> void:
	if not bool(_consulta.get("enviada", false)):
		return
	var consulta: Dictionary = _consulta
	_consulta = {}
	var p: Posicion = consulta["p"]
	var jugada: int = int(consulta["j"])
	var pv: PackedStringArray = _respuesta.get("pv", PackedStringArray([uci]))
	if pv.is_empty() or pv[0] != uci:
		pv = PackedStringArray([uci])
		_respuesta = {}
	pv = pv.slice(0, 3)
	var evaluacion: Dictionary = {}
	if _respuesta.has("mate") and not bool(consulta["restringida"]):
		var mate: int = int(_respuesta["mate"])
		evaluacion["mate"] = 1 - mate if mate < 0 else -mate
	var h: Dictionary = PorQue.hechos(p, jugada, pv, evaluacion, letras())
	var es_intento: bool = bool(consulta["intento"])
	if str(h["respuesta"]).is_empty():
		_explicacion.text = tr("PZ_VARIANTE_NO_DISPONIBLE")
		tablero.interactivo = not sesion.resuelto
		_boton_variante.disabled = false
		return
	var texto: String = PorQue.explicar_mala(h, {}) if es_intento else PorQue.explicar_buena(h)
	if not es_intento:
		texto = tr("PZ_RIVAL_PUEDE") % str(h["respuesta"]) + " " + texto
	if not PorQue.validar(texto, h):
		texto = tr("PZ_RIVAL_PUEDE") % str(h["respuesta"])
	_explicacion.text = texto
	Hablar.decir("por_que", texto, "entrenador")
	var muestra: Posicion = p.copia()
	tablero.poner(muestra)
	for codigo: String in PackedStringArray([Notacion.uci(p, jugada)]) + pv:
		var j: int = Notacion.de_uci(muestra, codigo)
		if j == Posicion.JUGADA_NULA:
			break
		muestra.hacer(j)
		await tablero.animar(j)
		if int(consulta["ficha"]) != _ficha:
			return
		await esperar(0.35)
		if int(consulta["ficha"]) != _ficha:
			return
	tablero.poner(sesion.posicion, _ultima)
	tablero.interactivo = not sesion.resuelto
	if es_intento and sesion.resuelto:
		_intento.clear()
	_mostrar_boton_variante(not _intento.is_empty())


func _al_caer_motor() -> void:
	if _consulta.is_empty():
		return
	_consulta = {}
	_explicacion.text = tr("PZ_VARIANTE_NO_DISPONIBLE")
	_boton_variante.hide()
	tablero.interactivo = not sesion.resuelto
