class_name PantallaFinales
extends PantallaEstudio
## Finales contra un rival que no falla: el motor a toda su fuerza (y con las tablas Syzygy si estan instaladas).

const PENSAR: String = "movetime 600"
## Si el motor no contesta en este tiempo, se da por caido y se avisa (pensar le toma 0,6 s).
const ESPERA_MAXIMA_MS: int = 8000

var motor: MotorUci
var partida: Partida
var _lista: ItemList
var _titulo: Label
var _idea: Label
var _meta: Label
var _estado: Label
var _nota: Label
var _explicacion: Label
var _boton_paso: Button
var _pasos_guia: PackedStringArray = []
var _fase_guia: int = 0
var _final: Dictionary = {}
var _color: int = 0
var _mias: int = 0
var _ucis: PackedStringArray = PackedStringArray()
var _ultima_info: Dictionary = {}
var _juicio_motor: Dictionary = {}
var _esperando: bool = false
var _esperando_desde: int = 0
var _acabado: bool = false
var _antes_de_jugar: Posicion
var _jugada_propia: int = Posicion.JUGADA_NULA


func _ready() -> void:
	armar(tr("APR_FINALES_T"), 600)
	_lista = ItemList.new()
	_lista.custom_minimum_size.y = 174
	_lista.item_selected.connect(func(i: int) -> void: empezar(Finales.LISTA[i]))
	_columna.add_child(_lista)
	_titulo = Estilo.titulo("", 26, Estilo.ORO)
	_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_columna.add_child(_titulo)
	_meta = parrafo(17, Estilo.TEXTO_SUAVE)
	_columna.add_child(_meta)
	_idea = parrafo(18)
	_idea.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columna.add_child(_idea)
	_boton_paso = Estilo.boton(tr("FINAL_GUIA_SIGUIENTE"), func() -> void: _mostrar_paso((_fase_guia + 1) % _pasos_guia.size()))
	_columna.add_child(_boton_paso)
	_estado = parrafo(20)
	_estado.custom_minimum_size.y = 56
	_columna.add_child(_estado)
	_explicacion = parrafo(17)
	_columna.add_child(_explicacion)
	_columna.add_child(Estilo.boton_principal(tr("FINAL_REINICIAR"), func() -> void:
		if not _final.is_empty():
			empezar(_final)))
	_nota = parrafo(14, Estilo.TEXTO_SUAVE)
	_columna.add_child(_nota)
	tablero.jugada_elegida.connect(_al_elegir)
	if motor != null and motor.vivo():
		motor.opcion("UCI_LimitStrength", false)
		motor.opcion("MultiPV", 1)
		var syzygy: String = Finales.carpeta_syzygy()
		if not syzygy.is_empty():
			motor.opcion("SyzygyPath", syzygy)
		_nota.text = tr("FINAL_SYZYGY_NO") if syzygy.is_empty() else tr("FINAL_SYZYGY_SI")
		motor.info.connect(_al_info)
		motor.mejor_jugada.connect(_al_mejor)
	_llenar_lista()
	var primero: int = 0
	for i: int in Finales.LISTA.size():
		if not Progreso.marcado("finales", str(Finales.LISTA[i]["clave"])):
			primero = i
			break
	for i: int in Finales.LISTA.size():
		if str(Finales.LISTA[i]["clave"]) == destino:
			primero = i
	_lista.select(primero)
	empezar(Finales.LISTA[primero])


func _exit_tree() -> void:
	Voz.callar()
	if motor != null:
		if motor.info.is_connected(_al_info):
			motor.info.disconnect(_al_info)
			motor.mejor_jugada.disconnect(_al_mejor)
		motor.detener()


func _process(_delta: float) -> void:
	if motor != null:
		motor.procesar()
	if _esperando and (Time.get_ticks_msec() - _esperando_desde > ESPERA_MAXIMA_MS or motor == null or not motor.vivo()):
		_motor_caido()


## El motor no contesto o contesto algo imposible: el ejercicio se detiene con un aviso claro, sin dejar la
## pantalla a medias. "Empezar de nuevo" lo vuelve a intentar.
func _motor_caido() -> void:
	_esperando = false
	_acabado = true
	tablero.interactivo = false
	decir(_estado, tr("FINAL_MOTOR_CAIDO"), Estilo.ROJO)


func _llenar_lista() -> void:
	var elegidos: PackedInt32Array = _lista.get_selected_items()
	_lista.clear()
	for final: Dictionary in Finales.LISTA:
		_lista.add_item(("✓  " if Progreso.marcado("finales", str(final["clave"])) else "") + Finales.texto_titulo(final))
	if not elegidos.is_empty():
		_lista.select(elegidos[0])


