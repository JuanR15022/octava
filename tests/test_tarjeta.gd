extends RefCounted
## La tarjeta de la partida, la pieza heroe, el album y lo que rodea a exportar (sin pantalla no se dibuja nada,
## pero todo lo demas se comprueba aqui).


func _partida(sans: String, fen: String = Posicion.FEN_INICIAL) -> Partida:
	var partida: Partida = Partida.nueva(fen)
	for san: String in sans.split(" "):
		if not partida.jugar_san(san):
			return null
	partida.etiquetas = {"White": "Ana", "Black": "Bot (nivel 3)", "Date": "2026.12.10"}
	return partida


func _informe(partida: Partida, cambios: Dictionary) -> Dictionary:
	var jugadas: Array = []
	for i: int in partida.sans.size():
		var dato: Dictionary = {"san": partida.sans[i], "color": i % 2, "clase": Medida.Clase.MEJOR, "ganar_antes": 50.0,
			"ganar_despues": 50.0, "evaluacion": {"cp": 0}}
		dato.merge(cambios.get(i, {}), true)
		jugadas.append(dato)
	var curva: PackedFloat64Array = PackedFloat64Array()
	curva.resize(jugadas.size() + 1)
	curva.fill(50.0)
	return {"jugadas": jugadas, "precision": PackedFloat64Array([91.25, 64.0]), "curva_blancas": curva}


func test_pieza_heroe(_arbol: SceneTree) -> String:
	var mate: Partida = _partida("e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#")
	var heroe: Dictionary = Tarjeta.heroe(mate, mate.ganador())
	if int(heroe.get("tipo", 0)) != Posicion.DAMA or int(heroe.get("color", -1)) != 0 or int(heroe.get("capturado", 0)) != 1 \
			or not bool(heroe.get("mate", false)) or str(heroe.get("origen", "")) != "d1":
		return "la dama blanca capturo un peon y jugo el mate: %s" % str(heroe)
	if Tarjeta.texto_heroe(heroe) != "Dama blanca: capturó 1 punto de material y jugó el mate.":
		return "frase de la heroe: %s" % Tarjeta.texto_heroe(heroe)
	# Enroque, captura al paso y coronacion: la pieza se sigue bien por el tablero.
	var rara: Partida = _partida("e4 Nf6 e5 d5 exd6 Nc6 dxc7 Nb8 cxd8=Q+ Kxd8 Nf3 e6 Bb5 Bd6 O-O Bxh2+ Kxh2")
	if rara == null:
		return "la partida de prueba no se pudo jugar"
	var blanca: Dictionary = Tarjeta.heroe(rara, 0)
	# El peon de e2: al paso (1) + peon c7 (1) + dama (9) = 11, y termino coronado en dama.
	if int(blanca.get("capturado", 0)) != 11 or not bool(blanca.get("coronada", false)) or str(blanca.get("origen", "")) != "e2" \
			or int(blanca.get("tipo", 0)) != Posicion.DAMA:
		return "el peon que corono capturo 11 puntos: %s" % str(blanca)
	if Tarjeta.texto_heroe(blanca) != "Dama blanca: capturó 11 puntos de material.":
		return "frase con plural: %s" % Tarjeta.texto_heroe(blanca)
	var negra: Dictionary = Tarjeta.heroe(rara, 1)
	if int(negra.get("capturado", 0)) != 9 or int(negra.get("tipo", 0)) != Posicion.REY:
		return "el rey negro capturo la dama: %s" % str(negra)
	if not Tarjeta.heroe(_partida("e4 e5 Nf3"), -1).is_empty() or not Tarjeta.texto_heroe({}).is_empty():
		return "sin capturas ni mate no hay heroe"
	return ""


