class_name PantallaAperturas
extends PantallaEstudio
## Primero la idea y las jugadas explicadas. La repetición y la partida libre refuerzan la misma posición.

signal jugar_desde(config: Dictionary)

var _lista: ItemList
var _buscar: LineEdit
var _nombre: Label
var _ficha_tecnica: Label
var _idea: Label
var _linea: Label
var _estado: Label
var _explicacion: Label
var _boton_repasar: Button
var _boton_ver: Button
var _boton_alternativa: Button
var _boton_bot: Button
var _visibles: Array[Dictionary] = []
var _apertura: Dictionary = {}
var _jugadas: PackedInt32Array = PackedInt32Array()
var _guiando: bool = false
var _es_rama: bool = false
var _ritmo_guia: int = 0
var _linea_guiada: PackedInt32Array = []
var _tablero_guia: Posicion
var _posicion: Posicion = Posicion.inicial()
var _paso: int = 0
var _fallos: int = 0
var _fallos_aqui: int = 0
var _practicando: bool = false
var _cola: Array[String] = []
var _hoy: int = 0


func _ready() -> void:
	_hoy = Repaso.hoy()
	armar(tr("APR_APERTURAS_T"), 620)
	_buscar = LineEdit.new()
	_buscar.placeholder_text = tr("APE_BUSCAR")
	_buscar.text_changed.connect(_filtrar)
	_columna.add_child(_buscar)
	_lista = ItemList.new()
	_lista.custom_minimum_size.y = 130
	_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista.item_selected.connect(_elegir)
	_columna.add_child(_lista)
	_nombre = Estilo.titulo("", 26, Estilo.ORO)
	_nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_columna.add_child(_nombre)
	_ficha_tecnica = parrafo(16, Estilo.TEXTO_SUAVE)
	_columna.add_child(_ficha_tecnica)
	_idea = parrafo(18)
	_columna.add_child(_idea)
	_linea = parrafo(17, Estilo.TEXTO_SUAVE)
	_linea.add_theme_font_override("font", Estilo.numeros())
	_columna.add_child(_linea)
	_estado = parrafo(18)
	_estado.custom_minimum_size.y = 52
	_columna.add_child(_estado)
	_explicacion = parrafo(17)
	_explicacion.hide()
	_columna.add_child(_explicacion)
	var botones: HBoxContainer = HBoxContainer.new()
	botones.add_theme_constant_override("separation", 10)
	_columna.add_child(botones)
	var practicar: Button = Estilo.boton_principal(tr("APE_PRACTICAR"), func() -> void:
		_cola.clear()
		practicar_linea())
	_boton_ver = Estilo.boton(tr("APE_VER"), ver_linea)
	_boton_repasar = Estilo.boton("", repasar_hoy)
	for boton: Button in [practicar, _boton_ver, _boton_repasar]:
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		botones.add_child(boton)
	var variantes: HBoxContainer = HBoxContainer.new()
	_columna.add_child(variantes)
	_boton_alternativa = Estilo.boton(tr("APE_ALTERNATIVA"), _ver_alternativa)
	var ideas: Button = Estilo.boton(tr("APE_OIR_IDEA"), func() -> void: Voz.decir_fija(_idea.text))
	_boton_bot = Estilo.boton(tr("APE_CONTRA_BOT"), _jugar_con_bot)
	for boton: Button in [ideas, _boton_alternativa, _boton_bot]:
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		variantes.add_child(boton)
	tablero.jugada_elegida.connect(_al_elegir)
	# Si la ruta manda a una apertura en concreto, se abre con ella elegida.
	_apertura = AperturasIdeas.por_clave(destino) if not destino.is_empty() else {}
	_filtrar("")
	if not _apertura.is_empty():
		mostrar(_apertura)
		_lista.ensure_current_is_visible()


func _exit_tree() -> void:
	Voz.callar()


func _marca(apertura: Dictionary) -> String:
	var carta: Dictionary = Progreso.carta("ap:" + str(apertura["clave"]))
	if carta.is_empty():
		return ""
	if Repaso.vence(carta, _hoy):
		return "   · " + tr("APE_TOCA")
	return "   ✓" if int(carta.get("n", 0)) >= 1 else ""


func _filtrar(texto_buscado: String) -> void:
	var buscado: String = texto_buscado.strip_edges().to_lower()
	var elegida: String = str(_apertura.get("clave", ""))
	_visibles.clear()
	_lista.clear()
	for apertura: Dictionary in AperturasIdeas.LISTA:
		var nombre: String = AperturasIdeas.texto_nombre(apertura)
		if buscado.is_empty() or nombre.to_lower().contains(buscado) or str(apertura["nombre"]).to_lower().contains(buscado):
			_visibles.append(apertura)
			_lista.add_item(nombre + _marca(apertura))
	_boton_repasar.text = tr("APE_REPASAR_HOY") % Progreso.vencidas("ap:", _hoy).size()
	_boton_repasar.disabled = Progreso.vencidas("ap:", _hoy).is_empty()
	if _visibles.is_empty():
		return
	var indice: int = 0
	for i: int in _visibles.size():
		if str(_visibles[i]["clave"]) == elegida:
			indice = i
	_lista.select(indice)
	if str(_visibles[indice]["clave"]) != elegida:
		_elegir(indice)


