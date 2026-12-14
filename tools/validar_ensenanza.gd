extends SceneTree
## Registra las frases de una revisión real y compara las líneas guiadas con Stockfish.

const PARTIDA: String = "res://tests/datos/juan-0.7.2/2026-12-11_164849.pgn"
const NODOS_APERTURA: int = 32000
var _motor: MotorUci
var _informe: Dictionary = {}
var _info: Dictionary = {}
var _mejor: String = ""
var _termino: bool = false


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	TranslationServer.set_locale("es")
	_motor = MotorUci.new()
	if not _motor.iniciar(Motores.stockfish()):
		print("No se pudo iniciar Stockfish.")
		quit(1)
		return
	_motor.opcion("Threads", 1)
	_motor.opcion("Hash", 16)
	var bien: bool = await _revision()
	if bien:
		_motor.info.connect(_recordar)
		_motor.mejor_jugada.connect(_terminar_busqueda)
		bien = await _aperturas()
	_motor.cerrar()
	quit(0 if bien else 1)


func _revision() -> bool:
	var importado: Dictionary = Pgn.importar(FileAccess.get_file_as_string(PARTIDA))
	var partidas: Array = importado["partidas"]
	if partidas.size() != 1:
		return false
	var partida: Partida = partidas[0]
	var analizador: Analizador = Analizador.new()
	analizador.nodos = 24000
	analizador.terminado.connect(func(informe: Dictionary) -> void: _informe = informe)
	analizador.iniciar(partida, _motor)
	var limite: int = Time.get_ticks_msec() + 120000
	while analizador.activo() and Time.get_ticks_msec() < limite:
		analizador.procesar()
		await process_frame
	if _informe.is_empty():
		analizador.cancelar()
		return false
	var jugadas: Array = _informe["jugadas"]
	var p: Posicion = partida.posicion_inicial()
	for i: int in jugadas.size():
		var j: Dictionary = jugadas[i]
		var floja: bool = float(j["perdida"]) >= Errores.UMBRAL
		var guion: Dictionary = Errores.guion(p, jugadas, i, floja, Notacion.LETRAS_ES)
		print("REV " + JSON.stringify({"media_jugada": i + 1, "san_pgn": j["san"],
			"mejor_uci": j["mejor_uci"], "texto": guion["texto"],
			"respuesta_uci": (j.get("evaluacion", {}) as Dictionary).get("pv", PackedStringArray()).slice(0, 3)}))
		p.hacer(partida.jugadas[i])
	return true


func _aperturas() -> bool:
	for clave: String in AperturasIdeas.GUIADAS:
		var apertura: Dictionary = AperturasIdeas.por_clave(clave)
		var linea: PackedStringArray = AperturasIdeas.linea_guiada(apertura).split(" ", false)
		var rama: Array = AperturasIdeas.alternativa(apertura)
		if not await _linea(clave, "principal", Posicion.inicial(), linea):
			return false
		var p: Posicion = Lecciones.posicion_de({"linea": " ".join(linea.slice(0, int(rama[0])))})
		if p == null or not await _linea(clave, "alternativa", p, str(rama[1]).split(" ", false)):
			return false
	return true


func _linea(clave: String, tipo: String, p: Posicion, linea: PackedStringArray) -> bool:
	for i: int in linea.size():
		var san: String = linea[i]
		var j: int = Notacion.de_san(p, san)
		if j == Posicion.JUGADA_NULA:
			return false
		var uci: String = Notacion.uci(p, j)
		var libre: Dictionary = await _buscar(p, "")
		var elegida: Dictionary = libre if str(libre.get("mejor", "")) == uci else await _buscar(p, uci)
		if libre.is_empty() or elegida.is_empty() or str(elegida["mejor"]) != uci:
			return false
		var q: Posicion = p.copia()
		q.hacer(j)
		var proximas: PackedStringArray = []
		for siguiente: String in linea.slice(i + 1, i + 3):
			var respuesta: int = Notacion.de_san(q, siguiente)
			if respuesta == Posicion.JUGADA_NULA:
				return false
			proximas.append(Notacion.uci(q, respuesta))
			q.hacer(respuesta)
		print("APE " + JSON.stringify({"clave": clave, "variante": tipo, "san": san, "uci": uci,
			"mejor_uci": libre["mejor"], "cp": elegida.get("cp"), "mejor_cp": libre.get("cp"),
			"mate": elegida.get("mate"), "mejor_mate": libre.get("mate"), "paso": i + 1,
			"texto": AperturasIdeas.explicar_paso(p, j, proximas, Notacion.LETRAS_ES, clave if tipo == "principal" else "", i)}))
		p.hacer(j)
	return true


func _buscar(p: Posicion, uci: String) -> Dictionary:
	_motor.nueva_partida()
	_info = {}
	_mejor = ""
	_termino = false
	var limite: int = Time.get_ticks_msec() + 5000
	var orden: String = "nodes %d" % NODOS_APERTURA
	if not uci.is_empty():
		orden += " searchmoves " + uci
	_motor.buscar(p.fen(), PackedStringArray(), orden)
	while not _termino and _motor.vivo() and Time.get_ticks_msec() < limite:
		_motor.procesar()
		await process_frame
	if not _termino or _info.is_empty():
		return {}
	_info["mejor"] = _mejor
	return _info


func _recordar(datos: Dictionary) -> void:
	if str(datos.get("cota", "")).is_empty():
		_info = datos


func _terminar_busqueda(uci: String) -> void:
	_mejor = uci
	_termino = true
