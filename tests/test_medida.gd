extends RefCounted
## Formulas de la revision, contra valores calculados a mano.


func _cerca(a: float, b: float, margen: float = 0.01) -> bool:
	return absf(a - b) <= margen


func test_probabilidad_de_ganar(_arbol: SceneTree) -> String:
	if not _cerca(Medida.ganar_cp(0), 50.0):
		return "con 0 centipeones son 50 %%: %f" % Medida.ganar_cp(0)
	# 50 + 50 * (2 / (1 + e^(-0.368208)) - 1) = 59.10
	if not _cerca(Medida.ganar_cp(100), 59.10, 0.02):
		return "con +100 son 59.10 %%: %f" % Medida.ganar_cp(100)
	if not _cerca(Medida.ganar_cp(100) + Medida.ganar_cp(-100), 100.0):
		return "la curva debe ser simetrica"
	if Medida.ganar_cp(5000) != Medida.ganar_cp(1000) or Medida.ganar_cp(1000) > 98.0:
		return "la evaluacion se limita a +-1000"
	if Medida.ganar({"mate": 3}) != 100.0 or Medida.ganar({"mate": -2}) != 0.0 or not _cerca(Medida.ganar({"cp": 0}), 50.0):
		return "mate a favor 100, en contra 0"
	return ""


func test_precision_de_una_jugada(_arbol: SceneTree) -> String:
	if Medida.precision_jugada(50.0, 50.0) != 100.0 or Medida.precision_jugada(40.0, 60.0) != 100.0:
		return "no perder nada es 100"
	# 103.16681 * e^(-0.0435442 * 10) - 3.16692 + 1 = 64.58
	if not _cerca(Medida.precision_jugada(60.0, 50.0), 64.58, 0.05):
		return "perder 10 puntos da 64.58: %f" % Medida.precision_jugada(60.0, 50.0)
	if Medida.precision_jugada(100.0, 0.0) > 0.01:
		return "perderlo todo da 0: %f" % Medida.precision_jugada(100.0, 0.0)
	return ""


func test_clases(_arbol: SceneTree) -> String:
	var casos: Array = [[0.0, false, Medida.Clase.MEJOR], [0.15, true, Medida.Clase.MEJOR],
		[0.02, false, Medida.Clase.EXCELENTE], [0.05, false, Medida.Clase.BUENA],
		[0.051, false, Medida.Clase.IMPRECISION], [0.10, false, Medida.Clase.IMPRECISION],
		[0.2, false, Medida.Clase.ERROR], [0.21, false, Medida.Clase.ERROR_GRAVE]]
	for caso: Array in casos:
		if Medida.clase_por_perdida(caso[0], caso[1]) != caso[2]:
			return "perdida %f deberia ser %s" % [caso[0], Medida.CLAVES[caso[2]]]
	return ""


func test_clases_especiales(_arbol: SceneTree) -> String:
	var base: Dictionary = {"perdida": 0.0, "es_la_mejor": true, "ganar_antes": 60.0, "ganar_despues": 60.0, "ganar_segunda": 58.0}
	var casos: Array = [
		[{"libro": true, "sacrificio": true}, Medida.Clase.LIBRO, "el libro manda sobre lo demas"],
		[{"forzada": true, "ganar_segunda": -1.0}, Medida.Clase.FORZADA, "una sola legal es forzada"],
		[{"sacrificio": true}, Medida.Clase.BRILLANTE, "sacrificio bueno"],
		[{"sacrificio": true, "ganar_antes": 98.0, "ganar_despues": 98.0, "ganar_segunda": 97.0}, Medida.Clase.MEJOR, "ya ganado no es brillante"],
		[{"sacrificio": true, "ganar_antes": 40.0, "ganar_despues": 40.0}, Medida.Clase.MEJOR, "si queda peor no es brillante"],
		[{"sacrificio": true, "es_la_mejor": false, "perdida": 0.05}, Medida.Clase.BUENA, "sacrificio que pierde mucho no es brillante"],
		[{"ganar_segunda": 45.0}, Medida.Clase.GRAN_JUGADA, "la unica que sostiene"],
		[{"ganar_segunda": 45.0, "recaptura": true}, Medida.Clase.MEJOR, "retomar no es gran jugada"],
		[{"ganar_segunda": 45.0, "mate_directo": true}, Medida.Clase.MEJOR, "un mate en una no es gran jugada"],
		[{"ganar_segunda": 51.0}, Medida.Clase.MEJOR, "si habia otra casi igual es solo la mejor"],
		[{"es_la_mejor": false, "perdida": 0.25, "perdida_rival": 0.3, "ganar_antes": 80.0, "ganar_despues": 55.0},
			Medida.Clase.OPORTUNIDAD_PERDIDA, "no castigar el error del rival"],
		[{"es_la_mejor": false, "perdida": 0.25, "perdida_rival": 0.3, "ganar_antes": 60.0, "ganar_despues": 35.0},
			Medida.Clase.ERROR_GRAVE, "si ademas queda perdiendo es error grave"],
		[{"es_la_mejor": false, "perdida": 0.25, "perdida_rival": 0.01, "ganar_antes": 80.0, "ganar_despues": 55.0},
			Medida.Clase.ERROR_GRAVE, "sin fallo previo del rival es error grave"],
	]
	for caso: Array in casos:
		var d: Dictionary = base.duplicate()
		d.merge(caso[0], true)
		if Medida.clasificar(d) != caso[1]:
			return "%s: salio %s" % [caso[2], Medida.CLAVES[Medida.clasificar(d)]]
	return ""


