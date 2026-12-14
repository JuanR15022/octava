extends SceneTree
## Comprobacion A MANO de los servicios de verdad (gasta unos pocos creditos de voz y un pedido del redactor):
##   OCTAVA_SERVICIOS_REALES=1 godot --headless --path . -s tools/probar_servicios.gd
## Dice una frase corta dos veces (la segunda debe salir de la cache) y pide una redaccion. No imprime ninguna clave.
## Con -- --rivales prueba solo las doce voces de la escalera y comprueba que la cache guarda un MP3 reproducible.


func _initialize() -> void:
	call_deferred("_probar")


func _probar() -> void:
	await process_frame
	var voz: Node = root.get_node("Voz")
	if "--rivales" in OS.get_cmdline_user_args():
		await _probar_rivales(voz)
		return
	print("Clave de voz: ", "si" if Claves.hay("ELEVENLABS_API_KEY") else "no", " | clave del redactor: ",
		"si" if Claves.hay("OPENROUTER_API_KEY") else "no")
	var frase: String = "Jaque. Así suena el narrador."
	var origenes: Array[String] = []
	voz.connect("dicho", func(_texto: String, origen: String) -> void: origenes.append(origen))
	for vuelta: int in 2:
		var antes: int = Time.get_ticks_msec()
		voz.call("decir", frase, "narrador", "", true)
		while origenes.size() <= vuelta and Time.get_ticks_msec() - antes < 30000:
			await process_frame
		print("Voz, vuelta ", vuelta + 1, ": origen=", origenes[vuelta] if origenes.size() > vuelta else "(sin respuesta)", " en ",
			Time.get_ticks_msec() - antes, " ms")
	var presupuesto: PresupuestoVoz = voz.get("presupuesto")
	print("Gastado este mes segun OCTAVA: ", presupuesto.gastado_mes(PresupuestoVoz.hoy()), " creditos")
	var p: Posicion = Posicion.desde_fen("rnb1kbnr/pppp1ppp/8/4p1q1/4P3/3P4/PPP2PPP/RNBQKBNR w KQkq - 1 3")
	var hechos: Array[Dictionary] = [PorQue.hechos(p, Notacion.de_san(p, "Bxg5"), PackedStringArray(), {}, Notacion.LETRAS_ES)]
	var plantilla: String = PorQue.explicar_buena(hechos[0])
	# Se carga aqui y no por su nombre: un guion de -s se compila antes de que existan los autoloads.
	var redactor: Node = (load("res://src/voz/redactor.gd") as GDScript).new()
	root.add_child(redactor)
	var llegados: Array[String] = []
	redactor.connect("listo", func(texto: String, _pedido: int) -> void: llegados.append(texto))
	var preguntas: Array[String] = ["", "¿Por qué no podía defender la dama?"]
	for n: int in preguntas.size():
		var inicio: int = Time.get_ticks_msec()
		redactor.call("pedir", hechos, plantilla, preguntas[n])
		while llegados.size() <= n and Time.get_ticks_msec() - inicio < 40000:
			await process_frame
		var texto: String = llegados[n] if llegados.size() > n else "(sin respuesta)"
		print("Redactor (", "redaccion" if preguntas[n].is_empty() else "pregunta", ") en ", Time.get_ticks_msec() - inicio, " ms: ", texto)
		print("  ", "= plantilla" if texto == plantilla else "texto nuevo, validado")
	quit(0)


func _probar_rivales(voz: Node) -> void:
	if not Claves.hay(voz.VARIABLE):
		printerr("No está disponible la credencial de voz de OCTAVA.")
		quit(1)
		return
	TranslationServer.set_locale("es")
	# El guion principal se compila antes de los autoloads; el catalogo usa Ajustes.
	var catalogo: GDScript = load("res://src/voz/voces.gd") as GDScript
	var origenes: Array[String] = []
	voz.connect("dicho", func(_texto: String, origen: String) -> void: origenes.append(origen))
	for rival: Dictionary in Rivales.LISTA:
		var personaje: String = str(rival["id"])
		var clave: String = str(rival["voz"])
		var frase: String = Rivales.frase(rival, "SALUDO")
		var ruta: String = voz.ruta_cache(voz.texto_para_voz(frase), str(catalogo.call("id_para", personaje, clave, false)))
		origenes.clear()
		if bool(voz.call("decir", frase, personaje, clave, true)):
			var limite: int = Time.get_ticks_msec() + 25000
			while origenes.is_empty() and Time.get_ticks_msec() < limite:
				await process_frame
		var origen: String = origenes[0] if not origenes.is_empty() else ""
		if origen != "servicio" and origen != "cache":
			printerr("Sin audio de ElevenLabs para ", personaje, ". Origen: ", origen)
			quit(1)
			return
		var audio: AudioStreamMP3 = AudioStreamMP3.load_from_file(ruta)
		if audio == null or audio.get_length() <= 0.0:
			printerr("MP3 inválido o ausente para ", personaje)
			quit(1)
			return
		print(personaje, " | ", origen, " | ", audio.get_length(), " s | ", ruta)
	print("RIVALES OK · ", Rivales.cuantos(), " MP3")
	quit(0)
