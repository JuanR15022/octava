extends RefCounted
## La logica de "Aprender": repaso espaciado, aperturas con nombre, puzzles, progreso, logros, lecciones, finales
## y el "¿por que?" (hechos primero, frases despues, y un validador que no deja nombrar lo que no esta en los hechos).

const RUTA: String = "user://prueba_aprender.json"


func _claves_csv() -> Dictionary:
	var claves: Dictionary = {}
	for ruta: String in ["res://i18n/textos.csv", "res://i18n/aprender.csv"]:
		var csv: FileAccess = FileAccess.open(ruta, FileAccess.READ)
		while csv != null and not csv.eof_reached():
			var fila: PackedStringArray = csv.get_csv_line()
			if fila.size() >= 3 and not fila[1].is_empty() and not fila[2].is_empty():
				claves[fila[0]] = true
	return claves


func _limpio() -> void:
	Guardado.borrar(RUTA)
	Progreso.reiniciar(RUTA)


func _posicion(sans: String) -> Partida:
	var partida: Partida = Partida.nueva()
	for san: String in sans.split(" ", false):
		if not partida.jugar_san(san):
			return null
	return partida


func test_repaso_espaciado(_arbol: SceneTree) -> String:
	var carta: Dictionary = Repaso.nueva(100)
	if not Repaso.vence(carta, 100):
		return "una carta nueva toca hoy"
	carta = Repaso.calificar(carta, true, 100)
	if int(carta["i"]) != 1 or int(carta["v"]) != 101 or Repaso.vence(carta, 100):
		return "tras el primer acierto vuelve manana"
	carta = Repaso.calificar(carta, true, 101)
	if int(carta["i"]) != 3:
		return "tras el segundo acierto vuelve en 3 dias"
	carta = Repaso.calificar(carta, true, 104)
	if int(carta["i"]) != 8 or int(carta["v"]) != 112:
		return "el tercer acierto estira el intervalo segun la facilidad (esperado 8, fue %d)" % int(carta["i"])
	var facilidad: float = float(carta["f"])
	carta = Repaso.calificar(carta, false, 112)
	if int(carta["i"]) != 1 or int(carta["n"]) != 0 or int(carta["x"]) != 1 or float(carta["f"]) >= facilidad:
		return "un fallo devuelve la carta a manana y la hace mas dificil"
	for i: int in 30:
		carta = Repaso.calificar(carta, false, 113 + i)
	if float(carta["f"]) < Repaso.FACILIDAD_MINIMA:
		return "la facilidad no baja del minimo"
	return ""


func test_aperturas_por_posicion(_arbol: SceneTree) -> String:
	if Aperturas.cuantas() < 3000:
		return "la tabla de aperturas debe traer mas de 3.000 lineas (trae %d)" % Aperturas.cuantas()
	var najdorf: Partida = _posicion("e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6 Be2")
	var hallada: Dictionary = Aperturas.de_partida(najdorf)
	if not str(hallada.get("nombre", "")).contains("Najdorf"):
		return "debe reconocer la Najdorf (dio '%s')" % str(hallada.get("nombre", ""))
	if not str(hallada.get("eco", "")).begins_with("B9"):
		return "la Najdorf es B90-B99"
	# Otro orden de jugadas, misma posicion: mismo nombre.
	var directa: Dictionary = Aperturas.de_posicion(_posicion("e4 e5 Nf3 Nc6 Bc4").posicion)
	var traspuesta: Dictionary = Aperturas.de_posicion(_posicion("Nf3 Nc6 e4 e5 Bc4").posicion)
	if directa.is_empty() or directa.get("nombre") != traspuesta.get("nombre"):
		return "se reconoce por posicion, no por orden de jugadas"
	if not Aperturas.de_partida(Partida.nueva()).is_empty():
		return "la posicion inicial no tiene nombre"
	var rara: Partida = _posicion("a4 h5 Ra3 Rh6")
	if int(Aperturas.de_partida(rara).get("jugadas_de_libro", 0)) > 2:
		return "una partida rara sale pronto del libro"
	return ""


