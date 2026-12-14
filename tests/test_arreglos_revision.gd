extends RefCounted
## Lo que encontro la revision de otra familia (Codex) en las fases 1 a 4: reloj que no se deja congelar ni pierde
## milisegundos, deshacer tras caer la bandera, revision que no se cuelga, redactor sin opiniones y gasto de voz
## que no se "olvida" si el disco falla.


func _partida(arbol: SceneTree, config: Dictionary) -> PantallaPartida:
	Ajustes.poner("velocidad", 0.0)
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = config
	arbol.root.add_child(pantalla)
	return pantalla


func _cerrar(pantalla: Node) -> void:
	pantalla.queue_free()
	Guardado.borrar(Guardado.EN_CURSO)
	Ajustes.poner("velocidad", 1.0)


func test_el_reloj_no_se_congela_ni_redondea(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "5+0"})
	await arbol.process_frame
	var motivo: String = ""
	pantalla.set_process(false)
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e4"))
	await arbol.process_frame
	if pantalla.reloj.activo != 1:
		motivo = "tras la primera jugada corre el reloj de las negras"
	if motivo.is_empty():
		var antes: int = pantalla.reloj.restante_ms[1]
		# 60 segundos a 60 cuadros por segundo (16,67 ms por cuadro): no se puede perder la fraccion.
		for _i: int in 3600:
			pantalla._process(1.0 / 60.0)
		var gastado: int = antes - pantalla.reloj.restante_ms[1]
		if absi(gastado - 60000) > 2:
			motivo = "60 s reales deben descontar 60 s (descontaron %d ms)" % gastado
	if motivo.is_empty():
		pantalla._pedir_rendicion()
		var con_cartel: int = pantalla.reloj.restante_ms[1]
		for _i: int in 60:
			pantalla._process(1.0 / 60.0)
		if not pantalla._dialogo.visible or con_cartel - pantalla.reloj.restante_ms[1] < 990:
			motivo = "con el cartel de rendirse abierto el reloj sigue corriendo"
	_cerrar(pantalla)
	return motivo


func test_deshacer_tras_perder_por_tiempo(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "1+0"})
	await arbol.process_frame
	var motivo: String = ""
	pantalla.set_process(false)
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e4"))
	await arbol.process_frame
	pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, "e5"))
	await arbol.process_frame
	pantalla.reloj.avanzar(100000)
	pantalla._process(0.016)
	var espera: int = 0
	while not pantalla._final.visible and espera < 200:
		await arbol.process_frame
		espera += 1
	if not pantalla.partida.terminada() or pantalla.partida.fin != Partida.Fin.TIEMPO:
		motivo = "la partida se pierde por tiempo"
	if motivo.is_empty():
		pantalla._deshacer()
		for _i: int in 30:
			pantalla._process(0.016)
		if pantalla.partida.terminada() or pantalla.reloj.caido >= 0:
			motivo = "al deshacer, la partida sigue y no se vuelve a perder en el cuadro siguiente"
		elif pantalla.reloj.activo != pantalla.partida.turno() or pantalla.reloj.restante_ms[pantalla.partida.turno()] < 1000:
			motivo = "quien deshace sigue con tiempo para jugar y su reloj corriendo"
	var reloj: Reloj = Reloj.crear(Reloj.Modo.FISCHER, 1000, 0)
	reloj.iniciar(0)
	reloj.avanzar(5000)
	reloj.levantar_bandera(30000)
	if motivo.is_empty() and (reloj.caido != -1 or reloj.restante_ms[0] != 30000 or reloj.activo != -1):
		motivo = "levantar la bandera deja el reloj parado, sin caida y con el minimo"
	_cerrar(pantalla)
	return motivo


