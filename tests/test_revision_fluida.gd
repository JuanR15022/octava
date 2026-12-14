extends RefCounted


func test_revision_real_con_tope_diario_usa_el_respaldo(arbol: SceneTree) -> String:
	var carpeta: String = "res://tests/datos/juan-0.7.2/"
	var pgn: Dictionary = Pgn.importar(FileAccess.get_file_as_string(carpeta + "2026-12-11_164849.pgn"))
	var partidas: Array = pgn["partidas"]
	if partidas.size() != 1:
		return "la reproducción necesita la partida terminada de Juan"
	var motor: MotorUci = MotorUci.new()
	if not motor.iniciar(ProjectSettings.globalize_path("res://motores/stockfish/bin/stockfish.exe")):
		return "no se pudo arrancar Stockfish"
	motor.opcion("Threads", 1)
	motor.opcion("Hash", 16)
	var presupuesto: PresupuestoVoz = Voz.presupuesto
	var respaldo: Callable = Voz.respaldo
	var ajustes: Dictionary = {"hablar": Hablar.Nivel.VOZ, "hablar_por_que": Hablar.Nivel.VOZ,
		"revision_silenciada": false, "revision_automatica": true, "ia_redacta": false, "vista_3d": false}
	var anteriores: Dictionary = {}
	for clave: String in ajustes:
		anteriores[clave] = Ajustes.leer(clave)
		Ajustes.poner(clave, ajustes[clave])
	Voz.presupuesto = PresupuestoVoz.new()
	Voz.presupuesto.ruta = "user://prueba_tope_revision_%d.json" % Time.get_ticks_usec()
	var gasto: Variant = JSON.parse_string(FileAccess.get_file_as_string(carpeta + "voz_gasto.json"))
	Voz.presupuesto.anotar(int(gasto["gastado_dia"]), PresupuestoVoz.hoy())
	var audios: Array[String] = []
	Voz.respaldo = func(texto: String) -> bool:
		audios.append(texto)
		return true
	var peticiones: Array[String] = []
	Voz.revision.transporte = func(texto: String, _id: String, _modelo: String, _audio: Callable, _fin: Callable) -> void:
		peticiones.append(texto)
	var pantalla: PantallaRevision = PantallaRevision.new()
	pantalla.partida = partidas[0]
	pantalla.motor = motor
	pantalla._analizador.nodos = 5000
	arbol.root.add_child(pantalla)
	var limite: int = Time.get_ticks_msec() + 20000
	while pantalla._explicacion.is_empty() and Time.get_ticks_msec() < limite:
		await arbol.process_frame
	var motivo: String = ""
	if pantalla._explicacion.is_empty():
		motivo = "la revisión de la partida terminada no generó la explicación automática"
	elif audios.size() != 1 or not pantalla._voz_aviso.visible:
		motivo = "la explicación automática debe mostrar el aviso y sonar por el respaldo al alcanzar el tope"
	else:
		pantalla.por_que()
		limite = Time.get_ticks_msec() + 12000
		while audios.size() < 2 and Time.get_ticks_msec() < limite:
			await arbol.process_frame
		if audios.size() != 2 or not pantalla._explicacion in pantalla._detalle.text:
			motivo = "¿Por qué? debe conservar el texto y pedir la voz de respaldo"
		Voz.respaldo = func(_texto: String) -> bool: return false
		pantalla.por_que()
		limite = Time.get_ticks_msec() + 12000
		while pantalla._voz_aviso.text != tr("REV_VOZ_TEXTO") and Time.get_ticks_msec() < limite:
			await arbol.process_frame
		if pantalla._voz_aviso.text != tr("REV_VOZ_TEXTO") or pantalla._explicacion.is_empty():
			motivo = "si tampoco hay voz local, debe avisar y conservar el texto"
	if not peticiones.is_empty():
		motivo = "el respaldo no debe pedir voz de nube cuando la frase supera el tope"
	pantalla.queue_free()
	await arbol.process_frame
	motor.cerrar()
	Voz.revision.transporte = Callable()
	Voz.respaldo = respaldo
	Voz.presupuesto = presupuesto
	for clave: String in anteriores:
		Ajustes.poner(clave, anteriores[clave])
	return motivo


