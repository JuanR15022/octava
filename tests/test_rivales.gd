extends RefCounted
## La escalera de rivales: quienes son, como eligen jugada, la partida por el nivel (sin deshacer y sin ayuda),
## sus frases, el mapa y el ambiente de la sala.


func _aislar() -> String:
	var real: String = MiNivel.ruta
	Guardado.borrar("user://prueba_rivales.json")
	MiNivel.reiniciar("user://prueba_rivales.json")
	# Estas pruebas hablan de la escalera con sus numeros de fabrica: sin las medidas del torneo.
	Calibracion.poner({"sin_medidas": true})
	return real


func _restaurar(real: String) -> void:
	Guardado.borrar("user://prueba_rivales.json")
	MiNivel.reiniciar(real)
	Calibracion.poner({})


func _pantalla(arbol: SceneTree, config: Dictionary, motor: MotorUci = null) -> PantallaPartida:
	Ajustes.poner("velocidad", 0.0)
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = config
	pantalla.motor = motor
	arbol.root.add_child(pantalla)
	return pantalla


func test_la_escalera(_arbol: SceneTree) -> String:
	if Rivales.cuantos() != 12:
		return "la escalera tiene doce rivales"
	var vistos: Dictionary = {}
	var anterior: int = 0
	for rival: Dictionary in Rivales.LISTA:
		var id: String = str(rival["id"])
		if vistos.has(id) or vistos.has(str(rival["nombre"])):
			return "rival repetido: " + id
		vistos[id] = true
		vistos[str(rival["nombre"])] = true
		if int(rival["elo"]) <= anterior:
			return "la escalera sube: %s no es mas fuerte que el anterior" % id
		anterior = int(rival["elo"])
		if int(rival["nivel"]) < 1 or int(rival["nivel"]) > Nivel.cuantos():
			return "%s necesita un nivel de Stockfish de respaldo" % id
		if rival.has("maia") and not int(rival["maia"]) in Motores.NIVELES_MAIA:
			return "%s pide una red de Maia que no existe" % id
		# Regla 10: las voces de los rivales son siempre de las estandar, nunca una voz clonada.
		var voz_id: String = Voces.id_de(str(rival["voz"]))
		if voz_id.is_empty() or voz_id in Voces.CLONADAS or not Voces.permitida(voz_id, "rival", false):
			return "%s tiene una voz que no es estandar" % id
		var premio: String = str(rival.get("premio", ""))
		if not premio.is_empty() and (not Estilo.TABLEROS.has(premio) or Rivales.rival_del_premio(premio) != id):
			return "el premio de %s no es un tablero" % id
		# Sus aperturas se pueden jugar de verdad desde la posicion inicial.
		var lineas: Array = (rival["blancas"] as Array) + (rival["negras"] as Array)
		if (rival["blancas"] as Array).is_empty() or (rival["negras"] as Array).is_empty():
			return "%s necesita aperturas para los dos colores" % id
		for linea: String in lineas:
			var partida: Partida = Partida.nueva()
			for uci: String in linea.split(" "):
				if not partida.jugar_uci(uci):
					return "apertura de %s con una jugada ilegal: %s en %s" % [id, uci, linea]
	if Rivales.por_id("nadie") != {} or Rivales.indice("elena") != 11:
		return "por_id e indice"
	return ""


func test_frases_en_los_dos_idiomas(_arbol: SceneTree) -> String:
	var motivo: String = ""
	for idioma: String in ["es", "en"]:
		TranslationServer.set_locale(idioma)
		for rival: Dictionary in Rivales.LISTA:
			for momento: String in Rivales.MOMENTOS:
				var frase: String = Rivales.frase(rival, momento)
				if frase.is_empty():
					motivo = "falta RIV_%s_%s en %s" % [str(rival["id"]).to_upper(), momento, idioma]
				# Regla 9: una frase del rival no nombra jugadas ni casillas (no salen de hechos del motor).
				elif not PorQue.validar(frase, {"sans": PackedStringArray(), "casillas": PackedStringArray()}):
					motivo = "la frase nombra una jugada o una casilla: " + frase
		for clave: String in ["RIVALES", "RIV_TITULO", "RIV_LEMA", "RIV_MI_NIVEL", "RIV_UBICACION", "RIV_PROVISIONAL", "RIV_PARTIDAS",
				"RIV_A_TU_NIVEL", "RIV_RETO", "RIV_VENCIDO", "RIV_NIVEL_APROX", "RIV_MARCADOR", "RIV_SIN_PARTIDAS", "RIV_PREMIO",
				"RIV_PREMIO_TUYO", "RIV_PREMIO_GANADO", "RIV_NOTA_CLASIFICADA", "RIV_JUGAR_CLASIFICADA", "RIV_JUGAR_AMISTOSA",
				"PARTIDA_CLASIFICADA", "NIVEL_CAMBIO", "RIVAL_PIENSA", "RIVAL_RECHAZA_TABLAS", "SIN_DESHACER"]:
			if TranslationServer.translate(clave) == clave:
				motivo = "falta el texto %s en %s" % [clave, idioma]
	TranslationServer.set_locale("es")
	return motivo


