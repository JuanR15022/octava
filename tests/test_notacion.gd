extends RefCounted
## SAN, UCI y PGN.


func test_desambiguacion(_arbol: SceneTree) -> String:
	var caballos: Posicion = Posicion.desde_fen("4k3/8/8/8/8/8/8/KN3N2 w - - 0 1")
	var j: int = Notacion.de_san(caballos, "Nbd2")
	if j == Posicion.JUGADA_NULA or Notacion.san(caballos, j) != "Nbd2":
		return "dos caballos a d2 deberian distinguirse por columna"
	if Notacion.de_san(caballos, "Nd2") != Posicion.JUGADA_NULA:
		return "Nd2 es ambiguo y no deberia aceptarse"
	if Notacion.san(caballos, j, Notacion.LETRAS_ES) != "Cbd2":
		return "en letras espanolas deberia ser Cbd2"
	var torres: Posicion = Posicion.desde_fen("4k3/8/8/R7/8/8/8/R3K3 w - - 0 1")
	var subir: int = Notacion.de_san(torres, "R1a3")
	if subir == Posicion.JUGADA_NULA or Notacion.san(torres, subir) != "R1a3":
		return "dos torres en la misma columna deberian distinguirse por fila"
	# Damas en a1, a4 y g4: las tres llegan a d1, y dos comparten columna y dos comparten fila.
	var doble: Posicion = Posicion.desde_fen("8/7k/8/8/Q5Q1/8/8/Q3K3 w - - 0 1")
	var a4_d1: int = Posicion.jugada(Posicion.casilla_de("a4"), Posicion.casilla_de("d1"))
	if not doble.es_legal(a4_d1):
		return "la jugada Da4-d1 deberia ser legal"
	if Notacion.san(doble, a4_d1) != "Qa4d1":
		return "con damas en a1, a4 y g4 hacia d1 hace falta la casilla completa: %s" % Notacion.san(doble, a4_d1)
	if Notacion.de_san(doble, "Qa4d1") != a4_d1:
		return "no se lee Qa4d1"
	return ""


func test_san_tolerante_y_jaques(_arbol: SceneTree) -> String:
	var p: Posicion = Posicion.inicial()
	if Notacion.de_san(p, "Nf3!?") == Posicion.JUGADA_NULA or Notacion.de_san(p, "Ngf3") == Posicion.JUGADA_NULA:
		return "deberia tolerar adornos y desambiguacion de mas"
	if Notacion.de_san(p, "Nf6") != Posicion.JUGADA_NULA or Notacion.de_san(p, "Ke2") != Posicion.JUGADA_NULA:
		return "acepta jugadas ilegales"
	if Notacion.de_san(p, "bxc3") != Posicion.JUGADA_NULA:
		return "un peon no puede capturar donde no hay nada"
	var jaque: Posicion = Posicion.desde_fen("4k3/8/8/8/8/8/8/R3K3 w - - 0 1")
	if Notacion.san(jaque, Notacion.de_san(jaque, "Ra8")) != "Ra8+":
		return "falta el signo de jaque"
	# Alfil y peon de la columna b: "Bxc3" es alfil, "bxc3" es peon.
	var alfil_peon: Posicion = Posicion.desde_fen("4k3/8/8/4B3/8/2n5/1P6/4K3 w - - 0 1")
	var con_alfil: int = Notacion.de_san(alfil_peon, "Bxc3")
	var con_peon: int = Notacion.de_san(alfil_peon, "bxc3")
	if con_alfil == Posicion.JUGADA_NULA or con_peon == Posicion.JUGADA_NULA or con_alfil == con_peon:
		return "no distingue Bxc3 (alfil) de bxc3 (peon)"
	return ""