func test_aperturas_con_idea(_arbol: SceneTree) -> String:
	var claves: Dictionary = _claves_csv()
	var vistas: Dictionary = {}
	if AperturasIdeas.LISTA.size() < 60:
		return "deben ser al menos 60 aperturas con idea"
	for apertura: Dictionary in AperturasIdeas.LISTA:
		var clave: String = apertura["clave"]
		if vistas.has(clave):
			return "clave repetida: " + clave
		vistas[clave] = true
		var partida: Partida = _posicion(str(apertura["linea"]))
		if partida == null:
			return "linea ilegal en " + clave
		var hallada: Dictionary = Aperturas.de_partida(partida)
		if str(hallada.get("nombre", "")) != str(apertura["nombre"]):
			return "%s: la tabla la llama '%s'" % [clave, str(hallada.get("nombre", ""))]
		if str(AperturasIdeas.para(str(apertura["nombre"])).get("clave", "")) != clave:
			return "%s no se encuentra por su nombre" % clave
		for sufijo: String in ["_N", "_I"]:
			if not claves.has("AP_" + clave.to_upper() + sufijo):
				return "falta el texto AP_%s%s" % [clave.to_upper(), sufijo]
	if str(AperturasIdeas.para("Sicilian Defense: Kan Variation").get("clave", "")) != "siciliana":
		return "una variante sin idea propia usa la de su familia"
	if str(AperturasIdeas.para("Sicilian Defense: Najdorf Variation, English Attack").get("clave", "")) != "najdorf":
		return "una sublinea usa la idea mas cercana"
	return ""


func test_nombres_de_apertura_en_espanol(_arbol: SceneTree) -> String:
	var antes: String = TranslationServer.get_locale()
	TranslationServer.set_locale("es")
	var motivo: String = ""
	if Aperturas.nombre_visible("Sicilian Defense: Najdorf Variation") != "Siciliana Najdorf":
		motivo = "nombre curado entero: " + Aperturas.nombre_visible("Sicilian Defense: Najdorf Variation")
	elif Aperturas.nombre_visible("French Defense: Winawer Variation, Advance Variation") != "Francesa Winawer, Variante del Avance" \
			and Aperturas.nombre_visible("French Defense: Winawer Variation, Advance Variation") != "Defensa Francesa: Variante Winawer, Variante del Avance":
		motivo = "nombre por partes: " + Aperturas.nombre_visible("French Defense: Winawer Variation, Advance Variation")
	elif Aperturas.nombre_visible("Polish Opening: Outflank Variation") != "Apertura Polaca: Variante Outflank":
		motivo = "nombre sin curar: " + Aperturas.nombre_visible("Polish Opening: Outflank Variation")
	elif Aperturas.nombre_visible("King's Pawn Game: Wayward Queen Attack") != "Apertura de Peón de Rey: Ataque Wayward Queen":
		motivo = "familia frecuente: " + Aperturas.nombre_visible("King's Pawn Game: Wayward Queen Attack")
	elif Aperturas.nombre_visible("Indian Defense: Classical Attack, Closed") != "Defensa India: Ataque Clásico, Cerrada":
		motivo = "adjetivo en masculino: " + Aperturas.nombre_visible("Indian Defense: Classical Attack, Closed")
	TranslationServer.set_locale("en")
	if motivo.is_empty() and Aperturas.nombre_visible("Sicilian Defense: Najdorf Variation") != "Sicilian Defense: Najdorf Variation":
		motivo = "en ingles el nombre es el de la tabla"
	TranslationServer.set_locale(antes)
	return motivo


func test_puzzles_base_y_eleccion(_arbol: SceneTree) -> String:
	if Puzzles.cuantos() != 24000:
		return "deben ser 24.000 puzzles (hay %d)" % Puzzles.cuantos()
	var azar: RandomNumberGenerator = RandomNumberGenerator.new()
	azar.seed = 7
	# Una muestra de cada tramo: todas las jugadas legales y nivel dentro del tramo.
	for tramo: int in range(Puzzles.TRAMO_MINIMO, Puzzles.TRAMO_MAXIMO + 100, 100):
		var filas: Array = Puzzles._tramo(tramo)
		for i: int in range(0, filas.size(), 97):
			var puzzle: Dictionary = Puzzles._de_fila(filas[i])
			var motivo: String = Puzzles.validar(puzzle)
			if not motivo.is_empty():
				return motivo
			if Puzzles.tramo_de(int(puzzle["nivel"])) != tramo:
				return "puzzle %s en el tramo equivocado" % str(puzzle["id"])
	var hechos: Dictionary = {}
	for i: int in 40:
		var elegido: Dictionary = Puzzles.elegir(1500, "fork", hechos, azar)
		if elegido.is_empty() or not (elegido["temas"] as PackedStringArray).has("fork"):
			return "elegir debe respetar el tema"
		if absi(int(elegido["nivel"]) - 1500) > 200:
			return "elegir debe quedarse cerca del nivel (%d)" % int(elegido["nivel"])
		if hechos.has(elegido["id"]):
			return "elegir no repite los ya resueltos"
		hechos[elegido["id"]] = 1
	if Puzzles.elegir(100, "", {}, azar).is_empty() or Puzzles.elegir(4000, "", {}, azar).is_empty():
		return "fuera de rango se usa el tramo mas cercano"
	var claves: Dictionary = _claves_csv()
	for tema: String in Puzzles.TEMAS:
		if not claves.has(Puzzles.clave_de_tema(tema)):
			return "falta el texto del tema " + tema
		if not tema.is_empty() and Puzzles.elegir(1500, tema, {}, azar).is_empty():
			return "no hay puzzles del tema " + tema
	return ""