func test_recomendados(_arbol: SceneTree) -> String:
	var texto: String = _recomendados_de_fabrica()
	Calibracion.poner({})
	return texto


func _recomendados_de_fabrica() -> String:
	Calibracion.poner({"sin_medidas": true})
	var a: Dictionary = Rivales.recomendados(1000.0)
	if str(a["igual"]) != "tomas" or str(a["reto"]) != "lucia":
		return "con 1000: parejo Tomas (1000) y reto Lucia (1100): %s" % str(a)
	var b: Dictionary = Rivales.recomendados(1480.0)
	if str(b["igual"]) != "valentina" or str(b["reto"]) != "ramiro":
		return "con 1480: parejo Valentina (1500) y reto Ramiro (1600): %s" % str(b)
	var c: Dictionary = Rivales.recomendados(2500.0)
	if str(c["igual"]) != "elena" or not str(c["reto"]).is_empty():
		return "por encima de todos: pareja Elena y sin reto: %s" % str(c)
	if str(Rivales.recomendados(100.0)["igual"]) != "nico":
		return "por debajo de todos: Nico"
	return ""


func test_libro_y_maia(_arbol: SceneTree) -> String:
	var azar: RandomNumberGenerator = RandomNumberGenerator.new()
	azar.seed = 7
	var lucia: Dictionary = Rivales.por_id("lucia")
	if Rivales.de_libro(lucia, PackedStringArray(), azar) != "e2e4":
		return "Lucia abre con el peon de rey"
	if Rivales.de_libro(lucia, PackedStringArray(["e2e4"]), azar) != "c7c6":
		return "contra e4 Lucia juega la Caro-Kann"
	if Rivales.de_libro(lucia, PackedStringArray(["e2e4", "e7e5"]), azar) != "g1f3":
		return "de blancas sigue con la Italiana"
	if not Rivales.de_libro(lucia, PackedStringArray(["d2d4"]), azar).is_empty():
		return "fuera de sus aperturas ya no hay libro"
	if not Rivales.de_libro(lucia, PackedStringArray(["e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5"]), azar).is_empty():
		return "al acabarse la linea ya no hay libro"
	var dato: Dictionary = Rivales.leer_politica("e2e4  (322 ) N:       0 (+ 0) (P: 50.22%) (WL:  -.-----) (D: -.---) (M:  -.-) (Q:  0.04017)")
	if str(dato.get("uci", "")) != "e2e4" or absf(float(dato.get("p", 0.0)) - 0.5022) > 0.0001:
		return "no se leyo la opinion de la red: %s" % str(dato)
	if not Rivales.leer_politica("node  (  20) N:       1 (+ 0) (P:  0.00%) (WL:  0.03821)").is_empty():
		return "el renglon del nodo no es una jugada"
	if not Rivales.leer_politica("Loading weights file from: maia/maia-1500.pb.gz").is_empty():
		return "un aviso cualquiera no es una jugada"
	var politica: Dictionary = {"e2e4": 0.5, "d2d4": 0.3, "g1f3": 0.15, "a2a4": 0.01}
	var salieron: Dictionary = {}
	for i: int in 300:
		salieron[Rivales.elegir_maia(politica, "e2e4", 0, lucia, azar)] = true
	if not salieron.has("e2e4") or not salieron.has("d2d4") or salieron.has("a2a4"):
		return "en la apertura reparte entre las jugadas habituales y nunca juega la rara: %s" % str(salieron.keys())
	var firme: Dictionary = {"capricho": 0.0}
	for i: int in 50:
		if Rivales.elegir_maia(politica, "e2e4", 20, firme, azar) != "e2e4":
			return "pasada la apertura, sin capricho, juega la mas natural"
	if Rivales.elegir_maia({}, "g1f3", 20, lucia, azar) != "g1f3":
		return "sin opinion de la red vale la jugada del motor"
	return ""