func test_uci(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva()
	for texto: String in ["e2e4", "d7d5", "e4d5", "g8f6", "f1b5", "c7c6", "d5c6", "d8d7", "c6b7", "d7b5"]:
		if not partida.jugar_uci(texto):
			return "no se pudo jugar %s" % texto
	var corona: int = Notacion.de_uci(partida.posicion, "b7a8n")
	if corona == Posicion.JUGADA_NULA or Posicion.promocion_de(corona) != Posicion.CABALLO:
		return "no se lee la promocion en UCI"
	if Notacion.uci(partida.posicion, corona) != "b7a8n":
		return "no se escribe la promocion en UCI"
	if Notacion.de_uci(partida.posicion, "b7a8") != Posicion.JUGADA_NULA:
		return "una promocion sin pieza no es valida"
	return ""


func test_pgn_ida_y_vuelta(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva()
	partida.etiquetas = {"Event": "Prueba \"con comillas\"", "White": "Juan", "Black": "Octava", "TimeControl": "300+3"}
	var sans: String = "e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5 Bb3 d6 c3 O-O h3 Nb8 d4 Nbd7"
	for san: String in sans.split(" "):
		if not partida.jugar_san(san):
			return "no se pudo jugar %s" % san
	partida.comentarios[0] = Reloj.texto_pgn(298000)
	partida.comentarios[1] = "[%clk 0:04:57] [%eval 0.21]"
	partida.rendirse(Posicion.NEGRO)
	var texto: String = Pgn.exportar(partida)
	for linea: String in texto.split("\n"):
		if linea.length() > 80 and not linea.begins_with("["):
			return "linea de jugadas de mas de 80 caracteres"
	var leido: Dictionary = Pgn.importar(texto)
	if not (leido["errores"] as PackedStringArray).is_empty() or (leido["partidas"] as Array).size() != 1:
		return "el PGN exportado no se pudo leer: %s" % str(leido["errores"])
	var otra: Partida = leido["partidas"][0]
	if otra.jugadas != partida.jugadas or otra.resultado != "1-0":
		return "las jugadas o el resultado cambiaron al guardar y leer"
	if otra.etiquetas.get("Event") != "Prueba \"con comillas\"" or otra.etiquetas.get("TimeControl") != "300+3":
		return "las etiquetas no sobrevivieron: %s" % str(otra.etiquetas)
	if otra.comentarios.get(0) != "[%clk 0:04:58]" or otra.comentarios.get(1) != "[%clk 0:04:57] [%eval 0.21]":
		return "los comentarios de reloj no sobrevivieron: %s" % str(otra.comentarios)
	return ""


func test_pgn_real_con_variantes_y_varias_partidas(_arbol: SceneTree) -> String:
	var texto: String = "[Event \"Casual\"]\n[White \"A\"]\n[Black \"B\"]\n[Result \"1/2-1/2\"]\n\n" \
		+ "1. e4 {la mejor, segun Fischer} e5 2. Nf3 (2. f4 exf4 {gambito (de rey)} 3. Nf3) Nc6 $1 3. Bb5 a6 ; resto\n" \
		+ "4. Ba4 Nf6 5. 0-0 Be7 1/2-1/2\n\n" \
		+ "[Event \"Desde posicion\"]\n[SetUp \"1\"]\n[FEN \"4k3/8/8/8/8/8/4P3/4K3 b - - 0 40\"]\n\n" \
		+ "40... Kd7 41.e4 Kd6 *\n\n[Event \"Rota\"]\n\n1. e4 e5 2. Ke3 *\n"
	var leido: Dictionary = Pgn.importar(texto)
	var partidas: Array = leido["partidas"]
	var errores: PackedStringArray = leido["errores"]
	if partidas.size() != 2 or errores.size() != 1:
		return "esperaba 2 partidas buenas y 1 error; salio %d y %s" % [partidas.size(), str(errores)]
	var primera: Partida = partidas[0]
	if " ".join(primera.sans) != "e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7" or primera.resultado != "1/2-1/2":
		return "primera partida mal leida: %s" % " ".join(primera.sans)
	if primera.comentarios.get(0) != "la mejor, segun Fischer":
		return "no se guardo el comentario"
	var segunda: Partida = partidas[1]
	if " ".join(segunda.sans) != "Kd7 e4 Kd6" or segunda.terminada():
		return "segunda partida mal leida: %s" % " ".join(segunda.sans)
	var salida: String = Pgn.exportar(segunda)
	if not "40... Kd7 41. e4 Kd6 *" in salida or not "[FEN \"4k3/8/8/8/8/8/4P3/4K3 b - - 0 40\"]" in salida:
		return "exportar desde posicion con negras mal: %s" % salida
	return ""