func test_tarjeta_con_su_momento(_arbol: SceneTree) -> String:
	var partida: Partida = _partida("e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#")
	var informe: Dictionary = _informe(partida, {5: {"clase": Medida.Clase.ERROR_GRAVE, "ganar_antes": 45.0, "ganar_despues": 0.0},
		6: {"evaluacion": {"mate": 0}}})
	var momentos: PackedInt32Array = Momentos.de_informe(informe)
	var tarjeta: Dictionary = Tarjeta.crear(partida, informe, momentos, {"eco": "C20", "nombre": "Ataque Parham"}, partida.sans)
	var momento: Dictionary = tarjeta.get("momento", {})
	if int(momento.get("indice", -1)) != 5 or str(momento.get("numero", "")) != "3..." or str(momento.get("san", "")) != "Nf6" \
			or int(momento.get("clase", -1)) != Medida.Clase.ERROR_GRAVE:
		return "el momento de la tarjeta es 3...Cf6: %s" % str(momento)
	if absf(float(momento.get("antes", 0.0)) - 55.0) > 0.01 or absf(float(momento.get("despues", 0.0)) - 100.0) > 0.01:
		return "las cifras del momento van vistas desde las blancas: %s" % str(momento)
	# El tablero de la tarjeta queda justo despues de esa jugada.
	if str(tarjeta["fen"]) != "r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4" or str(tarjeta["ultima"]) != "g8f6":
		return "posicion de la tarjeta: %s (%s)" % [str(tarjeta["fen"]), str(tarjeta["ultima"])]
	if str(tarjeta["resultado"]) != "1-0" or int(tarjeta["jugadas"]) != 4 or str(tarjeta["apertura"]) != "Ataque Parham" \
			or (tarjeta["precision"] as Array) != [91.25, 64.0] or str(tarjeta["cronica"]).is_empty():
		return "datos basicos de la tarjeta: %s" % str(tarjeta)
	if str(tarjeta["id"]).length() != 16 or Tarjeta.id_de(partida) != str(tarjeta["id"]) or Tarjeta.id_de(_partida("e4 e5")) == str(tarjeta["id"]):
		return "el id sale de la partida y distingue partidas"
	if Tarjeta.nombre_de_archivo(tarjeta) != "octava_20261210_Ana-Bot_nivel_3_" + str(tarjeta["id"]).substr(0, 6):
		return "nombre de archivo limpio: %s" % Tarjeta.nombre_de_archivo(tarjeta)
	# Sin momentos: se muestra la posicion final y no hay momento.
	var calma: Dictionary = Tarjeta.crear(partida, _informe(partida, {}), PackedInt32Array(), {}, partida.sans)
	if not (calma["momento"] as Dictionary).is_empty() or str(calma["fen"]) != partida.posicion.fen():
		return "sin momentos la tarjeta muestra el final"
	return ""


func test_mejor_momento(_arbol: SceneTree) -> String:
	var partida: Partida = _partida("e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#")
	var grave: Dictionary = {5: {"clase": Medida.Clase.ERROR_GRAVE, "ganar_antes": 45.0, "ganar_despues": 0.0}}
	var informe: Dictionary = _informe(partida, grave)
	if Tarjeta.mejor_momento(partida, informe, Momentos.de_informe(informe)) != 6:
		return "si la partida acaba en mate, el mejor momento es el mate"
	grave[2] = {"clase": Medida.Clase.GRAN_JUGADA}
	grave[4] = {"clase": Medida.Clase.BRILLANTE}
	informe = _informe(partida, grave)
	if Tarjeta.mejor_momento(partida, informe, Momentos.de_informe(informe)) != 4:
		return "una brillante gana a todo lo demas"
	var corta: Partida = _partida("e4 e5 Nf3")
	if Tarjeta.mejor_momento(corta, _informe(corta, {}), PackedInt32Array()) != -1:
		return "una partida sin nada que destacar no tiene mejor momento"
	if Grabador.plan(7, 6) != Vector2i(3, 6) or Grabador.plan(7, 1) != Vector2i(0, 1) or Grabador.plan(7, 7) != Vector2i(-1, -1) \
			or Grabador.plan(7, -1) != Vector2i(-1, -1):
		return "el GIF muestra hasta tres medias jugadas antes del momento"
	return ""


func test_album(_arbol: SceneTree) -> String:
	var real: String = Album.ruta
	Album.ruta = "user://album_prueba.json"
	Guardado.borrar(Album.ruta)
	var motivo: String = ""
	if not Album.leer().is_empty():
		motivo = "un album nuevo esta vacio"
	Album.guardar({"id": "a", "blancas": "Ana"})
	Album.guardar({"id": "b", "blancas": "Beto"})
	Album.guardar({"id": "a", "blancas": "Ana otra vez"})
	var tarjetas: Array[Dictionary] = Album.leer()
	if motivo.is_empty() and (tarjetas.size() != 2 or str(tarjetas[0]["id"]) != "a" or str(tarjetas[0]["blancas"]) != "Ana otra vez"):
		motivo = "la misma partida no se duplica y la mas nueva va primero: %s" % str(tarjetas)
	if motivo.is_empty() and Album.guardar({"blancas": "sin id"}):
		motivo = "una tarjeta sin id no se guarda"
	Album.borrar("a")
	if motivo.is_empty() and (Album.leer().size() != 1 or str(Album.leer()[0]["id"]) != "b"):
		motivo = "borrar quita solo esa tarjeta"
	Guardado.borrar(Album.ruta)
	Album.ruta = real
	return motivo