func empezar(final: Dictionary) -> void:
	_ficha += 1
	_final = final
	if Finales.LISTA.find(final) >= 0:
		_lista.select(Finales.LISTA.find(final))
	_esperando = false
	_acabado = false
	_mias = 0
	_ucis = PackedStringArray()
	_juicio_motor = {}
	_explicacion.text = ""
	_antes_de_jugar = null
	_jugada_propia = Posicion.JUGADA_NULA
	if motor != null:
		motor.detener()
	partida = Partida.nueva(str(final["fen"]))
	_color = partida.turno()
	_titulo.text = Finales.texto_titulo(final)
	_pasos_guia = Finales.pasos(final)
	_mostrar_paso(0)
	_meta.text = tr("FINAL_META_GANAR") if str(final["meta"]) == "ganar" else tr("FINAL_META_TABLAS")
	tablero.desmarcar()
	tablero.orientacion = _color
	tablero.mueve_humano = [_color == 0, _color == 1]
	tablero.poner(partida.posicion)
	if motor == null or not motor.vivo():
		tablero.interactivo = false
		decir(_estado, tr("FINAL_SIN_MOTOR"), Estilo.ROJO)
		return
	tablero.interactivo = true
	decir(_estado, tr("FINAL_TU_TURNO"))


func _mostrar_paso(indice: int) -> void:
	_fase_guia = indice
	var texto: String = _pasos_guia[indice]
	_idea.text = tr("FINAL_GUIA_PASO") % [indice + 1, _pasos_guia.size(), texto]
	_boton_paso.text = tr("FINAL_GUIA_REPETIR" if indice + 1 == _pasos_guia.size() else "FINAL_GUIA_SIGUIENTE")
	Voz.decir_fija(texto)


## Mira si el ejercicio ya se logro o se fallo. Devuelve verdadero si termino.
func _juzgar() -> bool:
	var resultado: String = Finales.juicio(_final, partida, _color, _mias, _juicio_motor)
	if resultado.is_empty():
		return false
	_acabado = true
	_esperando = false
	tablero.interactivo = false
	if resultado == "logrado":
		Progreso.marcar("finales", str(_final["clave"]))
		Progreso.tocar_racha(Repaso.hoy())
		Sonido.tocar("acierto")
		decir(_estado, tr("FINAL_LOGRADO"), Estilo.VERDE)
		cerrar_ejercicio()
		_llenar_lista()
	else:
		Sonido.tocar("fallo")
		decir(_estado, tr("FINAL_FALLADO_GANAR") if str(_final["meta"]) == "ganar" else tr("FINAL_FALLADO_TABLAS"), Estilo.ROJO)
	_explicar_ultima(resultado == "logrado")
	return true


func _explicar_ultima(acierto: bool) -> void:
	if _antes_de_jugar == null:
		return
	var pv: PackedStringArray = _ultima_info.get("pv", PackedStringArray())
	var nota: Dictionary = {}
	if _ultima_info.has("mate"):
		var mate: int = int(_ultima_info["mate"])
		nota["mate"] = 1 - mate if mate < 0 else -mate
	var h: Dictionary = PorQue.hechos(_antes_de_jugar, _jugada_propia, pv, nota, letras())
	var texto: String = PorQue.explicar_buena(h) if acierto else PorQue.explicar_mala(h, {})
	if PorQue.validar(texto, h):
		_explicacion.text = texto


func _al_elegir(j: int) -> void:
	if partida == null or _acabado or _esperando or partida.turno() != _color:
		return
	var ficha: int = _ficha
	_antes_de_jugar = partida.posicion.copia()
	_jugada_propia = j
	_ultima_info = {}
	var uci: String = Notacion.uci(partida.posicion, j)
	if not partida.jugar(j):
		tablero.poner(partida.posicion)
		return
	_ucis.append(uci)
	_mias += 1
	tablero.interactivo = false
	await tablero.animar(j)
	if ficha != _ficha or _juzgar():
		return
	_esperando = true
	_esperando_desde = Time.get_ticks_msec()
	decir(_estado, tr("FINAL_PIENSA"), Estilo.TEXTO_SUAVE)
	motor.buscar(str(_final["fen"]), _ucis, PENSAR)


func _al_info(datos: Dictionary) -> void:
	if _esperando and int(datos.get("multipv", 1)) == 1 and str(datos.get("cota", "")).is_empty():
		_ultima_info = datos


func _al_mejor(uci: String) -> void:
	if not _esperando or _acabado or partida == null or partida.turno() == _color:
		return
	_esperando = false
	var ficha: int = _ficha
	_juicio_motor = {}
	for clave: String in ["cp", "mate"]:
		if _ultima_info.has(clave):
			_juicio_motor[clave] = int(_ultima_info[clave])
	var j: int = Notacion.de_uci(partida.posicion, uci)
	if j == Posicion.JUGADA_NULA or not partida.jugar(j):
		_motor_caido()
		return
	var pv: PackedStringArray = _ultima_info.get("pv", PackedStringArray())
	if pv.is_empty() or pv[0] != uci:
		_ultima_info = {"pv": PackedStringArray([uci])}
	_ucis.append(uci)
	await tablero.animar(j)
	if ficha != _ficha or _juzgar():
		return
	tablero.interactivo = true
	decir(_estado, tr("FINAL_TU_TURNO"))