func test_partida_por_el_nivel(arbol: SceneTree) -> String:
	var real: String = _aislar()
	var motivo: String = ""
	# Con la ayuda encendida en Ajustes: aun asi, una partida por el nivel no lleva entrenador ni deja deshacer.
	Ajustes.poner("hablar_calidad", 2)
	Ajustes.poner("hablar", 1)
	var pantalla: PantallaPartida = _pantalla(arbol, {"modo": "bot", "rival": "tomas", "nivel": 3, "color": 0, "ritmo": "sin",
		"clasificada": true})
	if not pantalla.clasificada() or pantalla.con_ayuda() or pantalla._entrenador != null or pantalla._ayuda.visible:
		motivo = "una partida por el nivel nunca lleva ayuda"
	elif not pantalla._sello.visible or not pantalla._caja_rival.visible:
		motivo = "se avisa que la partida cuenta y se ve al rival"
	elif pantalla._nombres[1].text != "Tomás":
		motivo = "el rival sale con su nombre: " + pantalla._nombres[1].text
	elif pantalla._frase.text != pantalla.tr("RIV_TOMAS_SALUDO"):
		motivo = "el rival saluda al empezar: " + pantalla._frase.text
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e4"))
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e5"))
	if motivo.is_empty() and not pantalla._boton_deshacer.disabled:
		motivo = "en una partida por el nivel el boton de deshacer esta apagado"
	pantalla._deshacer()
	if motivo.is_empty() and pantalla.partida.jugadas.size() != 2:
		motivo = "en una partida por el nivel no se deshace"
	# El jaque del rival: cambia de cara y lo dice. Nada de esto sale del motor.
	for san: String in ["Nc3", "Qh4", "Nf3", "Qxf2+"]:
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
	if motivo.is_empty() and (pantalla._retrato.animo != Retrato.Animo.CONTENTO or pantalla._frase.text != pantalla.tr("RIV_TOMAS_JAQUE")):
		motivo = "al dar jaque el rival lo dice: «%s»" % pantalla._frase.text
	# El enroque no es una captura (aunque por dentro "vaya" a la casilla de la torre); perder un alfil si se nota.
	for san: String in ["Kxf2", "Nf6", "Bd3", "Bc5+", "Ke1", "O-O"]:
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
	if motivo.is_empty() and pantalla._frase.text == pantalla.tr("RIV_TOMAS_CAPTURA"):
		motivo = "enrocar no es capturar"
	for san: String in ["Nd5", "Nxd5", "exd5", "e4", "Bxe4", "Re8", "d3", "Rxe4+"]:
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
	if motivo.is_empty() and pantalla._frase.text != pantalla.tr("RIV_TOMAS_JAQUE") and pantalla._frase.text != pantalla.tr("RIV_TOMAS_CAPTURA"):
		motivo = "al capturar una pieza el rival lo dice: «%s»" % pantalla._frase.text
	var antes: int = roundi(float(MiNivel.nivel("clasica", Repaso.hoy())["puntos"]))
	pantalla._rendirse()
	var despues: int = roundi(float(MiNivel.nivel("clasica", Repaso.hoy())["puntos"]))
	if motivo.is_empty():
		if MiNivel.partidas("clasica") != 1 or despues >= antes:
			motivo = "perder por el nivel se anota y baja el numero (%d -> %d)" % [antes, despues]
		elif not str(antes) in pantalla._detalle_final.text or not str(despues) in pantalla._detalle_final.text:
			motivo = "el cartel del final muestra el cambio de nivel: " + pantalla._detalle_final.text
		elif int(MiNivel.encuentros("tomas")["perdidas"]) != 1:
			motivo = "el rival recuerda la partida"
		elif pantalla._frase.text != pantalla.tr("RIV_TOMAS_GANA"):
			motivo = "el rival dice algo al ganar: " + pantalla._frase.text
	# Ganarle por el nivel: sello y premio.
	pantalla.empezar({"modo": "bot", "rival": "tomas", "nivel": 3, "color": 0, "ritmo": "sin", "clasificada": true})
	if motivo.is_empty() and pantalla._frase.text != pantalla.tr("RIV_TOMAS_OTRA_VEZ"):
		motivo = "la segunda vez el rival se acuerda: " + pantalla._frase.text
	for san: String in "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#".split(" "):
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
	if motivo.is_empty():
		if not MiNivel.vencido("tomas") or not MiNivel.tablero_disponible("ebano"):
			motivo = "ganar por el nivel da el sello y el tablero de premio"
		elif not pantalla.tr("TABLERO_EBANO") in pantalla._detalle_final.text:
			motivo = "el cartel del final anuncia el premio: " + pantalla._detalle_final.text
		elif MiNivel.partidas("clasica") != 2:
			motivo = "cada partida se anota una sola vez"
	# Con las frases del rival apagadas no escribe nada (el retrato se queda).
	Ajustes.poner("hablar_rival", 0)
	pantalla.empezar({"modo": "bot", "rival": "tomas", "nivel": 3, "color": 0, "ritmo": "sin"})
	if motivo.is_empty() and (not pantalla._frase.text.is_empty() or pantalla._caja_rival.visible or not pantalla._retrato.visible):
		motivo = "con las frases apagadas se conserva el retrato y se oculta el subtítulo"
	# La amistosa no toca el nivel y deja deshacer.
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e4"))
	if motivo.is_empty() and (pantalla.clasificada() or pantalla._sello.visible or pantalla._boton_deshacer.disabled):
		motivo = "la amistosa no cuenta y deja deshacer"
	pantalla._rendirse()
	if motivo.is_empty() and MiNivel.partidas("clasica") != 2:
		motivo = "una amistosa no mueve el nivel"
	Ajustes.poner("hablar_rival", 2)
	Ajustes.poner("hablar_calidad", 0)
	Ajustes.poner("hablar", 2)
	Ajustes.poner("velocidad", 1.0)
	pantalla.queue_free()
	_restaurar(real)
	return motivo


