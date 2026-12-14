extends RefCounted
## Perft: contar todas las partidas posibles a N jugadas y comparar con los numeros publicados
## (https://www.chessprogramming.org/Perft_Results). Si un numero coincide, el generador de jugadas esta bien.
## Con OCTAVA_LARGO=1 (bash tools/check.sh --largo) se prueban profundidades mayores.

const CASOS: Array[Dictionary] = [
	{"nombre": "inicial", "fen": "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
		"nodos": [20, 400, 8902, 197281], "largo": [4865609]},
	{"nombre": "kiwipete", "fen": "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
		"nodos": [48, 2039, 97862], "largo": [4085603]},
	{"nombre": "posicion 3", "fen": "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
		"nodos": [14, 191, 2812, 43238], "largo": [674624]},
	{"nombre": "posicion 4", "fen": "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
		"nodos": [6, 264, 9467], "largo": [422333]},
	{"nombre": "posicion 5", "fen": "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
		"nodos": [44, 1486, 62379], "largo": [2103487]},
	{"nombre": "posicion 6", "fen": "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10",
		"nodos": [46, 2079, 89890], "largo": [3894594]},
]


func test_perft_posiciones_estandar(_arbol: SceneTree) -> String:
	var largo: bool = OS.has_environment("OCTAVA_LARGO")
	for caso: Dictionary in CASOS:
		var posicion: Posicion = Posicion.desde_fen(caso["fen"])
		if posicion == null:
			return "FEN no cargo: %s" % caso["nombre"]
		var esperados: Array = (caso["nodos"] as Array).duplicate()
		if largo:
			esperados.append_array(caso["largo"])
		var fen_antes: String = posicion.fen()
		for i: int in esperados.size():
			var nodos: int = posicion.perft(i + 1)
			if nodos != esperados[i]:
				return "%s profundidad %d: salio %d, se esperaba %d" % [caso["nombre"], i + 1, nodos, esperados[i]]
		if posicion.fen() != fen_antes:
			return "%s: la posicion cambio despues de perft (deshacer falla)" % caso["nombre"]
	return ""