func test_la_revision_avisa_si_el_motor_se_cierra(arbol: SceneTree) -> String:
	if not FileAccess.file_exists(Motores.stockfish()):
		return ""
	var motor: MotorUci = MotorUci.new()
	motor.iniciar(Motores.stockfish())
	var espera: int = 0
	while not motor.esta_listo() and espera < 600:
		motor.procesar()
		await arbol.process_frame
		espera += 1
	var partida: Partida = Partida.nueva()
	for san: String in ["e4", "e5", "Nf3", "Nc6", "Bb5", "a6", "Ba4", "Nf6", "O-O", "Be7"]:
		partida.jugar(Notacion.de_san(partida.posicion, san))
	var analizador: Analizador = Analizador.new()
	analizador.nodos = 3000000
	var avisos: Array[int] = [0, 0]
	analizador.fallo.connect(func() -> void: avisos[0] += 1)
	analizador.terminado.connect(func(_informe: Dictionary) -> void: avisos[1] += 1)
	analizador.iniciar(partida, motor)
	for _i: int in 5:
		analizador.procesar()
		await arbol.process_frame
	motor.cerrar()
	espera = 0
	while analizador.activo() and espera < 600:
		analizador.procesar()
		await arbol.process_frame
		espera += 1
	if analizador.activo() or avisos[0] != 1 or avisos[1] != 0:
		return "si el motor se cierra, la revision avisa una vez y deja de esperar (activo %s, avisos %s)" % [str(analizador.activo()), str(avisos)]
	return ""


func test_el_redactor_no_opina(arbol: SceneTree) -> String:
	var antes: Posicion = Posicion.inicial()
	var j: int = Notacion.de_san(antes, "e4")
	var hechos: Array[Dictionary] = [Narrador.hechos_visibles(antes, j, Estilo.letras())]
	var plantilla: String = "Las blancas abren con e4."
	if Redactor.aceptar("Las blancas empiezan con e4.", hechos, plantilla).is_empty():
		return "una frase fiel y sin opinion pasa"
	for mala: String in ["e4 fue un error.", "Con e4 las blancas quedan mejor.", "e4 es una gran jugada.", "e4 es una jugada mala.",
			"e4 was a mistake.", "e4 is the best move.", "Excelente: e4.", "e4 da ventaja a las blancas."]:
		if not Redactor.aceptar(mala, hechos, plantilla).is_empty():
			return "el redactor no puede valorar la jugada: «%s»" % mala
	# Lo que ya decia la explicacion base (la revision si valora) se puede repetir.
	if Redactor.aceptar("e4 fue un error, como se vio.", hechos, "e4 fue un error.").is_empty():
		return "un juicio que ya estaba en la explicacion base pasa"
	for mala: String in ["e4 es una jugada mediocre.", "e4 es floja.", "e4 is a dubious move."]:
		if not Redactor.aceptar(mala, hechos, plantilla).is_empty():
			return "tampoco con otras palabras: «%s»" % mala
	# Y en vivo (cuente o no para el nivel) no se le pide nada al redactor.
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "bot", "nivel": 1, "color": 0, "ritmo": "sin", "clasificada": true})
	await arbol.process_frame
	var motivo: String = ""
	pantalla._narrar(antes, j)
	if pantalla._espera_redactor:
		motivo = "en clasificadas el narrador solo dice frases hechas"
	_cerrar(pantalla)
	return motivo


func test_el_gasto_de_voz_no_se_olvida_si_el_disco_falla(_arbol: SceneTree) -> String:
	var carpeta: String = "user://prueba_gasto_voz"
	DirAccess.make_dir_recursive_absolute(carpeta)
	var cuenta: PresupuestoVoz = PresupuestoVoz.new()
	# Una ruta dentro de una carpeta que no existe: no se puede escribir.
	cuenta.ruta = carpeta.path_join("no_existe/gasto.json")
	if not cuenta.puede(100, "2026-12-10"):
		return "con saldo y sin gasto pendiente se puede pedir voz"
	cuenta.anotar(100, "2026-12-10")
	if cuenta.puede(100, "2026-12-10"):
		return "si el gasto no se pudo guardar, no se pide mas voz"
	# Cuando el disco vuelve, se guarda lo pendiente y se sigue.
	cuenta.ruta = carpeta.path_join("gasto.json")
	if not cuenta.puede(100, "2026-12-10"):
		return "al poder guardar otra vez, se sigue"
	var otra: PresupuestoVoz = PresupuestoVoz.new()
	otra.ruta = cuenta.ruta
	otra.cargar()
	var motivo: String = "" if otra.gastado_mes("2026-12-10") == 100 else "el gasto pendiente queda escrito (%d)" % otra.gastado_mes("2026-12-10")
	Guardado.borrar(cuenta.ruta)
	DirAccess.remove_absolute(carpeta)
	return motivo


# --- Segunda ronda de la revision -------------------------------------------------------------------------------------

