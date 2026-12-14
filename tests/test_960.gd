extends RefCounted
## Chess960: posiciones iniciales y enroques raros.


func test_las_960_posiciones(_arbol: SceneTree) -> String:
	if Ajedrez960.fila(518) != "RNBQKBNR":
		return "la 518 deberia ser la clasica: %s" % Ajedrez960.fila(518)
	if Ajedrez960.fila(0) != "BBQNNRKR" or Ajedrez960.fila(959) != "RKRNNQBB":
		return "extremos de la numeracion mal: %s %s" % [Ajedrez960.fila(0), Ajedrez960.fila(959)]
	var vistas: Dictionary = {}
	for numero: int in 960:
		var fila: String = Ajedrez960.fila(numero)
		if fila.length() != 8 or vistas.has(fila):
			return "posicion %d repetida o incompleta: %s" % [numero, fila]
		vistas[fila] = true
		var rey: int = fila.find("K")
		if not (fila.find("R") < rey and rey < fila.rfind("R")):
			return "posicion %d: el rey no esta entre las torres" % numero
		if (fila.find("B") + fila.rfind("B")) % 2 == 0:
			return "posicion %d: alfiles del mismo color" % numero
		var p: Posicion = Posicion.desde_fen(Ajedrez960.fen(numero))
		if p == null or p.torres_enroque.has(-1) or p.legales().size() < 18:
			return "posicion %d: FEN no carga con sus cuatro enroques" % numero
	var clasica: Posicion = Posicion.desde_fen(Ajedrez960.fen(518))
	if clasica.ajedrez960 or clasica.fen() != Posicion.FEN_INICIAL:
		return "la 518 escrita con letras debe leerse como ajedrez clasico: %s" % clasica.fen()
	return ""


func test_enroque_con_rey_en_b1(_arbol: SceneTree) -> String:
	var fen: String = "4k3/8/8/8/8/8/8/RK5R w HA - 0 1"
	var p: Posicion = Posicion.desde_fen(fen)
	if p == null or not p.ajedrez960:
		return "no cargo la posicion de Chess960"
	var largo: int = Notacion.de_san(p, "O-O-O")
	var corto: int = Notacion.de_san(p, "O-O")
	if largo == Posicion.JUGADA_NULA or corto == Posicion.JUGADA_NULA:
		return "deberian ser legales los dos enroques"
	if Notacion.uci(p, largo) != "b1a1" or Notacion.uci(p, corto) != "b1h1":
		return "en Chess960 el enroque en UCI es rey a torre: %s %s" % [Notacion.uci(p, largo), Notacion.uci(p, corto)]
	p.hacer(largo)
	if p.pieza(2) != Posicion.REY or p.pieza(3) != Posicion.TORRE or p.pieza(0) != 0 or p.pieza(1) != 0:
		return "enroque largo: rey a c1 y torre a d1; quedo %s" % p.fen()
	p.deshacer()
	p.hacer(corto)
	if p.pieza(6) != Posicion.REY or p.pieza(5) != Posicion.TORRE or p.pieza(7) != 0 or p.pieza(1) != 0:
		return "enroque corto: rey a g1 y torre a f1; quedo %s" % p.fen()
	p.deshacer()
	if p.fen() != fen:
		return "deshacer no restauro: %s" % p.fen()
	return ""


func test_enroque_donde_el_rey_no_se_mueve(_arbol: SceneTree) -> String:
	# Rey en g1 y torre en h1: el enroque corto solo mueve la torre a f1.
	var p: Posicion = Posicion.desde_fen("4k3/8/8/8/8/8/8/6KR w H - 0 1")
	var corto: int = Notacion.de_san(p, "O-O")
	if corto == Posicion.JUGADA_NULA:
		return "el enroque deberia ser legal"
	p.hacer(corto)
	if p.pieza(6) != Posicion.REY or p.pieza(5) != Posicion.TORRE or p.pieza(7) != 0:
		return "quedo %s" % p.fen()
	p.deshacer()
	# Con f1 ocupada no se puede.
	var tapado: Posicion = Posicion.desde_fen("4k3/8/8/8/8/8/8/5NKR w H - 0 1")
	if Notacion.de_san(tapado, "O-O") != Posicion.JUGADA_NULA:
		return "no se puede enrocar con f1 ocupada"
	# Torre que al irse destapa un jaque por la primera fila: ilegal.
	var destapa: Posicion = Posicion.desde_fen("4k3/8/8/8/8/8/8/qRK5 w B - 0 1")
	if Notacion.de_san(destapa, "O-O-O") != Posicion.JUGADA_NULA:
		return "el enroque que destapa un jaque de la dama en a1 debe ser ilegal"
	return ""
