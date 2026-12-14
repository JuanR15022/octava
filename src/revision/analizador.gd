class_name Analizador
extends RefCounted
## Revisa una partida con el motor: evalua cada posicion y de ahi saca, por jugada, cuanto se perdio y su clase.
## Uso: iniciar(partida, motor) y llamar a procesar() en cada cuadro hasta la senal "terminado".

signal progreso(hecho: int, total: int)
signal terminado(informe: Dictionary)
## El motor se cerro a media revision: no habra informe.
signal fallo

## Nodos por posicion. Fijos, para que la misma partida de siempre el mismo resultado sin depender del PC.
var nodos: int = 300000
## La revisión pide hechos en segundo plano para que navegar no recalcule la táctica en el hilo de la interfaz.
var letras_de_guion: String = ""
var _motor: MotorUci
var _partida: Partida
var _ucis: PackedStringArray = PackedStringArray()
## Por posicion: {"cp" o "mate" (desde quien mueve), "mejor": uci, "pv": lineas}
var _evaluaciones: Array[Dictionary] = []
var _actual: int = 0
var _ultima_info: Dictionary = {}
## Lo ultimo que dijo el motor de su segunda mejor jugada (para saber si la mejor era la unica buena).
var _segunda_info: Dictionary = {}
var _activo: bool = false
var _calculando: bool = false
var _generacion: int = 0
var _candado_generacion: Mutex = Mutex.new()
var _tareas: Dictionary = {}


func iniciar(partida: Partida, motor: MotorUci) -> void:
	_invalidar_informe()
	_calculando = false
	_partida = partida
	_motor = motor
	_ucis = PackedStringArray()
	var p: Posicion = partida.posicion_inicial()
	p.ajedrez960 = partida.posicion.ajedrez960
	for j: int in partida.jugadas:
		_ucis.append(Notacion.uci(p, j))
		p.hacer(j)
	_evaluaciones = []
	_actual = 0
	_activo = true
	if not _motor.info.is_connected(_al_info):
		_motor.info.connect(_al_info)
		_motor.mejor_jugada.connect(_al_mejor)
	if not _motor.caido.is_connected(_al_caer):
		_motor.caido.connect(_al_caer)
	_motor.opcion("UCI_Chess960", partida.posicion.ajedrez960)
	_motor.opcion("MultiPV", 2)
	_motor.nueva_partida()
	_pedir()


func activo() -> bool:
	return _activo or _calculando


func cancelar() -> void:
	_invalidar_informe()
	_calculando = false
	if _activo:
		_activo = false
		_motor.detener()
		_motor.opcion("MultiPV", 1)


func _invalidar_informe() -> void:
	_candado_generacion.lock()
	_generacion += 1
	_candado_generacion.unlock()


func _vigente(generacion: int) -> bool:
	_candado_generacion.lock()
	var actual: bool = generacion == _generacion
	_candado_generacion.unlock()
	return actual


func procesar() -> void:
	if _activo:
		_motor.procesar()
	# Por si el motor murio sin llegar a avisar.
	if _activo and not _motor.vivo():
		_al_caer()


## Stockfish se cerro: la revision se corta y se avisa, en vez de quedarse "analizando" para siempre.
func _al_caer() -> void:
	if not _activo:
		return
	_activo = false
	fallo.emit()


func _pedir() -> void:
	var total: int = _ucis.size() + 1
	# La ultima posicion puede ser mate o ahogado: ahi el motor no tiene nada que decir.
	if _actual == total - 1 and _partida.posicion.legales().is_empty():
		var final: Dictionary = {"mejor": "", "pv": PackedStringArray()}
		if _partida.posicion.en_jaque(_partida.posicion.turno):
			final["mate"] = 0
		else:
			final["cp"] = 0
		_evaluaciones.append(final)
		_actual += 1
	if _actual >= total:
		_activo = false
		# El motor es compartido: se deja como estaba para quien lo use despues.
		_motor.opcion("MultiPV", 1)
		# La clasificacion de todas las jugadas recorre variantes largas. El motor queda libre de inmediato.
		_calculando = true
		_tareas[_generacion] = WorkerThreadPool.add_task(
			_armar_informe.bind(_partida, _ucis, _evaluaciones, nodos, _generacion, letras_de_guion, self))
		return
	_ultima_info = {}
	_segunda_info = {}
	_motor.buscar(_partida.fen_inicial, _ucis.slice(0, _actual), "nodes %d" % nodos)