func test_chess960_518_le_dice_bien_el_enroque_al_motor(arbol: SceneTree) -> String:
	# La posicion 518 es la clasica: por el FEN no se distingue, pero al motor (en modo Chess960) el enroque se le
	# dice "rey a la torre" (e1h1), no e1g1.
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "amigo", "nivel": 3, "color": 0, "ritmo": "sin", "variante": "960",
		"numero960": 518})
	await arbol.process_frame
	var motivo: String = ""
	for san: String in ["e4", "e5", "Nf3", "Nc6", "Bc4", "Bc5", "O-O"]:
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
		await arbol.process_frame
	var ucis: PackedStringArray = pantalla._ucis()
	if ucis.size() != 7 or ucis[6] != "e1h1":
		motivo = "en Chess960 el enroque va como e1h1: %s" % str(ucis)
	elif not pantalla.partida.posicion_inicial().ajedrez960:
		motivo = "la posicion inicial de la partida conserva la marca de Chess960"
	_cerrar(pantalla)
	# Una partida de Chess960 guardada antes (con el enroque escrito "e1g1") se reanuda entera.
	var vieja: Partida = Partida.nueva(Posicion.FEN_INICIAL, true)
	for uci: String in ["e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5", "e1g1", "g8f6"]:
		if not vieja.jugar_uci(uci):
			break
	if motivo.is_empty() and (vieja.medias_jugadas() != 8 or vieja.sans[6] != "O-O"):
		motivo = "un guardado viejo de Chess960 con e1g1 se lee completo (%d jugadas)" % vieja.medias_jugadas()
	var clasica: Partida = Partida.nueva()
	for san: String in ["e4", "e5", "Nf3", "Nc6", "Bc4", "Bc5", "O-O"]:
		clasica.jugar(Notacion.de_san(clasica.posicion, san))
	var p: Posicion = clasica.posicion_inicial()
	var ultima: String = ""
	for j: int in clasica.jugadas:
		ultima = Notacion.uci(p, j)
		p.hacer(j)
	if motivo.is_empty() and ultima != "e1g1":
		motivo = "en la partida clasica el enroque sigue siendo e1g1: %s" % ultima
	return motivo


func test_armagedon_sobrevive_al_pgn(_arbol: SceneTree) -> String:
	# Ahogado en Armagedon: las jugadas dicen tablas, el marcador dice 0-1. Al guardar y volver a leer debe seguir 0-1.
	var texto: String = "[Event \"OCTAVA (Armageddon)\"]\n[White \"A\"]\n[Black \"B\"]\n[Result \"0-1\"]\n\n" \
		+ "1. e3 a5 2. Qh5 Ra6 3. Qxa5 h5 4. h4 Rah6 5. Qxc7 f6 6. Qxd7+ Kf7 7. Qxb7 Qd3 8. Qxb8 Qh7 9. Qxc8 Kg6 10. Qe6 0-1\n"
	var leido: Dictionary = Pgn.importar(texto)
	if (leido["partidas"] as Array).size() != 1:
		return "el PGN de la prueba debe leerse: %s" % str(leido["errores"])
	var partida: Partida = (leido["partidas"] as Array)[0]
	if partida.fin != Partida.Fin.AHOGADO:
		return "la partida de la prueba termina en ahogado (fin %d)" % partida.fin
	if partida.resultado != "0-1" or partida.ganador() != Posicion.NEGRO:
		return "en Armagedon el ahogado guardado como 0-1 se lee como 0-1: %s" % partida.resultado
	var de_nuevo: Dictionary = Pgn.importar(Pgn.exportar(partida))
	if ((de_nuevo["partidas"] as Array)[0] as Partida).resultado != "0-1":
		return "y aguanta otra vuelta de guardar y leer"
	# Fuera de Armagedon el marcador declarado no manda sobre unas tablas de verdad.
	var normal: Dictionary = Pgn.importar(texto.replace("OCTAVA (Armageddon)", "Amistosa"))
	if ((normal["partidas"] as Array)[0] as Partida).resultado != "1/2-1/2":
		return "en una partida normal el ahogado son tablas diga lo que diga la etiqueta"
	return ""


