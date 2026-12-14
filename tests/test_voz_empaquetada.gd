extends RefCounted
## Las frases fijas de partida (rivales, narrador, prueba de voz) vienen con el programa: suenan sin clave ni red,
## no se piden al servicio y no gastan. Lo demas sigue igual (servicio o voz local).

const NO_HABLADOS: Array[String] = ["DESC"]

var _pedidos: Array[String] = []
var _locales: Array[String] = []


func _preparar() -> void:
	_pedidos.clear()
	_locales.clear()
	Voz._fallo_hasta = 0
	Voz._en_curso = {}
	Voz._pendiente = {}
	Voz.transporte = func(texto: String, _voz_id: String, _modelo: String, al_terminar: Callable) -> void:
		_pedidos.append(texto)
		al_terminar.call(500, PackedByteArray())
	Voz.respaldo = func(texto: String) -> bool:
		_locales.append(texto)
		return true
	Ajustes.poner("hablar", Hablar.Nivel.VOZ)
	_vaciar_cache()


func _vaciar_cache() -> void:
	DirAccess.make_dir_recursive_absolute(Voz.CARPETA)
	for archivo: String in DirAccess.get_files_at(Voz.CARPETA):
		DirAccess.remove_absolute(Voz.CARPETA.path_join(archivo))


func _soltar() -> void:
	Voz.transporte = Callable()
	Voz.respaldo = Callable()
	Voz._fallo_hasta = 0
	_vaciar_cache()
	TranslationServer.set_locale("es")


## Las claves de textos.csv que se dicen en partida, con quien las dice.
func _fijas() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	var rivales: Array = Voces.ESPANOL_PERSONAJE.keys()
	rivales.append(Voces.PERSONAJE_JUAN)
	var f: FileAccess = FileAccess.open("res://i18n/textos.csv", FileAccess.READ)
	f.get_csv_line()
	while not f.eof_reached():
		var clave: String = f.get_csv_line()[0]
		if clave.begins_with("NAR_VOZ_") or clave == "AJ_VOZ_PRUEBA":
			lista.append({"clave": clave, "personaje": "narrador"})
		elif clave.begins_with("RIV_"):
			var resto: String = clave.substr(4).to_lower()
			for rid: String in rivales:
				if resto.begins_with(rid + "_") and not resto.substr(rid.length() + 1).to_upper().trim_suffix("_ALT") in NO_HABLADOS:
					lista.append({"clave": clave, "personaje": rid})
	return lista


func test_todas_las_frases_fijas_vienen_con_el_programa(_arbol: SceneTree) -> String:
	var faltan: Array[String] = []
	var fijas: Array[Dictionary] = _fijas()
	for idioma: String in ["es", "en"]:
		TranslationServer.set_locale(idioma)
		for fija: Dictionary in fijas:
			var hablado: String = Voz.texto_para_voz(tr(fija["clave"]))
			var id: String = Voces.id_para(fija["personaje"], "", false)
			var ruta: String = Voz.CARPETA_FRASES.path_join(Voz.ruta_cache(hablado, id).get_file())
			if not ResourceLoader.exists(ruta, "AudioStreamMP3"):
				faltan.append("%s (%s)" % [fija["clave"], idioma])
	TranslationServer.set_locale("es")
	if fijas.size() < 100:
		return "se esperaban mas de 100 frases fijas y hay %d" % fijas.size()
	if not faltan.is_empty():
		return "faltan %d audios (corre tools/empaquetar_voces.gd): %s" % [faltan.size(), ", ".join(faltan.slice(0, 5))]
	return ""


func test_una_frase_fija_suena_sin_servicio_ni_gasto(_arbol: SceneTree) -> String:
	_preparar()
	var motivo: String = ""
	for idioma: String in ["es", "en"]:
		TranslationServer.set_locale(idioma)
		var frase: String = Rivales.frase({"id": "nico"}, "JAQUE")
		if not Voz.decir(frase, "nico") or Voz.ultimo_origen != "cache" or Voz.ultima_fuente != "programa":
			motivo = "el jaque de Nico (%s) debe sonar del audio que trae el programa" % idioma
		elif not Voz.decir(tr("AJ_VOZ_PRUEBA"), "narrador", "", true) or Voz.ultima_fuente != "programa":
			motivo = "la prueba de voz (%s) debe sonar del audio que trae el programa" % idioma
		elif not _pedidos.is_empty() or not _locales.is_empty():
			motivo = "una frase empaquetada no se pide al servicio ni usa la voz local"
		if not motivo.is_empty():
			break
	if motivo.is_empty() and (not Voz.decir("Una frase que no esta empaquetada") or Voz.ultimo_origen == "cache"):
		motivo = "lo que no viene con el programa sigue yendo al servicio o a la voz local"
	_soltar()
	return motivo


func test_las_frases_empaquetadas_son_audio_valido(_arbol: SceneTree) -> String:
	var archivos: PackedStringArray = DirAccess.get_files_at(Voz.CARPETA_FRASES)
	var mp3: int = 0
	for archivo: String in archivos:
		if not archivo.ends_with(".mp3"):
			continue
		mp3 += 1
		var audio: AudioStreamMP3 = load(Voz.CARPETA_FRASES.path_join(archivo)) as AudioStreamMP3
		if audio == null or audio.get_length() < 0.3:
			return "audio vacio o roto: " + archivo
	return "" if mp3 >= 200 else "se esperaban al menos 200 audios y hay %d" % mp3


## Si el jugador ya tiene esa frase en su propia cache, manda la suya; sin ella, la que trae el programa.
func test_la_cache_del_jugador_va_antes_que_la_del_programa(_arbol: SceneTree) -> String:
	_preparar()
	var motivo: String = ""
	var frase: String = Rivales.frase({"id": "nico"}, "JAQUE")
	var hablado: String = Voz.texto_para_voz(frase)
	var propia: String = Voz.ruta_cache(hablado, Voces.id_para("nico", "", false))
	var empaquetada: AudioStreamMP3 = load(Voz.CARPETA_FRASES.path_join(propia.get_file())) as AudioStreamMP3
	if empaquetada == null:
		motivo = "falta el audio empaquetado del jaque de Nico"
	else:
		var g: FileAccess = FileAccess.open(propia, FileAccess.WRITE)
		g.store_buffer(empaquetada.data)
		g.close()
		if not Voz.decir(frase, "nico") or Voz.ultima_fuente != "usuario":
			motivo = "con la frase en la cache del jugador debe sonar la suya"
		DirAccess.remove_absolute(propia)
		if motivo.is_empty() and (not Voz.decir(frase, "nico") or Voz.ultima_fuente != "programa"):
			motivo = "sin la cache del jugador debe sonar la del programa"
		if motivo.is_empty() and (not _pedidos.is_empty() or not _locales.is_empty()):
			motivo = "ninguno de los dos casos pide al servicio ni usa la voz local"
	_soltar()
	return motivo