func test_maia_juega(arbol: SceneTree) -> String:
	if not Motores.hay_maia():
		print("  (saltada: falta Lc0 o las redes de Maia; corre bash tools/instalar_motores.sh)")
		return ""
	var real: String = _aislar()
	var motivo: String = ""
	Ajustes.poner("hablar", 1)
	# El humano lleva las negras y se sale del libro de Irene: la jugada la tiene que poner Maia.
	var pantalla: PantallaPartida = _pantalla(arbol, {"modo": "bot", "rival": "irene", "nivel": 4, "color": 1, "ritmo": "sin"})
	if pantalla._motor_rival == null:
		motivo = "Irene juega con Maia: deberia tener su propio motor"
	var inicio: int = Time.get_ticks_msec()
	while pantalla.partida.jugadas.size() < 1 and Time.get_ticks_msec() - inicio < 20000:
		await arbol.process_frame
	if motivo.is_empty() and (pantalla.partida.jugadas.size() != 1 or pantalla.partida.sans[0] != "d4"):
		motivo = "Irene abre de memoria con el peon de dama"
	if motivo.is_empty():
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "b5"))
		inicio = Time.get_ticks_msec()
		while pantalla.partida.jugadas.size() < 3 and Time.get_ticks_msec() - inicio < 40000:
			await arbol.process_frame
		if pantalla.partida.jugadas.size() != 3:
			motivo = "Maia no contesto"
		elif pantalla._politica.size() < 5:
			motivo = "Lc0 debe contar que jugaria una persona de ese nivel (%d jugadas leidas)" % pantalla._politica.size()
		elif not "Lc0" in pantalla._motor_rival.nombre:
			motivo = "el motor del rival debe ser Lc0: " + pantalla._motor_rival.nombre
	var motor: MotorUci = pantalla._motor_rival
	pantalla.queue_free()
	await arbol.process_frame
	await arbol.process_frame
	if motivo.is_empty() and motor != null and motor.vivo():
		motivo = "al salir de la partida el motor del rival se cierra"
	Ajustes.poner("hablar", 2)
	Ajustes.poner("velocidad", 1.0)
	_restaurar(real)
	return motivo