func _al_info(datos: Dictionary) -> void:
	if not _activo or not str(datos.get("cota", "")).is_empty():
		return
	if int(datos.get("multipv", 1)) == 1:
		_ultima_info = datos
	elif int(datos.get("multipv", 1)) == 2:
		_segunda_info = datos


func _al_mejor(uci: String) -> void:
	if not _activo:
		return
	var evaluacion: Dictionary = {"mejor": uci, "pv": _ultima_info.get("pv", PackedStringArray())}
	if _ultima_info.has("mate"):
		evaluacion["mate"] = _ultima_info["mate"]
	else:
		evaluacion["cp"] = _ultima_info.get("cp", 0)
	if _segunda_info.has("mate"):
		evaluacion["segunda"] = {"mate": _segunda_info["mate"]}
	elif _segunda_info.has("cp"):
		evaluacion["segunda"] = {"cp": _segunda_info["cp"]}
	_evaluaciones.append(evaluacion)
	_actual += 1
	progreso.emit(_actual, _ucis.size() + 1)
	_pedir()


## Probabilidad de ganar de las blancas en la posicion i.
static func _ganar_blancas(evaluacion: Dictionary, mueven_blancas: bool) -> float:
	var propia: float
	if evaluacion.has("mate") and int(evaluacion["mate"]) == 0:
		propia = 0.0  # le dieron mate a quien tenia que mover
	else:
		propia = Medida.ganar(evaluacion)
	return propia if mueven_blancas else 100.0 - propia


static func _armar_informe(partida: Partida, ucis: PackedStringArray, evaluaciones: Array[Dictionary], limite: int,
		generacion: int, letras: String, analizador: Analizador) -> void:
	var informe: Dictionary = _informe(partida, ucis, evaluaciones, limite, analizador._vigente.bind(generacion), letras)
	## La tarea y la entrega conservan una referencia aunque se cierre la pantalla antes de calcular.
	(func() -> void: analizador._entregar(informe, generacion)).call_deferred()


func _entregar(informe: Dictionary, generacion: int) -> void:
	WorkerThreadPool.wait_for_task_completion(int(_tareas[generacion]))
	_tareas.erase(generacion)
	if generacion == _generacion:
		_calculando = false
		terminado.emit(informe)