func _elegir(i: int) -> void:
	if i < 0 or i >= _visibles.size():
		return
	mostrar(_visibles[i])


## Pone la ficha de una apertura: nombre, idea, linea y la posicion final en el tablero.
func mostrar(apertura: Dictionary) -> void:
	_ficha += 1
	_practicando = false
	_guiando = false
	_apertura = apertura
	tablero.desmarcar()
	tablero.interactivo = false
	var partida: Partida = Partida.nueva()
	var texto_linea: String = ""
	for san: String in AperturasIdeas.linea_guiada(apertura).split(" ", false):
		if partida.jugadas.size() % 2 == 0:
			@warning_ignore("integer_division")
			texto_linea += "%d. " % (partida.jugadas.size() / 2 + 1)
		texto_linea += Estilo.san_visible(san) + " "
		partida.jugar_san(san)
	_jugadas = partida.jugadas.duplicate()
	var bando: int = int(apertura["bando"])
	_nombre.text = AperturasIdeas.texto_nombre(apertura)
	_ficha_tecnica.text = "%s  ·  %s" % [str(Aperturas.de_partida(partida).get("eco", "")),
		tr("APE_BANDO_BLANCAS") if bando == 0 else tr("APE_BANDO_NEGRAS")]
	_idea.text = AperturasIdeas.texto_idea(apertura)
	var plan: String = AperturasIdeas.plan(apertura)
	if not plan.is_empty():
		_idea.text += "\n" + plan
	_linea.text = texto_linea.strip_edges()
	_linea.show()
	_estado.text = ""
	_explicacion.hide()
	_boton_ver.text = tr("APE_VER")
	_boton_ver.disabled = false
	_boton_alternativa.disabled = AperturasIdeas.alternativa(apertura).is_empty()
	_boton_bot.disabled = _jugadas.is_empty()
	tablero.orientacion = bando
	tablero.poner(partida.posicion, _jugadas[_jugadas.size() - 1] if not _jugadas.is_empty() else 0)


## La guía espera al jugador antes de pasar a la siguiente explicación.
func ver_linea() -> void:
	if _jugadas.is_empty():
		return
	if not _guiando:
		_empezar_guia(_jugadas, Posicion.inicial(), false)
	_siguiente_explicacion()


func _empezar_guia(linea: PackedInt32Array, posicion: Posicion, rama: bool) -> void:
	_ficha += 1
	_practicando = false
	_guiando = true
	_es_rama = rama
	_ritmo_guia = 0
	_linea_guiada = linea
	_tablero_guia = posicion
	tablero.desmarcar()
	tablero.interactivo = false
	tablero.poner(posicion)
	_linea.hide()
	_estado.text = tr("APE_ALTERNATIVA" if rama else "APE_GUIA")


func _siguiente_explicacion() -> void:
	if _ritmo_guia >= _linea_guiada.size():
		return
	var jugada: int = _linea_guiada[_ritmo_guia]
	_explicar(_tablero_guia, _linea_guiada, _ritmo_guia, true, not _es_rama)
	_tablero_guia.hacer(jugada)
	_ritmo_guia += 1
	var ficha: int = _ficha
	_boton_ver.disabled = true
	await tablero.animar(jugada)
	if ficha != _ficha:
		return
	_guiando = _ritmo_guia < _linea_guiada.size()
	_boton_ver.text = tr("APE_SIGUIENTE" if _guiando else "APE_VER")
	_boton_ver.disabled = false
	if not _guiando:
		_estado.text = tr("APE_RAMA_LISTA" if _es_rama else "APE_GUIA_LISTA")


func _ver_alternativa() -> void:
	var variante: Array = AperturasIdeas.alternativa(_apertura)
	if variante.is_empty():
		return
	var p: Posicion = Posicion.inicial()
	for j: int in _jugadas.slice(0, int(variante[0])):
		p.hacer(j)
	var q: Posicion = p.copia()
	var jugadas: PackedInt32Array = []
	for san: String in str(variante[1]).split(" ", false):
		var j: int = Notacion.de_san(q, san)
		if j == Posicion.JUGADA_NULA:
			return
		jugadas.append(j)
		q.hacer(j)
	_empezar_guia(jugadas, p, true)
	_siguiente_explicacion()