func test_explicacion_automatica_y_cambio_de_jugada(arbol: SceneTree) -> String:
	var pantalla: PantallaRevision = PantallaRevision.new()
	pantalla.partida = Partida.nueva()
	pantalla.partida.jugar_san("e4")
	pantalla.partida.jugar_san("e5")
	arbol.root.add_child(pantalla)
	var jugadas: Array[Dictionary] = [
		{"san": "e4", "uci": "e2e4", "color": 0, "clase": Medida.Clase.LIBRO,
			"ganar_antes": 50.0, "ganar_despues": 50.0, "mejor_san": "", "mejor_uci": ""},
		{"san": "e5", "uci": "e7e5", "color": 1, "clase": Medida.Clase.LIBRO,
			"ganar_antes": 50.0, "ganar_despues": 50.0, "mejor_san": "", "mejor_uci": ""},
	]
	pantalla._al_terminar({"jugadas": jugadas, "precision": PackedFloat64Array([100.0, 100.0]),
		"curva_blancas": PackedFloat64Array([50.0, 50.0, 50.0])})
	var motivo: String = ""
	if pantalla._lista.item_count != 2 or not pantalla._explicacion.is_empty():
		motivo = "la primera explicación debe prepararse en un cuadro aparte de la lista"
	await arbol.process_frame
	await arbol.process_frame
	if motivo.is_empty() and (pantalla._explicacion.is_empty() or not "e5" in pantalla._explicacion):
		motivo = "al abrir faltó la explicación automática de la jugada seleccionada"
	pantalla._mostrar(0)
	if motivo.is_empty() and (pantalla._explicacion.is_empty() or not "e4" in pantalla._explicacion):
		motivo = "al cambiar de jugada faltó su explicación automática"
	pantalla.queue_free()
	await arbol.process_frame
	return motivo


func test_pcm_suena_antes_de_terminar_y_se_reusa(arbol: SceneTree) -> String:
	var canal: VozRevision = Voz.revision
	var presupuesto: PresupuestoVoz = Voz.presupuesto
	Voz.presupuesto = PresupuestoVoz.new()
	Voz.presupuesto.ruta = "user://prueba_pcm_%d.json" % Time.get_ticks_usec()
	var pedidos: Array[Dictionary] = []
	var inicios: Array[Dictionary] = []
	var escuchar: Callable = func(origen: String, ms: int) -> void:
		inicios.append({"origen": origen, "ms": ms})
	canal.inicio.connect(escuchar)
	canal.transporte = func(texto: String, id: String, modelo: String, audio: Callable, fin: Callable) -> void:
		pedidos.append({"texto": texto, "id": id, "modelo": modelo, "audio": audio, "fin": fin})
	var frase: String = "Buen avance del peón en d4. Prueba %d." % Time.get_ticks_usec()
	var arranque: int = Time.get_ticks_msec()
	canal.decir(frase, arranque)
	var motivo: String = ""
	if pedidos.size() != 1:
		motivo = "debe pedir la voz en el flujo PCM"
	else:
		var pedido: Dictionary = pedidos[0]
		if pedido["id"] != Voces.id_para("entrenador", "", false) or pedido["modelo"] != "eleven_multilingual_v2" or "d4" in str(pedido["texto"]):
			motivo = "el flujo debe usar la voz nativa del entrenador y texto sin notación"
		var pcm: PackedByteArray = PackedByteArray()
		pcm.resize(VozRevision.INICIO_BYTES + 1)
		(pedido["audio"] as Callable).call(pcm)
		await arbol.process_frame
		await arbol.process_frame
		if motivo.is_empty() and (inicios.size() != 1 or inicios[0]["origen"] != "servicio" or int(inicios[0]["ms"]) >= 2500):
			motivo = "el primer búfer debe empezar a sonar antes de terminar el HTTP"
		(pedido["audio"] as Callable).call(PackedByteArray([0]))
		(pedido["fin"] as Callable).call(200)
		canal.decir(frase, Time.get_ticks_msec())
		if motivo.is_empty() and (pedidos.size() != 1 or inicios.size() != 2 or inicios[1]["origen"] != "cache" or int(inicios[1]["ms"]) >= 1000):
			motivo = "la caché debe sonar en menos de un segundo, sin otra petición"
	if motivo.is_empty():
		var cancelada: String = "Explicación cancelada %d." % Time.get_ticks_usec()
		canal.decir(cancelada, Time.get_ticks_msec())
		var pedido: Dictionary = pedidos.back()
		canal.callar()
		var pcm: PackedByteArray = PackedByteArray()
		pcm.resize(VozRevision.INICIO_BYTES)
		(pedido["audio"] as Callable).call(pcm)
		(pedido["fin"] as Callable).call(200)
		await arbol.process_frame
		if inicios.size() != 2 or canal.hay_cache(cancelada):
			motivo = "un flujo cancelado no puede reaparecer ni escribir un audio tardío"
	canal.callar(false, true)
	canal.inicio.disconnect(escuchar)
	canal.transporte = Callable()
	Voz.presupuesto = presupuesto
	await arbol.create_timer(0.12).timeout
	return motivo