func test_si_el_motor_se_cierra_la_partida_sigue(arbol: SceneTree) -> String:
	if not FileAccess.file_exists(Motores.stockfish()):
		return ""
	var motor: MotorUci = MotorUci.new()
	motor.iniciar(Motores.stockfish())
	Ajustes.poner("velocidad", 0.0)
	# Mano y cerebro con el bot: el motor se cierra mientras elige la pieza.
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = {"modo": "bot", "nivel": 9, "color": 0, "ritmo": "sin", "variante": "cerebro"}
	pantalla.motor = motor
	arbol.root.add_child(pantalla)
	await arbol.process_frame
	var motivo: String = ""
	if not pantalla._esperando_cerebro and pantalla.tablero.solo_tipo <= 0:
		motivo = "el motor empieza a elegir la pieza"
	motor.cerrar()
	var limite: int = Time.get_ticks_msec() + 20000
	while pantalla.tablero.solo_tipo <= 0 and Time.get_ticks_msec() < limite:
		await arbol.process_frame
	if motivo.is_empty() and (pantalla.tablero.solo_tipo <= 0 or not motor.vivo() or pantalla._arranques_motor != 1):
		motivo = "si el motor se cierra se vuelve a arrancar y el cerebro dice su pieza (tipo %d)" % pantalla.tablero.solo_tipo
	# Y tambien cuando le toca mover a el: la persona mueve, el motor se cierra, y aun asi contesta.
	if motivo.is_empty():
		var tipo: int = pantalla.tablero.solo_tipo
		var mia: int = Posicion.JUGADA_NULA
		for j: int in pantalla.partida.posicion.legales():
			if Posicion.tipo_de(pantalla.partida.posicion.pieza(Posicion.desde_de(j))) == tipo:
				mia = j
				break
		motor.cerrar()
		pantalla._jugar(mia)
		limite = Time.get_ticks_msec() + 30000
		while pantalla.partida.medias_jugadas() < 2 and Time.get_ticks_msec() < limite:
			await arbol.process_frame
		if pantalla.partida.medias_jugadas() < 2:
			motivo = "con el motor cerrado en su turno, se vuelve a arrancar y mueve"
	# Si ya no arranca mas, se dice y no se queda esperando para siempre.
	if motivo.is_empty():
		pantalla._arranques_motor = 2
		limite = Time.get_ticks_msec() + 20000
		while pantalla.tablero.solo_tipo <= 0 and Time.get_ticks_msec() < limite:
			await arbol.process_frame
		var otra: int = Posicion.JUGADA_NULA
		for j: int in pantalla.partida.posicion.legales():
			if Posicion.tipo_de(pantalla.partida.posicion.pieza(Posicion.desde_de(j))) == pantalla.tablero.solo_tipo:
				otra = j
				break
		motor.cerrar()
		if otra != Posicion.JUGADA_NULA:
			pantalla._jugar(otra)
		limite = Time.get_ticks_msec() + 10000
		while not pantalla._motor_perdido and Time.get_ticks_msec() < limite:
			await arbol.process_frame
		if not pantalla._motor_perdido or pantalla._aviso != pantalla.tr("MOTOR_CAIDO") or pantalla.tablero.solo_tipo != 0:
			motivo = "sin motor que arranque, se avisa en vez de esperar para siempre"
		else:
			# Y la partida se puede seguir a mano: la persona mueve tambien el bando que era del bot, con el raton.
			var turno: int = pantalla.partida.turno()
			var antes_de_mover: int = pantalla.partida.medias_jugadas()
			var del_bot: int = pantalla.partida.posicion.legales()[0]
			pantalla.tablero._al_presionar(pantalla.tablero._centro(Posicion.desde_de(del_bot)))
			pantalla.tablero._soltar_arrastre(true)
			var elegida: bool = pantalla.tablero._seleccion == Posicion.desde_de(del_bot)
			pantalla._jugar(del_bot)
			await arbol.process_frame
			if not pantalla.tablero.mueve_humano[turno] or not elegida or pantalla.partida.medias_jugadas() != antes_de_mover + 1 \
					or pantalla.clasificada():
				motivo = "sin motor, la persona puede mover los dos bandos y la partida ya no cuenta para el nivel"
			# Y sigue libre en los turnos siguientes: el cerebro no vuelve a pedir pieza ni se espera al bot.
			for vez: int in 3:
				if not motivo.is_empty() or pantalla.partida.terminada():
					break
				pantalla._jugar(pantalla.partida.posicion.legales()[0])
				await arbol.process_frame
				if pantalla.tablero.solo_tipo != 0 or pantalla._caja_cerebro.visible or pantalla._esperando_cerebro \
						or not pantalla.tablero.mueve_humano[pantalla.partida.turno()]:
					motivo = "sin motor la partida sigue libre tambien en los turnos siguientes (vuelta %d)" % vez
			# La configuracion guardada sigue siendo la de la partida (variante, bot): al reanudar no se pierde nada.
			if motivo.is_empty() and (str(pantalla.config["modo"]) != "bot" or str(pantalla.config.get("variante", "")) != "cerebro"
					or not bool(pantalla.config.get("sin_motor", false))):
				motivo = "al perder el motor la configuracion de la partida no se toca: solo se marca"
	pantalla.queue_free()
	await arbol.process_frame
	motor.cerrar()
	Guardado.borrar(Guardado.EN_CURSO)
	Ajustes.poner("velocidad", 1.0)
	return motivo