func test_puzzle_del_dia(_arbol: SceneTree) -> String:
	var hoy: Dictionary = Puzzles.del_dia(20800)
	if hoy.is_empty() or hoy["id"] != Puzzles.del_dia(20800)["id"]:
		return "el puzzle del dia es el mismo todo el dia"
	var vistos: Dictionary = {}
	for dia: int in range(20800, 20900):
		var puzzle: Dictionary = Puzzles.del_dia(dia)
		if vistos.has(puzzle["id"]):
			return "el puzzle del dia no se repite en 100 dias"
		vistos[puzzle["id"]] = true
		if int(puzzle["nivel"]) < 1000 or int(puzzle["nivel"]) >= 1800:
			return "el puzzle del dia es de dificultad media"
	return ""


func test_resolver_un_puzzle(_arbol: SceneTree) -> String:
	var puzzle: Dictionary = Puzzles.del_dia(20801)
	var sesion: SesionPuzzle = SesionPuzzle.nueva(puzzle)
	if sesion == null or sesion.previa == 0:
		return "un puzzle normal empieza con la jugada del rival"
	sesion.abrir()
	var fen: String = sesion.posicion.fen()
	# Una jugada legal que no es la buena (ni mate) no cambia nada y cuenta como fallo.
	for j: int in sesion.posicion.legales():
		if j == sesion.esperada():
			continue
		var prueba: Posicion = sesion.posicion.copia()
		prueba.hacer(j)
		if prueba.legales().is_empty():
			continue
		if sesion.intentar(j) != SesionPuzzle.Intento.MAL or sesion.posicion.fen() != fen or sesion.fallos != 1:
			return "una jugada mala no cambia la posicion y cuenta un fallo"
		break
	var vueltas: int = 0
	while not sesion.resuelto and vueltas < 20:
		vueltas += 1
		var resultado: SesionPuzzle.Intento = sesion.intentar(sesion.esperada())
		if resultado == SesionPuzzle.Intento.MAL:
			return "la jugada esperada debe valer"
		if resultado == SesionPuzzle.Intento.BIEN and sesion.responder() == Posicion.JUGADA_NULA:
			return "tras un acierto intermedio el rival responde"
	if not sesion.resuelto or sesion.limpio():
		return "el puzzle debe quedar resuelto, y no limpio porque hubo un fallo"
	# Cualquier mate vale aunque no sea el de la solucion.
	var dos_mates: SesionPuzzle = SesionPuzzle.nueva({"id": "x", "fen": "7k/1Q6/6K1/8/8/8/8/8 w - - 0 1",
		"ucis": PackedStringArray(["b7b8"]), "nivel": 600, "temas": PackedStringArray(), "directo": true})
	if dos_mates == null or dos_mates.previa != 0:
		return "un puzzle directo no tiene jugada previa"
	if dos_mates.intentar(Notacion.de_san(dos_mates.posicion, "Qg7#")) != SesionPuzzle.Intento.RESUELTO or not dos_mates.limpio():
		return "otro mate distinto al de la solucion tambien resuelve"
	return ""