func test_pcm_reanuda_despues_de_un_corte(arbol: SceneTree) -> String:
	var canal: VozRevision = Voz.revision
	var presupuesto: PresupuestoVoz = Voz.presupuesto
	Voz.presupuesto = PresupuestoVoz.new()
	Voz.presupuesto.ruta = "user://prueba_pcm_corte_%d.json" % Time.get_ticks_usec()
	var entregas: Array[Callable] = []
	canal.transporte = func(_texto: String, _id: String, _modelo: String, audio: Callable, fin: Callable) -> void:
		entregas.assign([audio, fin])
	var frase: String = "Explicación entrecortada %d." % Time.get_ticks_usec()
	canal.decir(frase, Time.get_ticks_msec())
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(VozRevision.INICIO_BYTES)
	entregas[0].call(pcm)
	var limite: int = Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < limite:
		await arbol.process_frame
		if canal._generador != null and canal._generador.get_frames_available() >= canal._capacidad:
			break
	var motivo: String = ""
	if canal._generador == null or canal._generador.get_frames_available() < canal._capacidad:
		motivo = "la prueba no alcanzó a agotar el primer fragmento"
	else:
		var pausa: PackedByteArray = PackedByteArray([0, 0])
		entregas[0].call(pausa)
		canal._process(0.0)
		if not canal._reproductor.stream_paused or canal._leido != pcm.size():
			motivo = "un corte debe conservar el fragmento corto hasta poder reanudar"
		entregas[1].call(200)
		canal._process(0.0)
		if motivo.is_empty() and (canal._reproductor.stream_paused or canal._leido != pcm.size() + pausa.size()):
			motivo = "al cerrar la descarga también se reproduce la última muestra"
		if motivo.is_empty() and not canal.hay_cache(frase):
			motivo = "el corte no debe impedir guardar la descarga completa"
	canal.callar(false, true)
	canal.transporte = Callable()
	Voz.presupuesto = presupuesto
	await arbol.process_frame
	return motivo


func test_al_navegar_termina_la_frase_y_solo_habla_la_ultima_jugada(arbol: SceneTree) -> String:
	var canal: VozRevision = Voz.revision
	var respaldo: Callable = Voz.respaldo
	var hablado: Array[String] = []
	Voz.respaldo = func(texto: String) -> bool:
		hablado.append(texto)
		return true
	var frase: String = "Ataca el centro. Luego abre paso al alfil."
	canal.narrar(frase, Time.get_ticks_msec())
	canal.aplazar()
	canal.narrar("Jugada intermedia.", Time.get_ticks_msec())
	canal.aplazar()
	canal.narrar("Ahora protege tu torre.", Time.get_ticks_msec())
	var motivo: String = ""
	if hablado != ["Ataca el centro."]:
		motivo = "el cambio debe dejar acabar solo la frase que ya está hablando"
	var limite: int = Time.get_ticks_msec() + 4000
	while hablado.size() < 2 and Time.get_ticks_msec() < limite:
		await arbol.process_frame
	if motivo.is_empty() and hablado != ["Ataca el centro.", "Ahora protege tu torre."]:
		motivo = "solo debe sonar la explicación de la última jugada que se seleccionó"
	canal.callar(false, true)
	Voz.respaldo = respaldo
	return motivo


func test_efecto_de_resultado_suena_aunque_tarde_en_fabricarse(arbol: SceneTree) -> String:
	var volumen: float = float(Ajustes.leer("volumen"))
	Ajustes.poner("volumen", 1.0)
	var anterior: int = Sonido._siguiente
	Sonido._al_llegar["victoria"] = {"fijo": true, "db": -6.0, "hasta": Time.get_ticks_msec() - 1}
	Sonido._encolar("victoria", "madera", 1, true)
	var limite: int = Time.get_ticks_msec() + 1500
	while not Sonido._cache.has("victoria") and Time.get_ticks_msec() < limite:
		await arbol.process_frame
	Ajustes.poner("volumen", volumen)
	var sono: bool = Sonido._siguiente != anterior
	# La salida headless aún puede estar mezclando el efecto al terminar la última prueba de la suite.
	for altavoz: AudioStreamPlayer in Sonido._voces:
		altavoz.stop()
		altavoz.stream = null
	await arbol.create_timer(0.35).timeout
	return "" if sono else "el efecto de victoria no debe descartarse bajo carga"