func test_sin_stockfish_desde_el_arranque_no_se_bloquea(arbol: SceneTree) -> String:
	# El programa arranco sin motor (o se reanuda una partida y Stockfish sigue sin estar): en el turno del bot
	# no se espera a nadie; se avisa y la persona puede mover.
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "bot", "nivel": 3, "color": 1, "ritmo": "sin", "ventaja": "dama"})
	var motivo: String = ""
	for vez: int in 5:
		await arbol.process_frame
	if not pantalla._motor_perdido or not pantalla.tablero.mueve_humano[0] or pantalla._aviso != pantalla.tr("MOTOR_CAIDO"):
		motivo = "sin Stockfish, el turno del bot queda libre y se avisa"
	elif str(pantalla.config.get("ventaja", "")) != "dama" or pantalla.clasificada():
		motivo = "la configuracion se conserva y la partida no cuenta"
	elif str(pantalla.partida.etiquetas["White"]) != pantalla.tr("SIN_RIVAL"):
		motivo = "en el PGN ya no figura el bot como rival: %s" % str(pantalla.partida.etiquetas["White"])
	_cerrar(pantalla)
	# Contra un rival con nombre, lo que pase despues de perder el motor no va a su ficha.
	var conocida: bool = MiNivel.se_conocen("elena")
	# Clasificada, con blancas, sin Stockfish: se nota antes de que al bot le toque, y rendirse no cuenta.
	var con_rival: PantallaPartida = _partida(arbol, {"modo": "bot", "nivel": 3, "color": 0, "ritmo": "sin", "rival": "elena",
		"clasificada": true})
	for vez: int in 3:
		await arbol.process_frame
	if motivo.is_empty() and (not bool(con_rival.config.get("sin_motor", false)) or con_rival.clasificada()
			or str(con_rival.partida.etiquetas["Black"]) != con_rival.tr("SIN_RIVAL")):
		motivo = "sin Stockfish la clasificada deja de contar aunque le toque a la persona"
	if motivo.is_empty() and (not con_rival._anotar_rival(0).is_empty() or con_rival._anotada or MiNivel.se_conocen("elena") != conocida):
		motivo = "sin motor, el resultado no se anota en la ficha del rival"
	_cerrar(con_rival)
	# Reanudar un tablero libre: sigue libre (el bot no vuelve a media partida) y sigue sin contar.
	Ajustes.poner("velocidad", 0.0)
	var reanudada: PantallaPartida = PantallaPartida.new()
	reanudada.config = {"modo": "bot", "nivel": 3, "color": 0, "ritmo": "sin", "rival": "elena", "clasificada": true, "sin_motor": true}
	reanudada.reanudar = {"ucis": ["e2e4"]}
	arbol.root.add_child(reanudada)
	await arbol.process_frame
	if motivo.is_empty() and (reanudada.partida.medias_jugadas() != 1 or reanudada.tablero.mueve_humano != [true, true]
			or not reanudada._motor_perdido or reanudada.clasificada() or str(reanudada.partida.etiquetas["Black"]) != reanudada.tr("SIN_RIVAL")):
		motivo = "un tablero libre se reanuda como tablero libre"
	# Con negras al turno, rendirse da la victoria a las blancas (se rinde quien tiene el turno, como entre dos personas).
	if motivo.is_empty():
		reanudada._rendirse()
		await arbol.process_frame
		if reanudada.partida.resultado != "1-0":
			motivo = "en tablero libre se rinde quien tiene el turno: %s" % reanudada.partida.resultado
	_cerrar(reanudada)
	return motivo