func test_progreso_nivel_rachas_y_guardado(_arbol: SceneTree) -> String:
	_limpio()
	if Progreso.numero("nivel") != Progreso.NIVEL_INICIAL:
		return "se empieza en el nivel inicial"
	var sube: int = Progreso.anotar_puzzle("a1", 1000, true, 100)
	if sube <= 0 or Progreso.numero("nivel") != 1000 + sube or not Progreso.hecho("a1"):
		return "resolver sube el nivel y marca el puzzle"
	if Progreso.cambio_de_nivel(1000, 1600, true, 50) <= Progreso.cambio_de_nivel(1000, 700, true, 50):
		return "resolver uno dificil sube mas que uno facil"
	var antes: int = Progreso.numero("nivel")
	Progreso.anotar_puzzle("a2", 1000, false, 100)
	if Progreso.numero("nivel") >= antes or Progreso.numero("seguidos") != 0 or Progreso.hecho("a2"):
		return "fallar baja el nivel y corta los aciertos seguidos"
	if not Progreso.visto("a2") or not Puzzles.elegir(1000, "", {"x": 0}, RandomNumberGenerator.new()).has("id"):
		return "un puzzle fallado queda como visto para que no vuelva a salir enseguida"
	Progreso.anotar_puzzle("a3", 1000, true, 100, false)
	if Progreso.numero("racha") != 1:
		return "varios ejercicios el mismo dia son un solo dia de racha"
	Progreso.anotar_puzzle("a4", 1000, true, 101)
	if Progreso.numero("racha") != 2 or Progreso.racha_viva(102) != 2 or Progreso.racha_viva(103) != 0:
		return "la racha crece con dias seguidos y se rompe si pasa un dia en blanco"
	Progreso.anotar_puzzle("a5", 1000, true, 105)
	if Progreso.numero("racha") != 1 or Progreso.numero("mejor_racha") != 2:
		return "tras un hueco la racha vuelve a 1 y se conserva la mejor"
	Progreso.anotar_diario(105)
	Progreso.anotar_diario(105)
	if Progreso.numero("diarios") != 1 or not Progreso.diario_hecho(105) or Progreso.diario_hecho(106):
		return "el puzzle del dia cuenta una vez por dia"
	if not Progreso.guardar():
		return "no se pudo guardar el progreso"
	var nivel: int = Progreso.numero("nivel")
	Progreso.reiniciar(RUTA)
	if Progreso.numero("nivel") != nivel or not Progreso.hecho("a1") or typeof(Progreso.datos()["nivel"]) != TYPE_INT:
		return "al volver a leer queda todo igual y los enteros siguen siendo enteros"
	# Un archivo danado no rompe nada: se empieza de cero.
	var roto: FileAccess = FileAccess.open(RUTA, FileAccess.WRITE)
	roto.store_string("[1, 2")
	roto.close()
	Progreso.reiniciar(RUTA)
	var motivo: String = "" if Progreso.numero("nivel") == Progreso.NIVEL_INICIAL else "con el archivo danado se empieza de cero"
	Guardado.borrar(RUTA + ".roto")
	_limpio()
	return motivo


func test_tus_errores_y_cartas(_arbol: SceneTree) -> String:
	_limpio()
	var error: Dictionary = {"fen": "4k3/8/2p5/8/8/8/8/3QK3 w - - 0 1", "mejor": "d1d4", "jugada": "d1d5"}
	if not Progreso.agregar_error(error, 200) or Progreso.agregar_error(error, 200):
		return "un error se guarda una sola vez por posicion"
	if Progreso.agregar_error({"fen": "", "mejor": "e2e4"}, 200):
		return "un error sin posicion no se guarda"
	if Progreso.errores_de_hoy(200).size() != 1:
		return "un error nuevo toca hoy"
	Progreso.anotar_error(str(error["fen"]), true, 200)
	if not Progreso.errores_de_hoy(200).is_empty() or Progreso.errores_de_hoy(201).size() != 1 or Progreso.numero("corregidos") != 1:
		return "un error corregido vuelve manana y cuenta como corregido una vez"
	Progreso.anotar_error(str(error["fen"]), true, 201)
	if Progreso.numero("corregidos") != 1:
		return "corregir el mismo error otra vez no suma"
	Progreso.calificar("ap:italiana", true, 200)
	Progreso.calificar("ap:siciliana", false, 200)
	if Progreso.aprendidas("ap:") != 1 or Progreso.vencidas("ap:", 201).size() != 2 or Progreso.vencidas("ap:", 200).size() != 0:
		return "las cartas de apertura llevan su cuenta aparte"
	for i: int in Progreso.MAXIMO_ERRORES + 5:
		Progreso.agregar_error({"fen": "fen %d" % i, "mejor": "e2e4"}, 200)
	if Progreso.errores().size() != Progreso.MAXIMO_ERRORES:
		return "la lista de errores tiene tope"
	_limpio()
	return ""