func test_el_mapa(arbol: SceneTree) -> String:
	var real: String = _aislar()
	var motivo: String = ""
	MiNivel.anotar_encuentro("nico", 1.0, true)
	var pantalla: PantallaRivales = PantallaRivales.new()
	arbol.root.add_child(pantalla)
	if pantalla._paradas.size() != 12:
		motivo = "el mapa tiene una parada por rival"
	elif pantalla.elegido != "tomas":
		motivo = "al entrar queda elegido el rival parejo (con 1000, Tomas): " + pantalla.elegido
	elif ((pantalla._paradas["tomas"] as Dictionary)["marca"] as Label).text != pantalla.tr("RIV_A_TU_NIVEL"):
		motivo = "el rival parejo va marcado"
	elif not ((pantalla._paradas["lucia"] as Dictionary)["marca"] as Label).text.is_empty():
		motivo = "durante la ubicacion solo se propone el rival parejo"
	elif ((pantalla._paradas["nico"] as Dictionary)["marca"] as Label).text != pantalla.tr("RIV_VENCIDO"):
		motivo = "el rival vencido lleva su sello"
	var emitidas: Array[Dictionary] = []
	pantalla.jugar.connect(func(config: Dictionary) -> void: emitidas.append(config))
	pantalla.elegir("sofia")
	pantalla.lanzar(true)
	pantalla.lanzar(false)
	if motivo.is_empty():
		if emitidas.size() != 2 or str(emitidas[0].get("rival", "")) != "sofia" or not bool(emitidas[0].get("clasificada", false)):
			motivo = "jugar por el nivel lanza la partida marcada como clasificada"
		elif emitidas[1].has("clasificada"):
			motivo = "la amistosa no va marcada"
	# Lo que lanza el mapa llega a la partida como clasificada: ahi no hay entrenador aunque este encendido.
	if motivo.is_empty():
		Ajustes.poner("hablar_calidad", 2)
		Ajustes.poner("velocidad", 0.0)
		var partida: PantallaPartida = PantallaPartida.new()
		partida.config = emitidas[0]
		arbol.root.add_child(partida)
		if partida.con_ayuda() or partida._entrenador != null or not partida.clasificada():
			motivo = "la partida por el nivel que lanza el mapa no puede llevar ayuda"
		partida.queue_free()
		Ajustes.poner("hablar_calidad", 0)
		Ajustes.poner("velocidad", 1.0)
	pantalla.queue_free()
	_restaurar(real)
	return motivo


func test_el_ambiente_solo_mira_lo_visible(_arbol: SceneTree) -> String:
	var partida: Partida = Partida.nueva()
	var calma: Dictionary = Ambiente.de(partida)
	if int(calma["fase"]) != Ambiente.Fase.APERTURA or float(calma["tension"]) > 0.05:
		return "al empezar: apertura y calma"
	for san: String in "e4 e5 Qh5 Nc6 Qxf7+".split(" "):
		partida.jugar_san(san)
	var jaque: Dictionary = Ambiente.de(partida)
	if float(jaque["tension"]) < 0.35:
		return "un jaque sube la tension"
	if float(Ambiente.de(partida, 8000)["tension"]) <= float(jaque["tension"]):
		return "con poco reloj la tension sube mas"
	var final: Partida = Partida.nueva("8/5k2/8/8/8/3K4/4P3/8 w - - 0 1")
	if int(Ambiente.de(final)["fase"]) != Ambiente.Fase.FINAL:
		return "con poco material es un final"
	if Ambiente.luz(jaque).a > 0.12 or Ambiente.luz(calma).a <= 0.0:
		return "la luz es siempre tenue"
	# No hay por donde colarle una evaluacion: solo recibe la partida y el reloj.
	var fuente: String = FileAccess.get_file_as_string("res://src/ui/ambiente.gd")
	for prohibido: String in ["Analizador", "Medida", "MotorUci", "cp\"", "mate_en"]:
		if prohibido in fuente:
			return "el ambiente no puede usar «%s»" % prohibido
	return ""


func test_retrato(arbol: SceneTree) -> String:
	# Cada rival se puede dibujar con todas sus caras sin errores.
	var caja: Control = Control.new()
	arbol.root.add_child(caja)
	for rival: Dictionary in Rivales.LISTA:
		for animo: int in 4:
			var retrato: Retrato = Retrato.new(64.0)
			retrato.rival = rival
			retrato.animo = animo
			caja.add_child(retrato)
	await arbol.process_frame
	await arbol.process_frame
	var cuantos: int = caja.get_child_count()
	caja.queue_free()
	return "" if cuantos == 48 else "faltan retratos"