static func _informe(partida: Partida, ucis: PackedStringArray, evaluaciones: Array[Dictionary], limite: int,
		vigente: Callable, letras: String = "") -> Dictionary:
	var p: Posicion = partida.posicion_inicial()
	p.ajedrez960 = partida.posicion.ajedrez960
	var empiezan_blancas: bool = p.turno == Posicion.BLANCO
	var curva: PackedFloat64Array = PackedFloat64Array()
	for i: int in evaluaciones.size():
		curva.append(_ganar_blancas(evaluaciones[i], (i % 2 == 0) == empiezan_blancas))
	var jugadas: Array[Dictionary] = []
	var cuenta: Array[Dictionary] = [{}, {}]
	var fases: Array[Dictionary] = [{"apertura": 0, "tactica": 0, "final": 0}, {"apertura": 0, "tactica": 0, "final": 0}]
	# "Libro" solo vale mientras la partida no se haya salido de las posiciones conocidas.
	var en_libro: bool = partida.fen_inicial == Posicion.FEN_INICIAL
	var captura_previa: int = -1
	var perdida_previa: float = 0.0
	for i: int in ucis.size():
		## El cálculo de una jugada puede recorrer variantes largas. Al salir, se termina como máximo la que estaba en curso.
		if not bool(vigente.call()):
			return {}
		var mueven_blancas: bool = (i % 2 == 0) == empiezan_blancas
		var antes: float = curva[i] if mueven_blancas else 100.0 - curva[i]
		var despues: float = curva[i + 1] if mueven_blancas else 100.0 - curva[i + 1]
		var mejor_uci: String = evaluaciones[i]["mejor"]
		var mejor: int = Notacion.de_uci(p, mejor_uci)
		var perdida: float = maxf(0.0, antes - despues) / 100.0
		var j: int = partida.jugadas[i]
		var hacia: int = Posicion.hacia_de(j)
		var captura: bool = Posicion.marca_de(j) == Posicion.AL_PASO or (not Posicion.es_enroque(j) and p.pieza(hacia) != 0)
		var tras: Posicion = p.copia()
		tras.hacer(j)
		var antes_en_libro: bool = en_libro
		en_libro = en_libro and not Aperturas.de_posicion(tras).is_empty()
		var segunda: Dictionary = evaluaciones[i].get("segunda", {})
		var clase: Medida.Clase = Medida.clasificar({
			"perdida": perdida, "es_la_mejor": ucis[i] == mejor_uci, "libro": en_libro,
			"forzada": p.legales().size() == 1,
			"sacrificio": Medida.es_sacrificio(p, j, evaluaciones[i + 1]["pv"]),
			"recaptura": captura and hacia == captura_previa,
			"mate_directo": tras.legales().is_empty() and tras.en_jaque(tras.turno),
			"ganar_antes": antes, "ganar_despues": despues,
			"ganar_segunda": Medida.ganar(segunda) if not segunda.is_empty() else -1.0,
			"perdida_rival": perdida_previa,
		})
		captura_previa = hacia if captura else -1
		perdida_previa = perdida
		var color: int = 0 if mueven_blancas else 1
		cuenta[color][clase] = int(cuenta[color].get(clase, 0)) + 1
		if perdida >= Errores.UMBRAL:
			var fase: String = _fase_para(p, antes_en_libro)
			fases[color][fase] = int(fases[color][fase]) + 1
		jugadas.append({
			"san": partida.sans[i],
			"uci": ucis[i],
			"color": color,
			"mejor_uci": mejor_uci,
			"mejor_san": Notacion.san(p, mejor) if mejor != Posicion.JUGADA_NULA else "",
			"linea": evaluaciones[i]["pv"],
			"evaluacion": evaluaciones[i + 1],
			"ganar_antes": antes,
			"ganar_despues": despues,
			"perdida": perdida,
			"precision": Medida.precision_jugada(antes, despues),
			"clase": clase,
		})
		if not letras.is_empty():
			jugadas[i]["hechos"] = Errores.hechos_de_jugada(p, jugadas, i, letras)
		p.hacer(j)
	return {
		"jugadas": jugadas,
		"curva_blancas": curva,
		"precision": Medida.precision_partida(curva, empiezan_blancas),
		"cuenta": cuenta,
		"fases": fases,
		"nodos": limite,
	}


static func _fase_para(p: Posicion, en_libro: bool) -> String:
	## La dama pesa cuatro, la torre dos y una pieza menor uno. El material de partida suma 24.
	## Así se reconocen finales importados y finales con varias piezas menores desde la primera jugada.
	var pesos: Array[int] = [0, 0, 1, 1, 2, 4, 0]
	var material: int = 0
	var menores_en_casa: int = 0
	for casilla: int in 64:
		var pieza: int = p.pieza(casilla)
		var tipo: int = Posicion.tipo_de(pieza)
		material += pesos[tipo]
		if tipo == Posicion.CABALLO or tipo == Posicion.ALFIL:
			var fila_propia: int = 0 if Posicion.color_de(pieza) == Posicion.BLANCO else 7
			menores_en_casa += int(casilla / 8 == fila_propia)
	if material <= 8:
		return "final"
	## Las líneas de libro pueden durar más. Fuera del libro, cuenta cuánto desarrollo queda por hacer.
	if en_libro or (p.numero <= 15 and menores_en_casa >= 4 and material >= 16):
		return "apertura"
	return "tactica"
