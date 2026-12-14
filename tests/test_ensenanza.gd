extends RefCounted


func test_cada_apertura_explicada_y_ramas_legales(_arbol: SceneTree) -> String:
	var antes: String = TranslationServer.get_locale()
	var fallo: String = ""
	for idioma: String in ["es", "en"]:
		TranslationServer.set_locale(idioma)
		for apertura: Dictionary in AperturasIdeas.LISTA:
			fallo = _apertura(apertura, Notacion.LETRAS_ES if idioma == "es" else Notacion.LETRAS_PGN)
			if not fallo.is_empty():
				break
		if not fallo.is_empty():
			break
	TranslationServer.set_locale(antes)
	return fallo


func _apertura(apertura: Dictionary, letras: String) -> String:
	var clave: String = str(apertura["clave"])
	if AperturasIdeas.texto_idea(apertura).begins_with("AP_"):
		return clave + ": falta la idea"
	var principal: PackedStringArray = AperturasIdeas.linea_guiada(apertura).split(" ", false)
	var fallo: String = _leer_linea(Posicion.inicial(), principal, letras, true, clave)
	if not fallo.is_empty():
		return clave + ": " + fallo
	var rama: Array = AperturasIdeas.alternativa(apertura)
	if AperturasIdeas.GUIADAS.has(clave):
		var plan: String = AperturasIdeas.plan(apertura)
		if rama.size() != 2 or plan.is_empty() or plan.begins_with("AP_"):
			return clave + ": faltan plan o alternativa"
	if not rama.is_empty():
		var p: Posicion = Lecciones.posicion_de({"linea": " ".join(principal.slice(0, int(rama[0])))})
		if p == null:
			return clave + ": prefijo ilegal"
		fallo = _leer_linea(p, str(rama[1]).split(" ", false), letras, true)
	return clave + ": " + fallo if not fallo.is_empty() else ""


func test_cada_leccion_con_demostracion_y_refutacion(_arbol: SceneTree) -> String:
	for leccion: Dictionary in Lecciones.LISTA:
		var pasos: Array = leccion["pasos"]
		for i: int in pasos.size():
			var paso: Dictionary = pasos[i]
			var buenas: PackedInt32Array = Lecciones.jugadas_de(paso)
			if buenas.is_empty():
				continue
			var clave: String = Lecciones.clave_paso(leccion, i)
			var lineas: Array = Lecciones.DEMOSTRACIONES.get(clave, [])
			if lineas.size() != 2:
				return clave + ": falta una demostración"
			for rama: int in 2:
				var p: Posicion = Lecciones.posicion_de(paso)
				var sans: PackedStringArray = str(lineas[rama]).split(" ", false)
				var primera: int = Notacion.de_san(p, sans[0])
				if buenas.has(primera) != (rama == 0):
					return clave + ": la línea no empieza con la clase de jugada esperada"
				var fallo: String = _leer_linea(p, sans, "", false)
				if not fallo.is_empty():
					return clave + ": " + fallo
				if Lecciones.explicacion(leccion, i, rama == 1).begins_with("LEC_"):
					return clave + ": falta la explicación"
	return ""


func test_cada_final_con_tres_objetivos(_arbol: SceneTree) -> String:
	var antes: String = TranslationServer.get_locale()
	var fallo: String = ""
	for idioma: String in ["es", "en"]:
		TranslationServer.set_locale(idioma)
		for final: Dictionary in Finales.LISTA:
			var pasos: PackedStringArray = Finales.pasos(final)
			if pasos.size() != 3 or pasos[0] == pasos[1] or pasos[1] == pasos[2]:
				fallo = "%s: necesita tres pasos distintos" % final["clave"]
				break
			for paso: String in pasos:
				if paso.is_empty() or paso.begins_with("FIN_"):
					fallo = "%s: paso sin traducir a %s" % [final["clave"], idioma]
	TranslationServer.set_locale(antes)
	return fallo


func _leer_linea(p: Posicion, sans: PackedStringArray, letras: String, explicar: bool, clave: String = "") -> String:
	for i: int in sans.size():
		var j: int = Notacion.de_san(p, sans[i])
		if j == Posicion.JUGADA_NULA:
			return "jugada ilegal " + sans[i]
		if explicar:
			var q: Posicion = p.copia()
			q.hacer(j)
			var ucis: PackedStringArray = []
			for san: String in sans.slice(i + 1, i + 3):
				var opcion: int = Notacion.de_san(q, san)
				if opcion == Posicion.JUGADA_NULA:
					return "continuación ilegal " + san
				ucis.append(Notacion.uci(q, opcion))
				q.hacer(opcion)
			var h: Dictionary = PorQue.hechos(p, j, ucis, {}, letras)
			var frase: String = AperturasIdeas.explicar_paso(p, j, ucis, letras, clave, i)
			if frase.is_empty() or frase.begins_with("PQ_") or "motor considera" in frase or not PorQue.validar(frase, h):
				return sans[i] + ": " + frase
		p.hacer(j)
	return ""
