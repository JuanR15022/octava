class_name Ruta
extends RefCounted
## La ruta de aprendizaje: que conviene estudiar, y en que orden, segun el nivel del jugador. Hay cinco tramos; el
## tramo sale del nivel (el de sus partidas con clasificacion; si aun no ha jugado ninguna, el estimado por sus
## puzzles) y por eso la ruta cambia sola al subir. Delante de los pasos del tramo van los "personales": los
## errores propios que toca repasar hoy y el tema de tactica que mas falla.
## Todo sale de lo que ya guarda Progreso y MiNivel: aqui no se guarda nada.

## Cada paso es "tipo:clave" o "puzzles:tema:cuantos" (aciertos a la primera que pide ese tema).
const TRAMOS: Array[Dictionary] = [
	{"clave": "inicio", "hasta": 900, "pasos": ["leccion:valor", "leccion:apertura", "leccion:mates", "puzzles:mateIn1:10",
		"final:dama", "final:dos_torres", "puzzles:hangingPiece:10", "apertura:italiana"]},
	{"clave": "tactica", "hasta": 1200, "pasos": ["leccion:pasillo", "leccion:horquilla", "puzzles:fork:12", "leccion:clavada",
		"puzzles:pin:12", "leccion:enfilada", "puzzles:backRankMate:10", "final:torre", "apertura:londres"]},
	{"clave": "club", "hasta": 1500, "pasos": ["puzzles:mateIn2:15", "puzzles:discoveredAttack:12", "puzzles:skewer:10",
		"leccion:oposicion", "final:peon", "final:peon_defensa", "apertura:espanola", "apertura:siciliana",
		"apertura:gambito_dama"]},
	{"clave": "avanzado", "hasta": 1800, "pasos": ["puzzles:deflection:15", "puzzles:attraction:12", "puzzles:sacrifice:15",
		"final:ruptura", "final:lucena", "final:philidor", "puzzles:rookEndgame:12", "apertura:caro_kann",
		"apertura:gambito_dama_rehusado"]},
	{"clave": "experto", "hasta": 9999, "pasos": ["puzzles:mateIn3:15", "puzzles:quietMove:15", "puzzles:zugzwang:10",
		"puzzles:defensiveMove:12", "final:dama_peon", "final:dos_alfiles", "puzzles:pawnEndgame:12", "apertura:najdorf",
		"apertura:espanola_cerrada", "apertura:semieslava"]},
]
## Un tema cuenta como punto debil con al menos estos intentos y menos de este porcentaje de aciertos.
const DEBIL_INTENTOS: int = 6
const DEBIL_ACIERTO: float = 0.55


## El nivel con el que se arma la ruta. "de": "partidas" (el ritmo que mas ha jugado con clasificacion),
## "puzzles" (estimado por su tactica) o "inicial" (todavia no hay con que medir).
static func nivel(hoy: int) -> Dictionary:
	var mejor: String = ""
	var jugadas: int = 0
	for ritmo: String in MiNivel.RITMOS:
		if MiNivel.partidas(ritmo) > jugadas:
			jugadas = MiNivel.partidas(ritmo)
			mejor = ritmo
	if not mejor.is_empty():
		return {"puntos": roundi(float(MiNivel.nivel(mejor, hoy)["puntos"])), "de": "partidas"}
	if Progreso.numero("resueltos") + Progreso.numero("fallados") >= 10:
		return {"puntos": roundi(MiNivel.semilla()), "de": "puzzles"}
	return {"puntos": roundi(MiNivel.semilla()), "de": "inicial"}


## El numero del tramo (0 a 4) que corresponde a esos puntos.
static func tramo_de(puntos: int) -> int:
	for i: int in TRAMOS.size():
		if puntos < int(TRAMOS[i]["hasta"]):
			return i
	return TRAMOS.size() - 1


static func nombre_tramo(indice: int) -> String:
	return TranslationServer.translate("RUTA_TRAMO_" + str(TRAMOS[indice]["clave"]).to_upper())


## Un paso escrito ("leccion:horquilla") convertido en ficha, con lo que lleva hecho.
static func _paso(escrito: String) -> Dictionary:
	var partes: PackedStringArray = escrito.split(":")
	var paso: Dictionary = {"tipo": partes[0], "clave": partes[1], "meta": 1, "avance": 0, "personal": false}
	match partes[0]:
		"leccion":
			paso["avance"] = 1 if Progreso.marcado("lecciones", partes[1]) else 0
		"final":
			paso["avance"] = 1 if Progreso.marcado("finales", partes[1]) else 0
		"apertura":
			paso["avance"] = 1 if int(Progreso.carta("ap:" + partes[1]).get("n", 0)) >= 1 else 0
		"puzzles":
			paso["meta"] = int(partes[2])
			paso["avance"] = mini(Progreso.tema(partes[1]).x, int(partes[2]))
	paso["hecho"] = int(paso["avance"]) >= int(paso["meta"])
	return paso


## El tema de tactica que mas se le resiste ("" si ninguno destaca): el de peor porcentaje entre los que ya
## intento bastantes veces.
static func punto_debil() -> String:
	var peor: String = ""
	var peor_acierto: float = DEBIL_ACIERTO
	for tema: String in Puzzles.TEMAS:
		if tema.is_empty():
			continue
		var cuenta: Vector2i = Progreso.tema(tema)
		var intentos: int = cuenta.x + cuenta.y
		if intentos < DEBIL_INTENTOS:
			continue
		var acierto: float = float(cuenta.x) / float(intentos)
		if acierto < peor_acierto:
			peor_acierto = acierto
			peor = tema
	return peor


