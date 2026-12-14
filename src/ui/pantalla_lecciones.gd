class_name PantallaLecciones
extends PantallaEstudio
## Lecciones cortas paso a paso: un texto, una posicion y, casi siempre, una jugada que hay que encontrar.

var _lista: ItemList
var _titulo: Label
var _cuenta: Label
var _texto: Label
var _estado: Label
var _boton_siguiente: Button
var _boton_variante: Button
var _boton_intento: Button
var _explicacion: Label
var _leccion: Dictionary = {}
var _paso: int = 0
var _validas: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	armar(tr("APR_LECCIONES_T"), 600)
	_lista = ItemList.new()
	_lista.custom_minimum_size.y = 170
	_lista.item_selected.connect(func(i: int) -> void: abrir(Lecciones.LISTA[i]))
	_columna.add_child(_lista)
	_titulo = Estilo.titulo("", 26, Estilo.ORO)
	_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_columna.add_child(_titulo)
	_cuenta = parrafo(16, Estilo.TEXTO_SUAVE)
	_columna.add_child(_cuenta)
	_texto = parrafo(19)
	_texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columna.add_child(_texto)
	_estado = parrafo(19)
	_estado.custom_minimum_size.y = 30
	_columna.add_child(_estado)
	_explicacion = parrafo(17)
	_explicacion.hide()
	_columna.add_child(_explicacion)
	var variantes: HBoxContainer = HBoxContainer.new()
	_columna.add_child(variantes)
	_boton_variante = Estilo.boton(tr("LEC_VER_CONTINUACION"), func() -> void: _ver_linea(false))
	_boton_intento = Estilo.boton(tr("LEC_VER_INTENTO"), func() -> void: _ver_linea(true))
	variantes.add_child(_boton_variante)
	variantes.add_child(_boton_intento)
	_boton_siguiente = Estilo.boton_principal(tr("LEC_SIGUIENTE"), _siguiente)
	_columna.add_child(_boton_siguiente)
	tablero.jugada_elegida.connect(_al_elegir)
	_llenar_lista()
	# Se abre la primera que falte por hacer.
	var primera: int = 0
	for i: int in Lecciones.LISTA.size():
		if not Progreso.marcado("lecciones", str(Lecciones.LISTA[i]["clave"])):
			primera = i
			break
	for i: int in Lecciones.LISTA.size():
		if str(Lecciones.LISTA[i]["clave"]) == destino:
			primera = i
	_lista.select(primera)
	abrir(Lecciones.LISTA[primera])


func _exit_tree() -> void:
	Voz.callar()


func _llenar_lista() -> void:
	var elegidas: PackedInt32Array = _lista.get_selected_items()
	_lista.clear()
	for leccion: Dictionary in Lecciones.LISTA:
		var hecha: bool = Progreso.marcado("lecciones", str(leccion["clave"]))
		_lista.add_item("%s%s  —  %s" % ["✓  " if hecha else "", Lecciones.texto_titulo(leccion), Lecciones.texto_resumen(leccion)])
	if not elegidas.is_empty():
		_lista.select(elegidas[0])


func abrir(leccion: Dictionary) -> void:
	_leccion = leccion
	_paso = 0
	if Lecciones.LISTA.find(leccion) >= 0:
		_lista.select(Lecciones.LISTA.find(leccion))
	_titulo.text = Lecciones.texto_titulo(leccion)
	_mostrar_paso()


func _mostrar_paso() -> void:
	_ficha += 1
	var pasos: Array = _leccion["pasos"]
	var paso: Dictionary = pasos[_paso]
	var p: Posicion = Lecciones.posicion_de(paso)
	_validas = Lecciones.jugadas_de(paso)
	_cuenta.text = tr("LEC_PASO") % [_paso + 1, pasos.size()]
	_texto.text = Lecciones.texto_paso(_leccion, _paso)
	Voz.decir_fija(_texto.text)
	_explicacion.hide()
	_boton_variante.hide()
	_boton_intento.hide()
	tablero.desmarcar()
	tablero.orientacion = p.turno
	tablero.mueve_humano = [true, true]
	tablero.poner(p)
	tablero.interactivo = not _validas.is_empty()
	_boton_siguiente.disabled = not _validas.is_empty()
	if _validas.is_empty():
		_estado.text = ""
		Estilo.enfocar(_boton_siguiente)
	else:
		decir(_estado, tr("LEC_JUEGA"), Estilo.TEXTO_SUAVE)


func _al_elegir(j: int) -> void:
	if _validas.is_empty() or _leccion.is_empty():
		return
	if not _validas.has(j):
		Sonido.tocar("fallo")
		decir(_estado, tr("LEC_OTRA"), Estilo.ROJO)
		tablero.poner(Lecciones.posicion_de((_leccion["pasos"] as Array)[_paso]))
		_boton_intento.visible = Lecciones.DEMOSTRACIONES.has(Lecciones.clave_paso(_leccion, _paso))
		return
	var ficha: int = _ficha
	tablero.interactivo = false
	_validas = PackedInt32Array()
	await tablero.animar(j)
	if ficha != _ficha:
		return
	Sonido.tocar("acierto")
	decir(_estado, tr("LEC_BIEN"), Estilo.VERDE)
	if Lecciones.DEMOSTRACIONES.has(Lecciones.clave_paso(_leccion, _paso)):
		_mostrar_explicacion(false)
		_boton_variante.show()
		_boton_intento.show()
	_boton_siguiente.disabled = false
	Estilo.enfocar(_boton_siguiente)


func _mostrar_explicacion(alternativa: bool) -> void:
	_explicacion.text = Lecciones.explicacion(_leccion, _paso, alternativa)
	_explicacion.show()
	Voz.decir_fija(_explicacion.text)


func _ver_linea(alternativa: bool) -> void:
	var clave: String = Lecciones.clave_paso(_leccion, _paso)
	var lineas: Array = Lecciones.DEMOSTRACIONES.get(clave, [])
	if lineas.is_empty():
		return
	_ficha += 1
	var ficha: int = _ficha
	var p: Posicion = Lecciones.posicion_de((_leccion["pasos"] as Array)[_paso])
	tablero.interactivo = false
	tablero.desmarcar()
	tablero.poner(p)
	_mostrar_explicacion(alternativa)
	for san: String in str(lineas[1 if alternativa else 0]).split(" ", false):
		var j: int = Notacion.de_san(p, san)
		if j == Posicion.JUGADA_NULA:
			break
		p.hacer(j)
		await tablero.animar(j)
		if ficha != _ficha:
			return
		await esperar(0.35)
		if ficha != _ficha:
			return
	if not _validas.is_empty():
		tablero.poner(Lecciones.posicion_de((_leccion["pasos"] as Array)[_paso]))
		tablero.interactivo = true


func _siguiente() -> void:
	if _leccion.is_empty():
		return
	var pasos: Array = _leccion["pasos"]
	if _paso + 1 < pasos.size():
		_paso += 1
		_mostrar_paso()
		return
	Progreso.marcar("lecciones", str(_leccion["clave"]))
	Progreso.tocar_racha(Repaso.hoy())
	decir(_estado, tr("LEC_TERMINADA"), Estilo.VERDE)
	_boton_siguiente.disabled = true
	cerrar_ejercicio()
	_llenar_lista()