func test_el_entrenador_sigue_tras_el_enroque_en_chess960(arbol: SceneTree) -> String:
	if not FileAccess.file_exists(Motores.stockfish()):
		return ""
	# Posicion 518 en Chess960: el enroque llega como "e1h1". El motor del entrenador tiene que saber la variante.
	var entrenador: Entrenador = Entrenador.new()
	if not entrenador.iniciar(Motores.stockfish()):
		return "el entrenador arranca"
	entrenador.nueva(Posicion.FEN_INICIAL, true)
	var ucis: PackedStringArray = PackedStringArray(["e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5", "e1h1"])
	entrenador.mirar(ucis, false)
	var limite: int = Time.get_ticks_msec() + 20000
	while not entrenador._evals.has(7) and Time.get_ticks_msec() < limite:
		entrenador.procesar()
		await arbol.process_frame
	var visto: bool = entrenador._evals.has(7)
	var vivo: bool = entrenador.motor != null and entrenador.motor.vivo()
	entrenador.cerrar()
	if not visto or not vivo:
		return "tras el enroque en Chess960 el entrenador sigue analizando"
	return ""


func test_rejugar_una_partida_de_chess960(_arbol: SceneTree) -> String:
	var salida: Dictionary = Modos.salida({"modo": "bot", "fen": Posicion.FEN_INICIAL, "es_960": true})
	if not bool(salida["es_960"]):
		return "al rejugar una partida de Chess960 se conserva la variante"
	if bool(Modos.salida({"modo": "bot", "fen": Posicion.FEN_INICIAL})["es_960"]):
		return "una posicion suelta sin marca es ajedrez clasico"
	return ""


func test_guardar_comprueba_lo_escrito(_arbol: SceneTree) -> String:
	var ruta: String = "user://prueba_guardar_comprobado.json"
	if not Guardado.escribir_json(ruta, {"a": 1, "texto": "año"}):
		return "un guardado normal sale bien"
	var leido: Variant = Guardado.leer_json(ruta, null)
	if not (leido is Dictionary) or str((leido as Dictionary).get("texto", "")) != "año" or FileAccess.file_exists(ruta + ".tmp"):
		return "lo guardado se lee igual y no queda el temporal"
	# Donde no se puede escribir, dice que no y lo de antes sigue en su sitio.
	if Guardado.escribir_json("user://no_existe_esta_carpeta/x.json", {"a": 2}):
		return "sin poder escribir, no se da por guardado"
	Guardado.borrar(ruta)
	return ""


func test_tablas_en_clasificada_no_miran_la_evaluacion(arbol: SceneTree) -> String:
	var pantalla: PantallaPartida = _partida(arbol, {"modo": "bot", "nivel": 3, "color": 0, "ritmo": "sin", "clasificada": true,
		"rival": "nico"})
	await arbol.process_frame
	var motivo: String = ""
	# Con el mismo tablero, lo que el bot haya calculado no cambia su respuesta.
	var respuestas: Array[bool] = []
	for juicio: Dictionary in [{"cp": -900}, {"cp": 0}, {"cp": 900}, {"mate": -2}, {}]:
		pantalla._juicio_bot = juicio
		respuestas.append(pantalla.bot_acepta_tablas())
	if respuestas != [false, false, false, false, false]:
		motivo = "recien empezada y por el nivel, el bot no acepta tablas calcule lo que calcule: %s" % str(respuestas)
	if motivo.is_empty() and pantalla._material(Posicion.BLANCO) != 39:
		motivo = "el material de salida son 39 puntos"
	_cerrar(pantalla)
	return motivo