func test_logros(_arbol: SceneTree) -> String:
	_limpio()
	var claves: Dictionary = _claves_csv()
	var vistas: Dictionary = {}
	for logro: Dictionary in Logros.LISTA:
		var clave: String = logro["clave"]
		if vistas.has(clave):
			return "logro repetido " + clave
		vistas[clave] = true
		if not claves.has("LOGRO_%s_N" % clave.to_upper()) or not claves.has("LOGRO_%s_D" % clave.to_upper()):
			return "faltan los textos del logro " + clave
		if Logros.minimo(logro) <= 0:
			return "el logro %s no tiene meta" % clave
	if not Logros.revisar(300).is_empty():
		return "sin hacer nada no hay logros"
	Progreso.anotar_puzzle("p1", 1000, true, 300)
	var nuevos: Array[String] = Logros.revisar(300)
	if nuevos != ["primer_puzzle"]:
		return "el primer puzzle da el primer logro (dio %s)" % str(nuevos)
	if not Logros.revisar(300).is_empty() or Logros.cuantos_ganados() != 1:
		return "un logro se gana una sola vez"
	for leccion: Dictionary in Lecciones.LISTA:
		Progreso.marcar("lecciones", str(leccion["clave"]))
	nuevos = Logros.revisar(301)
	if not nuevos.has("leccion_1") or not nuevos.has("lecciones_todas"):
		return "terminar todas las lecciones da sus dos logros"
	_limpio()
	return ""


func test_lecciones_bien_escritas(_arbol: SceneTree) -> String:
	var claves: Dictionary = _claves_csv()
	for leccion: Dictionary in Lecciones.LISTA:
		var clave: String = str(leccion["clave"]).to_upper()
		if not claves.has("LEC_%s_T" % clave) or not claves.has("LEC_%s_R" % clave):
			return "faltan titulo o resumen de la leccion " + clave
		var pasos: Array = leccion["pasos"]
		for i: int in pasos.size():
			var paso: Dictionary = pasos[i]
			if not claves.has("LEC_%s_%d" % [clave, i + 1]):
				return "falta el texto LEC_%s_%d" % [clave, i + 1]
			var p: Posicion = Lecciones.posicion_de(paso)
			if p == null:
				return "posicion mal escrita en %s paso %d" % [clave, i + 1]
			var sans: Array = paso.get("jugadas", [])
			var jugadas: PackedInt32Array = Lecciones.jugadas_de(paso)
			for k: int in jugadas.size():
				if jugadas[k] == Posicion.JUGADA_NULA:
					return "jugada ilegal %s en %s paso %d" % [str(sans[k]), clave, i + 1]
				if Notacion.san(p, jugadas[k]) != str(sans[k]):
					return "%s paso %d: %s se escribe %s" % [clave, i + 1, str(sans[k]), Notacion.san(p, jugadas[k])]
	return ""


func test_finales_bien_escritos_y_juicio(_arbol: SceneTree) -> String:
	var claves: Dictionary = _claves_csv()
	for final: Dictionary in Finales.LISTA:
		var clave: String = str(final["clave"]).to_upper()
		if not claves.has("FIN_%s_T" % clave) or not claves.has("FIN_%s_I" % clave):
			return "faltan los textos del final " + clave
		var p: Posicion = Posicion.desde_fen(str(final["fen"]))
		if p == null or p.legales().is_empty() or p.en_jaque(1 - p.turno):
			return "posicion mal escrita en el final " + clave
		if not str(final["meta"]) in ["ganar", "tablas"]:
			return "meta desconocida en " + clave
	var dama: Dictionary = Finales.por_clave("dama")
	var partida: Partida = Partida.nueva("7k/8/5K2/8/8/8/8/6Q1 w - - 0 1")
	if Finales.juicio(dama, partida, 0, 3, {"cp": -900}) != "":
		return "mientras no haya mate, el final de ganar sigue"
	partida.jugar_san("Qg7#")
	if Finales.juicio(dama, partida, 0, 4, {}) != "logrado":
		return "dar mate logra el final"
	var ahogado: Partida = Partida.nueva("7k/8/5K2/8/8/8/8/6Q1 w - - 0 1")
	ahogado.jugar_san("Qg6")
	if not ahogado.terminada() or Finales.juicio(dama, ahogado, 0, 1, {}) != "fallado":
		return "ahogar al rival falla un final que habia que ganar"
	var philidor: Dictionary = Finales.por_clave("philidor")
	var defensa: Partida = Partida.nueva(str(philidor["fen"]))
	if Finales.juicio(philidor, defensa, 1, 5, {"cp": 20}) != "":
		return "las tablas no se dan por logradas antes de tiempo"
	if Finales.juicio(philidor, defensa, 1, 5, {"cp": 500}) != "fallado" or Finales.juicio(philidor, defensa, 1, 5, {"mate": 9}) != "fallado":
		return "si el motor ya gana, las tablas se escaparon"
	if Finales.juicio(philidor, defensa, 1, 14, {"cp": 20}) != "logrado":
		return "aguantar las jugadas pedidas sin quedar perdido logra las tablas"
	return ""


