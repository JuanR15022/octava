class_name MotorUci
extends RefCounted
## Habla con un motor de ajedrez (Stockfish, Lc0...) que corre como PROGRAMA APARTE, por texto (protocolo UCI).
## Un hilo lee lo que dice el motor; quien lo usa llama a procesar() en cada cuadro y recibe las senales ahi,
## en el hilo principal. La pantalla nunca espera al motor.

signal listo
## datos: profundidad, multipv, cp o mate (desde el bando que mueve), cota ("", "inferior", "superior"), nodos, pv.
signal info(datos: Dictionary)
signal mejor_jugada(uci: String)
signal caido
## Renglones "info string ..." del motor (Lc0 cuenta ahi cuanto le gusta cada jugada), sin el "info string".
signal aviso(texto: String)

var nombre: String = ""
var ocupado: bool = false
var _tubo: FileAccess
var _pid: int = -1
var _hilo: Thread
var _candado: Mutex = Mutex.new()
var _cola: PackedStringArray = PackedStringArray()
var _fin_de_tubo: bool = false
var _esta_listo: bool = false
var _descartar: int = 0
var _pendiente: String = ""


func iniciar(ruta: String, argumentos: PackedStringArray = PackedStringArray()) -> bool:
	if _pid >= 0:
		return true
	if not FileAccess.file_exists(ruta):
		return false
	var proceso: Dictionary = OS.execute_with_pipe(ruta, argumentos, true)
	if proceso.is_empty():
		return false
	_tubo = proceso["stdio"]
	_pid = proceso["pid"]
	_fin_de_tubo = false
	_hilo = Thread.new()
	_hilo.start(_leer)
	_enviar("uci")
	_enviar("isready")
	return true


func vivo() -> bool:
	return _pid >= 0 and not _fin_de_tubo


func esta_listo() -> bool:
	return _esta_listo


func opcion(nombre_opcion: String, valor: Variant) -> void:
	var texto: String = str(valor)
	if valor is bool:
		texto = "true" if valor else "false"
	_enviar("setoption name %s value %s" % [nombre_opcion, texto])


func nueva_partida() -> void:
	_enviar("ucinewgame")


## Busca en una posicion. "limites" es lo que va tras "go": "nodes 300000", "movetime 800", "depth 12"...
## Si ya estaba buscando, corta esa busqueda (su respuesta se descarta) y empieza esta.
func buscar(fen: String, jugadas: PackedStringArray, limites: String) -> void:
	var orden: String = "position fen %s" % fen
	if not jugadas.is_empty():
		orden += " moves " + " ".join(jugadas)
	orden += "\ngo " + limites
	if ocupado:
		if _pendiente.is_empty():
			_descartar += 1
			_enviar("stop")
		_pendiente = orden
		return
	ocupado = true
	_enviar(orden)


## Pide al motor que conteste ya con lo mejor que tenga.
func detener() -> void:
	if ocupado:
		_enviar("stop")


## Hay que llamarlo siempre al terminar: si no, el motor queda vivo aunque se cierre el programa.
func cerrar() -> void:
	if _pid < 0:
		return
	_enviar("quit")
	var espera: int = 0
	while OS.is_process_running(_pid) and espera < 40:
		OS.delay_msec(25)
		espera += 1
	if OS.is_process_running(_pid):
		OS.kill(_pid)
	if _hilo != null and _hilo.is_started():
		_hilo.wait_to_finish()
	_hilo = null
	_tubo = null
	_pid = -1
	ocupado = false
	_esta_listo = false
	_descartar = 0
	_pendiente = ""


## Reparte en el hilo principal lo que el motor haya dicho desde la ultima llamada.
func procesar() -> void:
	if _pid < 0:
		return
	_candado.lock()
	var lineas: PackedStringArray = _cola
	_cola = PackedStringArray()
	var fin: bool = _fin_de_tubo
	_candado.unlock()
	for linea: String in lineas:
		_interpretar(linea)
	if fin and _pid >= 0 and not OS.is_process_running(_pid):
		var estaba: bool = _esta_listo or ocupado
		_esta_listo = false
		ocupado = false
		if estaba:
			caido.emit()


func _leer() -> void:
	while true:
		var linea: String = _tubo.get_line()
		if linea.is_empty() and _tubo.get_error() != OK:
			break
		_candado.lock()
		_cola.append(linea)
		_candado.unlock()
	_candado.lock()
	_fin_de_tubo = true
	_candado.unlock()


func _enviar(texto: String) -> void:
	if _tubo == null or _fin_de_tubo:
		return
	_tubo.store_string(texto + "\n")
	_tubo.flush()


func _interpretar(linea: String) -> void:
	var texto: String = linea.strip_edges()
	if texto.begins_with("info string "):
		if ocupado and _descartar == 0:
			aviso.emit(texto.substr(12))
	elif texto.begins_with("info "):
		if not ocupado or _descartar > 0:
			return
		var datos: Dictionary = leer_info(texto)
		if datos.has("pv"):
			info.emit(datos)
	elif texto.begins_with("bestmove"):
		var partes: PackedStringArray = texto.split(" ", false)
		if _descartar > 0:
			_descartar -= 1
			if not _pendiente.is_empty():
				var orden: String = _pendiente
				_pendiente = ""
				_enviar(orden)
			return
		ocupado = false
		mejor_jugada.emit(partes[1] if partes.size() > 1 else "")
	elif texto.begins_with("id name "):
		nombre = texto.substr(8)
	elif texto == "readyok":
		if not _esta_listo:
			_esta_listo = true
			listo.emit()


## Convierte una linea "info ..." del motor en un diccionario.
static func leer_info(linea: String) -> Dictionary:
	var partes: PackedStringArray = linea.split(" ", false)
	var datos: Dictionary = {"multipv": 1, "cota": ""}
	var i: int = 1
	while i < partes.size():
		var clave: String = partes[i]
		if clave == "depth" and i + 1 < partes.size():
			datos["profundidad"] = partes[i + 1].to_int()
			i += 2
		elif clave == "multipv" and i + 1 < partes.size():
			datos["multipv"] = partes[i + 1].to_int()
			i += 2
		elif clave == "nodes" and i + 1 < partes.size():
			datos["nodos"] = partes[i + 1].to_int()
			i += 2
		elif clave == "score" and i + 2 < partes.size():
			datos[partes[i + 1]] = partes[i + 2].to_int()
			i += 3
		elif clave == "lowerbound":
			datos["cota"] = "inferior"
			i += 1
		elif clave == "upperbound":
			datos["cota"] = "superior"
			i += 1
		elif clave == "pv":
			datos["pv"] = partes.slice(i + 1)
			break
		elif clave == "string":
			break
		else:
			i += 1
	return datos
