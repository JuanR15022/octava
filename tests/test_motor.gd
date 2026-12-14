extends RefCounted
## Cliente UCI y analizador contra el Stockfish real. Se saltan si no esta instalado.

const RUTA: String = "res://motores/stockfish/bin/stockfish.exe"


func _motor() -> MotorUci:
	var ruta: String = ProjectSettings.globalize_path(RUTA)
	if not FileAccess.file_exists(ruta):
		print("  (saltada: falta ", RUTA, ")")
		return null
	var motor: MotorUci = MotorUci.new()
	if not motor.iniciar(ruta):
		return null
	motor.opcion("Threads", 1)
	motor.opcion("Hash", 16)
	return motor


## Espera hasta que "condicion" sea cierta, repartiendo lo que diga el motor. Falso si se acaba el tiempo.
func _esperar(arbol: SceneTree, motor: MotorUci, condicion: Callable, limite_ms: int = 20000) -> bool:
	var inicio: int = Time.get_ticks_msec()
	while not condicion.call():
		if Time.get_ticks_msec() - inicio > limite_ms:
			return false
		motor.procesar()
		await arbol.process_frame
	return true


func test_leer_info(_arbol: SceneTree) -> String:
	var datos: Dictionary = MotorUci.leer_info(
		"info depth 12 seldepth 18 multipv 2 score cp -35 nodes 12345 nps 900000 time 13 pv e7e5 g1f3 b8c6")
	if datos.get("profundidad") != 12 or datos.get("multipv") != 2 or datos.get("cp") != -35 or datos.get("nodos") != 12345:
		return "numeros mal leidos: %s" % str(datos)
	if datos.get("pv") != PackedStringArray(["e7e5", "g1f3", "b8c6"]):
		return "linea mal leida: %s" % str(datos.get("pv"))
	var mate: Dictionary = MotorUci.leer_info("info depth 5 score mate -3 upperbound nodes 10 pv a1a2")
	if mate.get("mate") != -3 or mate.has("cp") or mate.get("cota") != "superior":
		return "mate o cota mal leidos: %s" % str(mate)
	if MotorUci.leer_info("info string NNUE evaluation using nn-xyz.nnue").has("pv"):
		return "una linea de texto no trae jugadas"
	return ""


func test_arranca_juega_y_se_cierra(arbol: SceneTree) -> String:
	var motor: MotorUci = _motor()
	if motor == null:
		return ""
	var mejores: Array[String] = []
	var infos: Array[Dictionary] = []
	motor.mejor_jugada.connect(func(uci: String) -> void: mejores.append(uci))
	motor.info.connect(func(datos: Dictionary) -> void: infos.append(datos))
	if not await _esperar(arbol, motor, motor.esta_listo):
		motor.cerrar()
		return "el motor no quedo listo"
	if not motor.nombre.begins_with("Stockfish"):
		motor.cerrar()
		return "nombre inesperado: %s" % motor.nombre
	# Mate en 1: Dh5xf7 (mate del pastor).
	var fen: String = "r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4"
	motor.buscar(fen, PackedStringArray(), "nodes 20000")
	if not await _esperar(arbol, motor, func() -> bool: return not mejores.is_empty()):
		motor.cerrar()
		return "no llego la mejor jugada"
	if mejores[0] != "h5f7" or motor.ocupado:
		motor.cerrar()
		return "deberia encontrar el mate h5f7: %s" % mejores[0]
	if infos.is_empty() or infos[infos.size() - 1].get("mate") != 1:
		motor.cerrar()
		return "la ultima info deberia decir mate en 1"
	# Buscar mientras busca: la primera respuesta se descarta y llega solo la segunda.
	mejores.clear()
	motor.buscar(Posicion.FEN_INICIAL, PackedStringArray(), "infinite")
	motor.buscar(Posicion.FEN_INICIAL, PackedStringArray(["e2e4", "e7e5"]), "infinite")
	motor.buscar(fen, PackedStringArray(), "nodes 20000")
	if not await _esperar(arbol, motor, func() -> bool: return not mejores.is_empty()):
		motor.cerrar()
		return "no llego la respuesta tras cortar una busqueda"
	await arbol.create_timer(0.2).timeout
	motor.procesar()
	if mejores != ["h5f7"] or motor.ocupado:
		motor.cerrar()
		return "tras cortar busquedas solo debe llegar la ultima: %s" % str(mejores)
	var pid: int = motor._pid
	motor.cerrar()
	if OS.is_process_running(pid) or motor.vivo():
		return "el motor siguio vivo despues de cerrar"
	return ""