func test_la_voz_se_vuelve_a_comprobar_y_el_gasto_se_aparta_antes(_arbol: SceneTree) -> String:
	var ruta: String = "user://prueba_voz_segunda.json"
	var pedidos: Array[String] = []
	var locales: Array[String] = []
	var codigo: Array[int] = [200]
	Guardado.borrar(ruta)
	var antes: PresupuestoVoz = Voz.presupuesto
	Voz.presupuesto = PresupuestoVoz.new()
	Voz.presupuesto.ruta = ruta
	Voz._fallo_hasta = 0
	Voz._en_curso = {}
	Voz._pendiente = {}
	Voz.transporte = func(texto: String, _voz: String, _modelo: String, al_terminar: Callable) -> void:
		pedidos.append(texto)
		al_terminar.call(codigo[0], PackedByteArray([1, 2, 3]) if codigo[0] == 200 else PackedByteArray())
	Voz.respaldo = func(texto: String) -> bool:
		locales.append(texto)
		return true
	var motivo: String = ""
	var hoy: String = PresupuestoVoz.hoy()
	# Un pedido en cola con la voz de Juan y el interruptor ya apagado: no sale al servicio.
	var clonado: Dictionary = {"texto": "hola", "voz": Voces.CLONADAS[0], "ruta": "user://voz/prueba_clon.mp3", "creditos": 2,
		"personaje": Voces.PERSONAJE_JUAN}
	Voz._pedir(clonado)
	if not pedidos.is_empty() or Voz.presupuesto.gastado_mes(hoy) != 0:
		motivo = "con el interruptor apagado, un pedido en cola con la voz de Juan no se envia ni gasta"
	# Si no se puede escribir el gasto, no se pide (ni queda gasto a medias).
	if motivo.is_empty():
		Voz.presupuesto.ruta = "user://no_existe_esta_carpeta/gasto.json"
		Voz._pedir({"texto": "sin disco", "voz": Voces.id_de("george"), "ruta": "user://voz/prueba_sin_disco.mp3", "creditos": 5,
			"personaje": "narrador"})
		if not pedidos.is_empty() or locales.back() != "sin disco" or Voz.presupuesto.gastado_mes(hoy) != 0:
			motivo = "sin poder escribir el gasto no se pide voz al servicio: habla la local"
	# Con disco: el gasto queda escrito ANTES de pedir; si el servicio falla, se devuelve.
	if motivo.is_empty():
		Voz.presupuesto.ruta = ruta
		codigo[0] = 500
		Voz._pedir({"texto": "falla", "voz": Voces.id_de("george"), "ruta": "user://voz/prueba_falla.mp3", "creditos": 7,
			"personaje": "narrador"})
		if pedidos != ["falla"] or Voz.presupuesto.gastado_mes(hoy) != 0:
			motivo = "un pedido que falla devuelve lo apartado (quedo %d)" % Voz.presupuesto.gastado_mes(hoy)
	# Sin respuesta (red cortada, espera agotada) el servicio pudo cobrarlo: lo apartado NO se devuelve.
	if motivo.is_empty():
		codigo[0] = 0
		Voz._fallo_hasta = 0
		Voz._pedir({"texto": "sin respuesta", "voz": Voces.id_de("george"), "ruta": "user://voz/prueba_falla.mp3", "creditos": 7,
			"personaje": "narrador"})
		if Voz.presupuesto.gastado_mes(hoy) != 7:
			motivo = "sin respuesta del servicio, lo apartado se queda contado (%d)" % Voz.presupuesto.gastado_mes(hoy)
		Guardado.borrar(ruta)
	if motivo.is_empty():
		var cuenta: PresupuestoVoz = PresupuestoVoz.new()
		cuenta.ruta = ruta
		if not cuenta.reservar(9, hoy):
			motivo = "con saldo y disco se puede apartar"
		else:
			var otra: PresupuestoVoz = PresupuestoVoz.new()
			otra.ruta = ruta
			otra.cargar()
			if otra.gastado_mes(hoy) != 9:
				motivo = "lo apartado queda escrito al momento (%d)" % otra.gastado_mes(hoy)
	Voz.transporte = Callable()
	Voz.respaldo = Callable()
	Voz._fallo_hasta = 0
	Voz.presupuesto = antes
	Guardado.borrar(ruta)
	for sobra: String in ["user://voz/prueba_clon.mp3", "user://voz/prueba_sin_disco.mp3", "user://voz/prueba_falla.mp3"]:
		Guardado.borrar(sobra)
	return motivo


func test_ventaja_de_tiempo_pide_reloj(_arbol: SceneTree) -> String:
	if not Modos.ventaja({"modo": "bot", "ventaja": "tiempo", "ritmo": "sin"}).is_empty():
		return "sin reloj no hay ventaja de tiempo"
	if Modos.ventaja({"modo": "bot", "ventaja": "tiempo", "ritmo": "10+0"}) != "tiempo":
		return "con reloj si"
	return ""

