extends RefCounted
## Segunda red para las reglas: se juegan partidas al azar y en cada posicion se comparan nuestras jugadas legales con
## las de Stockfish ("go perft 1"). Si Stockfish no esta instalado (tools/instalar_motores.sh), la prueba se salta.

const RUTA: String = "res://motores/stockfish/bin/stockfish.exe"


func test_mismas_jugadas_que_stockfish(_arbol: SceneTree) -> String:
	var ruta: String = ProjectSettings.globalize_path(RUTA)
	if not FileAccess.file_exists(ruta):
		print("  (saltada: falta ", RUTA, ")")
		return ""
	var proceso: Dictionary = OS.execute_with_pipe(ruta, PackedStringArray(), true)
	if proceso.is_empty():
		return "no se pudo arrancar Stockfish"
	var tubo: FileAccess = proceso["stdio"]
	var pid: int = proceso["pid"]
	tubo.store_string("uci\nsetoption name UCI_Chess960 value true\nisready\n")
	tubo.flush()
	if not _esperar(tubo, "readyok"):
		OS.kill(pid)
		return "Stockfish no respondio readyok"
	var largo: bool = OS.has_environment("OCTAVA_LARGO")
	var partidas: int = 300 if largo else 40
	var azar: RandomNumberGenerator = RandomNumberGenerator.new()
	azar.seed = 20261209
	var posiciones: int = 0
	var error: String = ""
	for n: int in partidas:
		# La mitad, ajedrez clasico; la otra mitad, posiciones iniciales de Chess960.
		var fen: String = Posicion.FEN_INICIAL if n % 2 == 0 else Ajedrez960.fen(azar.randi_range(0, 959))
		var p: Posicion = Posicion.desde_fen(fen)
		p.ajedrez960 = true
		for medio: int in 120:
			var legales: PackedInt32Array = p.legales()
			var nuestras: PackedStringArray = PackedStringArray()
			for j: int in legales:
				nuestras.append(Notacion.uci(p, j))
			nuestras.sort()
			tubo.store_string("position fen %s\ngo perft 1\n" % p.fen())
			tubo.flush()
			var suyas: PackedStringArray = _leer_perft(tubo)
			posiciones += 1
			if nuestras != suyas:
				error = "difieren en '%s': nosotros %s | Stockfish %s" % [p.fen(), ",".join(nuestras), ",".join(suyas)]
				break
			if legales.is_empty() or p.medio_reloj >= 100 or p.material_insuficiente():
				break
			# Se prefieren capturas, enroques y promociones para llegar a posiciones raras.
			var especiales: PackedInt32Array = PackedInt32Array()
			for j: int in legales:
				if Posicion.marca_de(j) >= Posicion.AL_PASO or Posicion.promocion_de(j) != 0:
					especiales.append(j)
			if not especiales.is_empty() and azar.randf() < 0.5:
				p.hacer(especiales[azar.randi_range(0, especiales.size() - 1)])
			else:
				p.hacer(legales[azar.randi_range(0, legales.size() - 1)])
		if not error.is_empty():
			break
	tubo.store_string("quit\n")
	tubo.flush()
	OS.kill(pid)
	print("  Comparadas ", posiciones, " posiciones con Stockfish")
	return error


func _esperar(tubo: FileAccess, texto: String) -> bool:
	for i: int in 2000:
		var linea: String = tubo.get_line()
		if linea.strip_edges() == texto:
			return true
		if tubo.get_error() != OK:
			return false
	return false


func _leer_perft(tubo: FileAccess) -> PackedStringArray:
	var jugadas: PackedStringArray = PackedStringArray()
	for i: int in 400:
		var linea: String = tubo.get_line().strip_edges()
		if linea.begins_with("Nodes searched"):
			break
		if tubo.get_error() != OK:
			break
		var dos_puntos: int = linea.find(":")
		if dos_puntos >= 4 and dos_puntos <= 5:
			jugadas.append(linea.substr(0, dos_puntos))
	jugadas.sort()
	return jugadas