func test_exportar_no_toca_la_carpeta_real(_arbol: SceneTree) -> String:
	var carpeta: String = Exportar.carpeta().replace("\\", "/")
	if not "/logs/appdata/" in carpeta or not carpeta.ends_with("exportado"):
		return "en las pruebas se exporta dentro de la carpeta de datos aislada: %s" % carpeta
	var ruta: String = Exportar.guardar(PackedByteArray([1, 2, 3]), "prueba.bin")
	if ruta.is_empty() or FileAccess.get_file_as_bytes(ruta) != PackedByteArray([1, 2, 3]):
		return "guardar escribe el archivo y devuelve su ruta"
	DirAccess.remove_absolute(ruta)
	if not Exportar.guardar(PackedByteArray(), "vacio.bin").is_empty():
		return "sin datos no se escribe nada"
	return ""


func test_la_revision_abre_la_tarjeta(arbol: SceneTree) -> String:
	var real: String = Album.ruta
	Album.ruta = "user://album_prueba.json"
	Guardado.borrar(Album.ruta)
	var partida: Partida = _partida("e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#")
	var revision: PantallaRevision = PantallaRevision.new()
	revision.partida = partida
	arbol.root.add_child(revision)
	var motivo: String = ""
	if not revision._boton_tarjeta.disabled or not revision.tarjeta().is_empty():
		motivo = "sin analisis todavia no hay tarjeta"
	revision.abrir_tarjeta()
	if motivo.is_empty() and revision._capa_tarjeta != null:
		motivo = "sin tarjeta no se abre nada"
	revision._al_terminar(_informe(partida, {5: {"clase": Medida.Clase.ERROR_GRAVE, "ganar_antes": 45.0, "ganar_despues": 0.0,
		"mejor_san": "g6", "mejor_uci": "g7g6", "uci": "g8f6", "linea": PackedStringArray(), "perdida": 0.45}}))
	revision.esperar_guardados()
	if motivo.is_empty() and (revision._boton_tarjeta.disabled or Album.leer().size() != 1 \
			or str(Album.leer()[0]["id"]) != str(revision.tarjeta()["id"])):
		motivo = "al terminar el analisis la tarjeta queda en el album"
	revision._boton_tarjeta.pressed.emit()
	await arbol.process_frame
	if motivo.is_empty() and revision._capa_tarjeta == null:
		motivo = "el boton abre la tarjeta"
	if motivo.is_empty():
		# Sin pantalla no se puede fotografiar: se avisa y no queda nada colgado.
		var ruta: String = await revision.exportar_imagen()
		var gif: String = await revision.exportar_gif()
		if not ruta.is_empty() or not gif.is_empty() or revision._exportando or revision._estado_tarjeta.text != "No se pudo guardar el archivo.":
			motivo = "sin pantalla, exportar avisa que no se pudo: «%s»" % revision._estado_tarjeta.text
	revision.cerrar_tarjeta()
	if motivo.is_empty() and revision._capa_tarjeta != null:
		motivo = "cerrar quita la tarjeta"
	revision.queue_free()
	# El album muestra esa tarjeta y deja quitarla.
	var album: PantallaAlbum = PantallaAlbum.new()
	arbol.root.add_child(album)
	await arbol.process_frame
	if motivo.is_empty() and (album.cuantas() != 1 or not "Ana" in album._lista.get_item_text(0) or album._cronica.text.is_empty()):
		motivo = "el album lista la tarjeta con su cronica"
	album.quitar()
	if motivo.is_empty() and (album.cuantas() != 0 or album._cronica.text != "Todavía no hay tarjetas. Revisa una partida y su tarjeta aparecerá aquí."):
		motivo = "al quitarla el album queda vacio y lo dice"
	album.queue_free()
	Guardado.borrar(Album.ruta)
	Album.ruta = real
	return motivo