func test_sacrificio_siguiendo_la_linea(_arbol: SceneTree) -> String:
	# La torre toma un caballo defendido por un peon y no hay como retomar: calidad entregada.
	var p: Posicion = Posicion.desde_fen("6k1/5ppp/3p4/4n3/8/8/5PPP/4R1K1 w - - 0 1")
	if not Medida.es_sacrificio(p, Notacion.de_uci(p, "e1e5"), PackedStringArray(["d6e5", "h2h3"])):
		return "torre por caballo sin retomar es sacrificio"
	if Medida.es_sacrificio(p, Notacion.de_uci(p, "e1e5"), PackedStringArray(["d6e5"])):
		return "con la linea corta no se puede afirmar"
	# Cambio de torres: se retoma enseguida, no se entrega nada.
	var q: Posicion = Posicion.desde_fen("3rr1k1/5ppp/8/8/8/8/5PPP/3RR1K1 w - - 0 1")
	if Medida.es_sacrificio(q, Notacion.de_uci(q, "d1d8"), PackedStringArray(["e8d8", "h2h3"])):
		return "un cambio no es sacrificio"
	if Medida.es_sacrificio(q, Notacion.de_uci(q, "h2h3"), PackedStringArray(["h7h6", "g2g3"])):
		return "una jugada tranquila no es sacrificio"
	return ""


func test_precision_de_la_partida(_arbol: SceneTree) -> String:
	var perfecta: PackedFloat64Array = PackedFloat64Array([50, 50, 50, 50, 50, 50, 50])
	var p: PackedFloat64Array = Medida.precision_partida(perfecta)
	if not _cerca(p[0], 100.0) or not _cerca(p[1], 100.0):
		return "una partida sin perdidas es 100 y 100: %s" % str(p)
	# Las blancas regalan 30 puntos en su segunda jugada; las negras no fallan.
	var con_error: PackedFloat64Array = PackedFloat64Array([50, 50, 50, 20, 20, 20, 20])
	var q: PackedFloat64Array = Medida.precision_partida(con_error)
	if not _cerca(q[1], 100.0) or q[0] >= 80.0 or q[0] <= 20.0:
		return "el error debe bajar solo a las blancas: %s" % str(q)
	# Mismo error visto desde las negras cuando empiezan ellas.
	var espejo: PackedFloat64Array = PackedFloat64Array([50, 50, 50, 80, 80, 80, 80])
	var r: PackedFloat64Array = Medida.precision_partida(espejo, false)
	if not _cerca(r[0], q[1]) or not _cerca(r[1], q[0]):
		return "la cuenta debe ser simetrica por color: %s contra %s" % [str(r), str(q)]
	var vacia: PackedFloat64Array = Medida.precision_partida(PackedFloat64Array([50]))
	if vacia[0] != -1.0 or vacia[1] != -1.0:
		return "sin jugadas no hay precision"
	var solo_blancas: PackedFloat64Array = Medida.precision_partida(PackedFloat64Array([50, 50]))
	if solo_blancas[1] != -1.0 or not _cerca(solo_blancas[0], 100.0):
		return "con una jugada solo hay precision de blancas: %s" % str(solo_blancas)
	return ""


func test_el_bot_elige_con_ruido(_arbol: SceneTree) -> String:
	var azar: RandomNumberGenerator = RandomNumberGenerator.new()
	azar.seed = 7
	var candidatas: Array[Dictionary] = [{"uci": "e2e4", "cp": 40}, {"uci": "a2a3", "cp": -60}, {"uci": "g2g4", "cp": -200}]
	var veces: Dictionary = {}
	for i: int in 400:
		var uci: String = Nivel.elegir(candidatas, 0, azar)
		veces[uci] = int(veces.get(uci, 0)) + 1
	if veces.get("e2e4", 0) != 400:
		return "sin ruido siempre juega la mejor"
	veces = {}
	for i: int in 2000:
		var uci: String = Nivel.elegir(candidatas, 150, azar)
		veces[uci] = int(veces.get(uci, 0)) + 1
	if not (int(veces.get("e2e4", 0)) > int(veces.get("a2a3", 0)) and int(veces.get("a2a3", 0)) > int(veces.get("g2g4", 0)) \
			and int(veces.get("g2g4", 0)) > 0):
		return "con ruido falla a veces, pero prefiere las mejores: %s" % str(veces)
	var con_mate: Array[Dictionary] = [{"uci": "a2a3", "cp": 900}, {"uci": "d1h5", "mate": 1}, {"uci": "g2g4", "mate": -1}]
	for i: int in 200:
		if Nivel.elegir(con_mate, 400, azar) != "d1h5":
			return "si hay mate, lo da"
	var evitar: Array[Dictionary] = [{"uci": "g2g4", "mate": -1}, {"uci": "a2a3", "cp": -500}]
	for i: int in 200:
		if Nivel.elegir(evitar, 100, azar) != "a2a3":
			return "no se mete en un mate si puede evitarlo"
	if Nivel.cuantos() != 10 or Nivel.limites(1) != "nodes 2000" or Nivel.limites(10) != "movetime 1500":
		return "tabla de niveles"
	return ""