func _jugar_con_bot() -> void:
	if _jugadas.is_empty():
		return
	var p: Posicion = Posicion.inicial()
	for j: int in _jugadas:
		p.hacer(j)
	jugar_desde.emit({"modo": "bot", "nivel": 5, "color": int(_apertura["bando"]), "ritmo": "sin", "fen": p.fen()})


func repasar_hoy() -> void:
	_cola = Progreso.vencidas("ap:", _hoy)
	_siguiente_de_la_cola()


func _siguiente_de_la_cola() -> void:
	while not _cola.is_empty():
		var apertura: Dictionary = AperturasIdeas.por_clave(str(_cola.pop_front()).trim_prefix("ap:"))
		if not apertura.is_empty():
			mostrar(apertura)
			practicar_linea()
			return


## Repite la línea con las ideas visibles para conectar cada jugada con su propósito.
func practicar_linea() -> void:
	if _apertura.is_empty() or _jugadas.is_empty():
		return
	_ficha += 1
	_practicando = true
	_guiando = false
	_boton_ver.disabled = false
	_boton_ver.text = tr("APE_VER")
	_explicacion.hide()
	_paso = 0
	_fallos = 0
	_fallos_aqui = 0
	_posicion = Posicion.inicial()
	var bando: int = int(_apertura["bando"])
	tablero.desmarcar()
	tablero.orientacion = bando
	tablero.mueve_humano = [bando == 0, bando == 1]
	tablero.interactivo = false
	tablero.poner(_posicion)
	_linea.text = ""
	_avanzar()


## Hace las jugadas del rival hasta que le toque al jugador o se acabe la linea.
func _avanzar() -> void:
	var ficha: int = _ficha
	var bando: int = int(_apertura["bando"])
	while _paso < _jugadas.size() and _posicion.turno != bando:
		await esperar(0.3)
		if ficha != _ficha:
			return
		var j: int = _jugadas[_paso]
		_posicion.hacer(j)
		_paso += 1
		await tablero.animar(j)
		if ficha != _ficha:
			return
	if _paso >= _jugadas.size():
		_terminar_practica()
		return
	decir(_estado, tr("APE_TU_TURNO"))
	tablero.interactivo = true


func _al_elegir(j: int) -> void:
	if not _practicando or _paso >= _jugadas.size():
		return
	var esperada: int = _jugadas[_paso]
	if j != esperada:
		_fallos += 1
		_fallos_aqui += 1
		Sonido.tocar("fallo")
		decir(_estado, tr("APE_NO_ES"), Estilo.ROJO)
		tablero.poner(_posicion, _jugadas[_paso - 1] if _paso > 0 else 0)
		tablero.desmarcar()
		tablero.marcar([Posicion.desde_de(esperada)] if _fallos_aqui == 1
			else [Posicion.desde_de(esperada), tablero._hacia_visible(esperada)])
		if _fallos_aqui > 1:
			_explicar(_posicion, _jugadas, _paso, false)
		return
	var ficha: int = _ficha
	_fallos_aqui = 0
	tablero.desmarcar()
	tablero.interactivo = false
	_explicar(_posicion, _jugadas, _paso, false)
	_posicion.hacer(j)
	_paso += 1
	await tablero.animar(j)
	if ficha != _ficha:
		return
	_avanzar()


func _explicar(p: Posicion, linea: PackedInt32Array, indice: int, voz: bool, principal: bool = true) -> void:
	var jugada: int = linea[indice]
	var despues: Posicion = p.copia()
	despues.hacer(jugada)
	var proximas: PackedStringArray = []
	for i: int in range(indice + 1, mini(indice + 3, linea.size())):
		var j: int = linea[i]
		proximas.append(Notacion.uci(despues, j))
		despues.hacer(j)
	var clave: String = str(_apertura["clave"]) if principal else ""
	_explicacion.text = AperturasIdeas.explicar_paso(p, jugada, proximas, letras(), clave, indice)
	_explicacion.show()
	if voz:
		Voz.decir_fija(_explicacion.text)


func _terminar_practica() -> void:
	_practicando = false
	tablero.interactivo = false
	var carta: Dictionary = Progreso.calificar("ap:" + str(_apertura["clave"]), _fallos == 0, _hoy)
	Sonido.tocar("acierto")
	if _fallos == 0:
		decir(_estado, tr("APE_LOGRADA") % int(carta["i"]), Estilo.VERDE)
	else:
		decir(_estado, tr("APE_CON_FALLOS"), Estilo.ORO)
	cerrar_ejercicio()
	_filtrar(_buscar.text)
	if not _cola.is_empty():
		var ficha: int = _ficha
		await esperar(1.4)
		if ficha == _ficha:
			_siguiente_de_la_cola()