## Los pasos personales (van delante y no cuentan para el avance del tramo).
static func personales(hoy: int) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	var pendientes: int = Progreso.errores_de_hoy(hoy).size()
	if pendientes > 0:
		lista.append({"tipo": "errores", "clave": "", "meta": pendientes, "avance": 0, "hecho": false, "personal": true})
	var debil: String = punto_debil()
	if not debil.is_empty():
		var cuenta: Vector2i = Progreso.tema(debil)
		lista.append({"tipo": "refuerzo", "clave": debil, "meta": 100, "avance": roundi(100.0 * cuenta.x / float(cuenta.x + cuenta.y)),
			"hecho": false, "personal": true})
	return lista


## Los pasos del tramo, en orden, con lo que lleva de cada uno.
static func pasos(indice: int) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for escrito: String in TRAMOS[indice]["pasos"]:
		lista.append(_paso(escrito))
	return lista


## Todo junto para pintar: nivel, tramo, pasos, cuantos lleva y el siguiente.
static func estado(hoy: int) -> Dictionary:
	var n: Dictionary = nivel(hoy)
	var indice: int = tramo_de(int(n["puntos"]))
	var del_tramo: Array[Dictionary] = pasos(indice)
	var hechos: int = 0
	var siguiente: Dictionary = {}
	for paso: Dictionary in del_tramo:
		if bool(paso["hecho"]):
			hechos += 1
		elif siguiente.is_empty():
			siguiente = paso
	var propios: Array[Dictionary] = personales(hoy)
	if not propios.is_empty():
		siguiente = propios[0]
	elif siguiente.is_empty():
		# Tramo terminado: mientras sube de nivel, tactica a su medida.
		siguiente = {"tipo": "libre", "clave": "", "meta": 1, "avance": 0, "hecho": false, "personal": false}
	return {"puntos": int(n["puntos"]), "de": str(n["de"]), "tramo": indice, "pasos": del_tramo, "personales": propios,
		"hechos": hechos, "total": del_tramo.size(), "siguiente": siguiente}


## El nombre corto de un paso (para las fichas de la ruta).
static func nombre(paso: Dictionary) -> String:
	var clave: String = str(paso["clave"])
	match str(paso["tipo"]):
		"leccion":
			return Lecciones.texto_titulo(Lecciones.por_clave(clave))
		"final":
			return Finales.texto_titulo(Finales.por_clave(clave))
		"apertura":
			return AperturasIdeas.texto_nombre(AperturasIdeas.por_clave(clave))
		"puzzles", "refuerzo":
			return TranslationServer.translate(Puzzles.clave_de_tema(clave))
		"errores":
			return TranslationServer.translate("APR_ERRORES_T")
	return TranslationServer.translate("APR_PUZZLES_T")


## La frase completa de un paso ("Leccion: La horquilla", "Horquilla: 4 de 12 puzzles").
static func titulo(paso: Dictionary) -> String:
	var que: String = nombre(paso)
	match str(paso["tipo"]):
		"leccion":
			return TranslationServer.translate("RUTA_P_LECCION") % que
		"final":
			return TranslationServer.translate("RUTA_P_FINAL") % que
		"apertura":
			return TranslationServer.translate("RUTA_P_APERTURA") % que
		"puzzles":
			return TranslationServer.translate("RUTA_P_PUZZLES") % [que, int(paso["avance"]), int(paso["meta"])]
		"refuerzo":
			return TranslationServer.translate("RUTA_P_REFUERZO") % [que, int(paso["avance"])]
		"errores":
			return TranslationServer.translate("RUTA_P_ERRORES") % int(paso["meta"])
	return TranslationServer.translate("RUTA_P_LIBRE")


## A donde lleva un paso: lo que entiende principal.gd ("lecciones:horquilla", "puzzles:fork", "errores").
static func destino(paso: Dictionary) -> String:
	var clave: String = str(paso["clave"])
	match str(paso["tipo"]):
		"leccion":
			return "lecciones:" + clave
		"final":
			return "finales:" + clave
		"apertura":
			return "aperturas:" + clave
		"puzzles", "refuerzo":
			return "puzzles:" + clave
		"errores":
			return "errores"
	return "puzzles"


## El objetivo del siguiente paso se muestra antes de que el jugador abra la actividad.
static func objetivo(paso: Dictionary) -> String:
	var clave: String = str(paso["clave"])
	match str(paso["tipo"]):
		"leccion":
			return Lecciones.texto_resumen(Lecciones.por_clave(clave))
		"final":
			return Finales.texto_idea(Finales.por_clave(clave))
		"apertura":
			return AperturasIdeas.texto_idea(AperturasIdeas.por_clave(clave))
		"puzzles", "refuerzo":
			return TranslationServer.translate("RUTA_OBJETIVO_TACTICA") % nombre(paso)
		"errores":
			return TranslationServer.translate("RUTA_OBJETIVO_ERRORES")
	return TranslationServer.translate("RUTA_OBJETIVO_LIBRE")