func _frases(letras: String) -> String:
	# a) Mate en una.
	var mate: Posicion = Posicion.desde_fen("6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1")
	var h_mate: Dictionary = PorQue.hechos(mate, Notacion.de_san(mate, "Ra8#"), PackedStringArray(), {"mate": 1}, letras)
	var frase: String = PorQue.explicar_buena(h_mate)
	if not bool(h_mate["mate"]) or frase != TranslationServer.translate("PQ_MATE") % str(h_mate["san"]):
		return "un mate se explica como mate: " + frase
	# b) Horquilla de caballo a rey y torre, con la linea del motor que gana la torre.
	var horquilla: Posicion = Posicion.desde_fen("r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1")
	var h_horquilla: Dictionary = PorQue.hechos(horquilla, Notacion.de_san(horquilla, "Nc7+"),
		PackedStringArray(["e8d7", "c7a8", "d7c6"]), {"cp": 550}, letras)
	var atacadas: PackedInt32Array = h_horquilla["atacadas"]
	if not atacadas.has(Posicion.REY) or not atacadas.has(Posicion.TORRE) or int(h_horquilla["saldo"]) != 5:
		return "hechos de la horquilla: ataca rey y torre y gana 5 (%s, %d)" % [str(atacadas), int(h_horquilla["saldo"])]
	frase = PorQue.explicar_buena(h_horquilla)
	if not frase.contains(TranslationServer.translate("PQ_LA_4")) or not frase.contains(TranslationServer.translate("PQ_LA_6")):
		return "la horquilla nombra las piezas atacadas: " + frase
	if not PorQue.validar(frase, h_horquilla):
		return "la frase de la horquilla debe pasar el validador"
	# c) Dejar la dama donde un peon la captura.
	var regalo: Posicion = Posicion.desde_fen("4k3/8/2p5/8/8/8/8/3QK3 w - - 0 1")
	var h_regalo: Dictionary = PorQue.hechos(regalo, Notacion.de_san(regalo, "Qd5"), PackedStringArray(["c6d5"]), {"cp": -900}, letras)
	if not bool(h_regalo["cuelga"]) or int(h_regalo["respuesta_captura"]) != Posicion.DAMA or int(h_regalo["saldo"]) != -9:
		return "hechos del regalo: la dama queda colgada y se pierde"
	var h_mejor: Dictionary = PorQue.hechos(regalo, Notacion.de_san(regalo, "Qd4"), PackedStringArray(), {"cp": 900}, letras)
	frase = PorQue.explicar_mala(h_regalo, h_mejor)
	if not frase.contains(str(h_regalo["respuesta"])) or not frase.ends_with(TranslationServer.translate("PQ_ERA_MEJOR") % [str(h_mejor["san"]), PorQue.razon(h_mejor, TranslationServer.translate("PQ_ELLA"))]):
		return "el error nombra la respuesta del rival y la jugada mejor: " + frase
	if not PorQue.validar_con(frase, [h_regalo, h_mejor]):
		return "la frase del error debe pasar el validador: " + frase
	if PorQue.validar(frase, h_regalo):
		return "con los hechos de una sola jugada no se puede nombrar la otra"
	# d) Sin linea del motor no se afirma que se gana material.
	var captura: Posicion = Posicion.desde_fen("4k3/8/8/3r4/4P3/8/8/4K3 w - - 0 1")
	var h_captura: Dictionary = PorQue.hechos(captura, Notacion.de_san(captura, "exd5"), PackedStringArray(), {"cp": 300}, letras)
	if not bool(h_captura["captura_libre"]) or PorQue.explicar_buena(h_captura) != TranslationServer.translate("PQ_COLGADA") % [str(h_captura["san"]), TranslationServer.translate("PQ_PIEZA_4")]:
		return "capturar una pieza sin defensa: " + PorQue.explicar_buena(h_captura)
	# f) La solucion completa de un puzzle que acaba en mate: se dice en cuantas jugadas.
	var escalera: Posicion = Posicion.desde_fen("6k1/8/8/8/8/8/R7/1R4K1 w - - 0 1")
	var h_escalera: Dictionary = PorQue.hechos(escalera, Notacion.de_san(escalera, "Ra7"),
		PackedStringArray(["g8f8", "b1b8"]), {"completa": true}, letras)
	if int(h_escalera["mate_en"]) != 2 or PorQue.explicar_buena(h_escalera) != TranslationServer.translate("PQ_MATE_EN_LINEA") % [str(h_escalera["san"]), 2]:
		return "una solucion que acaba en mate dice en cuantas: " + PorQue.explicar_buena(h_escalera)
	# e) Ahogado.
	var ahogo: Posicion = Posicion.desde_fen("7k/8/5K2/8/8/8/8/6Q1 w - - 0 1")
	var h_ahogo: Dictionary = PorQue.hechos(ahogo, Notacion.de_san(ahogo, "Qg6"), PackedStringArray(), {"cp": 0}, letras)
	if PorQue.explicar_mala(h_ahogo, {}) != TranslationServer.translate("PQ_E_AHOGADO") % str(h_ahogo["san"]):
		return "ahogar al rival se explica como ahogado"
	return ""