func test_niveles_juegan_legal(arbol: SceneTree) -> String:
	var motor: MotorUci = _motor()
	if motor == null:
		return ""
	await _esperar(arbol, motor, motor.esta_listo)
	var candidatas: Dictionary = {}
	var mejores: Array[String] = []
	motor.info.connect(func(datos: Dictionary) -> void:
		var candidata: Dictionary = {"uci": (datos["pv"] as PackedStringArray)[0]}
		if datos.has("mate"):
			candidata["mate"] = datos["mate"]
		else:
			candidata["cp"] = datos.get("cp", 0)
		candidatas[datos["multipv"]] = candidata)
	motor.mejor_jugada.connect(func(uci: String) -> void: mejores.append(uci))
	var azar: RandomNumberGenerator = RandomNumberGenerator.new()
	azar.seed = 3
	for nivel: int in [1, 3, 4, 10]:
		var partida: Partida = Partida.nueva()
		Nivel.configurar(motor, nivel)
		motor.nueva_partida()
		for medio: int in 6:
			candidatas.clear()
			mejores.clear()
			var ucis: PackedStringArray = PackedStringArray()
			var p: Posicion = Posicion.inicial()
			for j: int in partida.jugadas:
				ucis.append(Notacion.uci(p, j))
				p.hacer(j)
			var limites: String = Nivel.limites(nivel)
			if limites.begins_with("movetime"):
				limites = "movetime 60"
			motor.buscar(partida.fen_inicial, ucis, limites)
			if not await _esperar(arbol, motor, func() -> bool: return not mejores.is_empty()):
				motor.cerrar()
				return "nivel %d no respondio" % nivel
			var uci: String = mejores[0]
			var d: Dictionary = Nivel.datos(nivel)
			if d.has("candidatas"):
				var lista: Array[Dictionary] = []
				for clave: Variant in candidatas:
					lista.append(candidatas[clave])
				if lista.size() < 2:
					motor.cerrar()
					return "nivel %d deberia recibir varias candidatas, llegaron %d" % [nivel, lista.size()]
				uci = Nivel.elegir(lista, int(d["ruido_cp"]), azar)
			if not partida.jugar_uci(uci):
				motor.cerrar()
				return "nivel %d propuso una jugada ilegal: %s" % [nivel, uci]
	motor.cerrar()
	return ""


func test_analiza_una_partida(arbol: SceneTree) -> String:
	var motor: MotorUci = _motor()
	if motor == null:
		return ""
	await _esperar(arbol, motor, motor.esta_listo)
	var partida: Partida = Partida.nueva()
	for san: String in "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7".split(" "):
		partida.jugar_san(san)
	var informes: Array[Dictionary] = []
	var avances: Array[int] = []
	var analizador: Analizador = Analizador.new()
	analizador.nodos = 60000
	analizador.terminado.connect(func(informe: Dictionary) -> void: informes.append(informe))
	analizador.progreso.connect(func(hecho: int, _total: int) -> void: avances.append(hecho))
	analizador.iniciar(partida, motor)
	if not await _esperar(arbol, motor, func() -> bool: return not informes.is_empty(), 60000):
		motor.cerrar()
		return "el analisis no termino"
	motor.cerrar()
	var informe: Dictionary = informes[0]
	var jugadas: Array = informe["jugadas"]
	var curva: PackedFloat64Array = informe["curva_blancas"]
	var precision: PackedFloat64Array = informe["precision"]
	if jugadas.size() != 7 or curva.size() != 8 or avances.size() != 7:
		return "tamanos inesperados: %d jugadas, %d puntos, %d avances" % [jugadas.size(), curva.size(), avances.size()]
	# 3...Cf6?? permite el mate: error grave, y la mejor era otra.
	var regalo: Dictionary = jugadas[5]
	if regalo["clase"] != Medida.Clase.ERROR_GRAVE or regalo["san"] != "Nf6" or regalo["mejor_san"] == "Nf6":
		return "3...Cf6 deberia ser error grave: %s" % str(regalo)
	var mate: Dictionary = jugadas[6]
	if mate["clase"] != Medida.Clase.MEJOR or mate["san"] != "Qxf7#" or curva[7] != 100.0:
		return "4.Dxf7# es la mejor y deja 100 %% a las blancas: %s" % str(mate)
	if (jugadas[0] as Dictionary)["clase"] != Medida.Clase.LIBRO or (jugadas[1] as Dictionary)["clase"] != Medida.Clase.LIBRO:
		return "1.e4 e5 son jugadas de libro: %s" % str(jugadas[0])
	if precision[0] <= precision[1] or precision[1] > 90.0 or precision[0] < 50.0:
		return "las blancas deben salir mas precisas que las negras: %s" % str(precision)
	if int((informe["cuenta"] as Array)[1].get(Medida.Clase.ERROR_GRAVE, 0)) != 1:
		return "la cuenta de las negras debe tener un error grave"
	return ""


func test_informe_interrumpe_el_calculo_cancelado(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva()
	partida.jugar_san("e4")
	partida.jugar_san("e5")
	var evaluaciones: Array[Dictionary] = [
		{"cp": 0, "mejor": "e2e4", "pv": PackedStringArray()},
		{"cp": 0, "mejor": "e7e5", "pv": PackedStringArray()},
		{"cp": 0, "mejor": "", "pv": PackedStringArray()},
	]
	var consultas: Array[int] = [0]
	var vigente: Callable = func() -> bool:
		consultas[0] += 1
		return consultas[0] < 2
	var informe: Dictionary = Analizador._informe(partida, PackedStringArray(["e2e4", "e7e5"]), evaluaciones, 1000, vigente)
	return "" if informe.is_empty() and consultas[0] == 2 else "un informe cancelado debe interrumpir el cálculo entre jugadas"


func test_informe_reconoce_final_con_cinco_piezas_menores(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva("4k3/2p2p2/2n3n1/8/8/2N1B1N1/2P2P2/4K3 w - - 0 1")
	if not partida.jugar_uci("c3b1"):
		return "la jugada de la posición de prueba debe ser legal"
	var evaluaciones: Array[Dictionary] = [
		{"cp": 300, "mejor": "e3d4", "pv": PackedStringArray()},
		{"cp": 300, "mejor": "", "pv": PackedStringArray()},
	]
	var informe: Dictionary = Analizador._informe(partida, PackedStringArray(["c3b1"]), evaluaciones, 1000, func() -> bool: return true)
	var fases: Array = informe["fases"]
	return "" if fases[0]["final"] == 1 and fases[0]["apertura"] == 0 else "un final importado debe contar como final desde su primera jugada"
