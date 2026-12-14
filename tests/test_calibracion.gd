extends RefCounted
## Los niveles medidos en el torneo de calibracion: se leen, se muestran con su margen y se usan en las cuentas.

const MUESTRA: Dictionary = {"rivales": {"nico": {"elo": 800, "margen": 200, "partidas": 30, "nominal": 600},
	"elena": {"elo": 2370, "margen": 150, "partidas": 30, "nominal": 2200}},
	"niveles": {"4": {"elo": 1320, "margen": 200, "partidas": 20, "nominal": 1350}}}


func test_el_archivo_del_torneo_esta_completo(_arbol: SceneTree) -> String:
	Calibracion.poner({})
	if not Calibracion.hay():
		return "falta datos/calibracion.json (se hace con tools/calibrar.gd)"
	for rival: Dictionary in Rivales.LISTA:
		var medida: Dictionary = Calibracion.de_rival(str(rival["id"]))
		if medida.is_empty() or int(medida["partidas"]) < 10 or int(medida["margen"]) <= 0:
			return "%s no esta medido con partidas suficientes" % str(rival["id"])
	for nivel: int in range(1, Nivel.cuantos()):
		if Calibracion.de_nivel(nivel).is_empty():
			return "el nivel %d no esta medido" % nivel
	if not Calibracion.de_nivel(Nivel.cuantos()).is_empty():
		return "el ultimo nivel (Stockfish sin limite) no cabe en la escala y no se mide"
	# La escalera de niveles sube: cada nivel medido no puede quedar claramente por debajo del anterior.
	for nivel: int in range(2, Nivel.cuantos()):
		var antes: Dictionary = Calibracion.de_nivel(nivel - 1)
		var este: Dictionary = Calibracion.de_nivel(nivel)
		if int(este["elo"]) + int(este["margen"]) < int(antes["elo"]):
			return "el nivel %d salio mas flojo que el %d (%d contra %d)" % [nivel, nivel - 1, int(este["elo"]), int(antes["elo"])]
	return ""


func test_se_muestra_con_margen_y_se_usa(arbol: SceneTree) -> String:
	Calibracion.poner(MUESTRA)
	var motivo: String = ""
	if Calibracion.texto(Calibracion.de_rival("elena")) != "2370 ± 150":
		motivo = "con margen: %s" % Calibracion.texto(Calibracion.de_rival("elena"))
	elif Calibracion.texto(Calibracion.de_rival("nico")) != "≈ 800":
		motivo = "por debajo de la escala se dice que es estimado: %s" % Calibracion.texto(Calibracion.de_rival("nico"))
	elif Calibracion.texto({}) != "":
		motivo = "sin medida no se inventa un numero"
	elif Rivales.elo_de(Rivales.por_id("elena")) != 2370 or Rivales.elo_de(Rivales.por_id("rosa")) != int(Rivales.por_id("rosa")["elo"]):
		motivo = "la fuerza es la medida; sin medida, la de fabrica"
	elif absf(Rivales.desviacion_de(Rivales.por_id("nico")) - 200.0 / 1.96) > 0.01 or Rivales.desviacion_de(Rivales.por_id("rosa")) != Rivales.DESVIACION:
		motivo = "la duda sale del margen medido"
	if motivo.is_empty() and str(Rivales.recomendados(2300.0)["igual"]) != "elena":
		motivo = "el rival parejo se busca por la fuerza medida"
	if motivo.is_empty():
		var pantalla: PantallaRivales = PantallaRivales.new()
		pantalla.elegido = "elena"
		arbol.root.add_child(pantalla)
		await arbol.process_frame
		var medido: Label = pantalla.find_child("NivelMedido", true, false)
		if medido == null or not medido.text.contains("2370 ± 150") or medido.tooltip_text.is_empty():
			motivo = "la ficha del rival dice el nivel medido, su margen y de donde sale"
		pantalla.queue_free()
	if motivo.is_empty():
		var menu: PantallaMenu = PantallaMenu.new()
		arbol.root.add_child(menu)
		await arbol.process_frame
		menu._mostrar_nueva()
		menu._modo = "bot"
		menu._nivel = 4
		menu._refrescar()
		if not menu._texto_nivel.text.contains("1320 ± 200"):
			motivo = "el nivel del bot dice su fuerza medida: %s" % menu._texto_nivel.text
		menu.queue_free()
	Calibracion.poner({})
	return motivo