func test_por_que_hechos_y_frases(_arbol: SceneTree) -> String:
	var antes: String = TranslationServer.get_locale()
	var motivo: String = ""
	for idioma: String in ["es", "en"]:
		TranslationServer.set_locale(idioma)
		for letras: String in [Notacion.LETRAS_PGN, Notacion.LETRAS_ES]:
			if motivo.is_empty():
				motivo = _frases(letras)
				if not motivo.is_empty():
					motivo = "[%s] %s" % [idioma, motivo]
	TranslationServer.set_locale(antes)
	return motivo


func test_por_que_validador(_arbol: SceneTree) -> String:
	var p: Posicion = Posicion.desde_fen("4k3/8/2p5/8/8/8/8/3QK3 w - - 0 1")
	var h: Dictionary = PorQue.hechos(p, Notacion.de_san(p, "Qd5"), PackedStringArray(["c6d5"]), {"cp": -900}, Notacion.LETRAS_PGN)
	if not PorQue.validar("Qd5 pierde la dama tras cxd5.", h):
		return "una frase con las jugadas de los hechos vale"
	if PorQue.validar("Qd5 pierde por Nf3.", h) or PorQue.validar("Era mejor ir a e4.", h) or PorQue.validar("Mejor O-O.", h):
		return "una frase que nombra otra jugada o casilla no vale"
	if not PorQue.validar("La dama queda en d5.", h):
		return "se puede nombrar la casilla de la jugada"
	var ilegal: Dictionary = PorQue.hechos(p, Posicion.jugada(0, 63), PackedStringArray(), {}, Notacion.LETRAS_PGN)
	if bool(ilegal["valido"]) or not PorQue.explicar_buena(ilegal).is_empty():
		return "de una jugada ilegal no se dice nada"
	return ""


func test_textos_de_aprender_completos(_arbol: SceneTree) -> String:
	var csv: FileAccess = FileAccess.open("res://i18n/aprender.csv", FileAccess.READ)
	if csv == null:
		return "falta i18n/aprender.csv"
	var vistas: Dictionary = {}
	csv.get_csv_line()
	while not csv.eof_reached():
		var fila: PackedStringArray = csv.get_csv_line()
		if fila.size() < 3:
			continue
		if fila[1].strip_edges().is_empty() or fila[2].strip_edges().is_empty():
			return "texto vacio en " + fila[0]
		if vistas.has(fila[0]):
			return "clave repetida " + fila[0]
		vistas[fila[0]] = true
		if fila[1].count("%") != fila[2].count("%"):
			return "los huecos no coinciden entre idiomas en " + fila[0]
	return ""
