extends SceneTree
## Deja dentro del programa (res://sonido/voz/) el audio de las frases FIJAS que se dicen en partida: las de los
## rivales (saludo, jaque, captura, final...), las del narrador y la prueba de voz, en español y en inglés, con la
## voz que suena por defecto. Así se oyen en cualquier PC, sin clave de ElevenLabs.
## Con --generar pide a ElevenLabs lo que falte (clave en ELEVENLABS_API_KEY; mismo modelo y ajustes que el juego).
## Nunca copia audio de otra carpeta: todo sale de un pedido hecho aquí con el texto fijo y la voz elegida.
## Solo usa textos de i18n/textos.csv: nunca entra nada de las partidas de nadie. Nunca usa voces clonadas.
## Uso: godot --headless --path . -s tools/empaquetar_voces.gd -- [--generar]   (sin --generar solo informa)

const DESTINO: String = "res://sonido/voz"
const NO_HABLADOS: Array[String] = ["DESC"]

var _http: HTTPRequest


func _initialize() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var voz: Variant = load("res://src/voz/voz.gd")
	var voces: Variant = load("res://src/voz/voces.gd")
	var claves: Variant = load("res://src/voz/claves.gd")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var generar: bool = "--generar" in args
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DESTINO))
	var textos: Dictionary = {}
	var f: FileAccess = FileAccess.open("res://i18n/textos.csv", FileAccess.READ)
	var cab: PackedStringArray = f.get_csv_line()
	var col: Dictionary = {"es": cab.find("es"), "en": cab.find("en")}
	while not f.eof_reached():
		var fila: PackedStringArray = f.get_csv_line()
		if fila.size() > maxi(col["es"], col["en"]) and not fila[0].is_empty():
			textos[fila[0]] = {"es": fila[col["es"]], "en": fila[col["en"]]}
	var rivales: Array = voces.ESPANOL_PERSONAJE.keys()
	rivales.append(voces.PERSONAJE_JUAN)
	var pedidos: Array[Dictionary] = []
	for idioma: String in ["es", "en"]:
		TranslationServer.set_locale(idioma)
		for clave: String in textos:
			var personaje: String = ""
			if clave.begins_with("RIV_"):
				var resto: String = clave.substr(4).to_lower()
				for rid: String in rivales:
					if resto.begins_with(rid + "_"):
						var momento: String = resto.substr(rid.length() + 1).to_upper().trim_suffix("_ALT")
						if not momento in NO_HABLADOS:
							personaje = rid
			elif clave.begins_with("NAR_VOZ_") or clave == "AJ_VOZ_PRUEBA":
				personaje = "narrador"
			if personaje.is_empty():
				continue
			var hablado: String = voz.texto_para_voz(str(textos[clave][idioma]))
			var id: String = voces.id_para(personaje, "", false)
			if hablado.is_empty() or id.is_empty() or id in voces.CLONADAS:
				continue
			pedidos.append({"clave": clave, "idioma": idioma, "personaje": personaje, "texto": hablado, "voz": id,
				"archivo": voz.ruta_cache(hablado, id).get_file()})
	var ya: int = 0
	var generados: int = 0
	var faltan: Array[String] = []
	_http = HTTPRequest.new()
	_http.timeout = 60.0
	root.add_child(_http)
	var clave_api: String = claves.leer("ELEVENLABS_API_KEY") if generar else ""
	for p: Dictionary in pedidos:
		var destino: String = DESTINO.path_join(p["archivo"])
		if FileAccess.file_exists(destino) and FileAccess.get_file_as_bytes(destino).size() > 1000:
			ya += 1
			continue
		if clave_api.is_empty():
			faltan.append("%s|%s|%s" % [p["clave"], p["idioma"], p["texto"]])
			continue
		var cuerpo: String = JSON.stringify({"text": p["texto"], "model_id": voz.MODELO,
			"voice_settings": voces.ajustes_de(p["personaje"])})
		var cabeceras: PackedStringArray = PackedStringArray(["xi-api-key: " + clave_api,
			"Content-Type: application/json", "Accept: audio/mpeg"])
		if _http.request(voz.URL % p["voz"], cabeceras, HTTPClient.METHOD_POST, cuerpo) != OK:
			faltan.append("%s|%s|no salió el pedido" % [p["clave"], p["idioma"]])
			continue
		var r: Array = await _http.request_completed
		if int(r[0]) == HTTPRequest.RESULT_SUCCESS and int(r[1]) == 200 and (r[3] as PackedByteArray).size() > 1000:
			if _guardar(destino, r[3]):
				generados += 1
			else:
				faltan.append("%s|%s|no se pudo guardar" % [p["clave"], p["idioma"]])
		else:
			faltan.append("%s|%s|error %d/%d" % [p["clave"], p["idioma"], int(r[0]), int(r[1])])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://logs"))
	var lista: FileAccess = FileAccess.open("res://logs/voces_faltan.txt", FileAccess.WRITE)
	lista.store_string("\n".join(faltan))
	lista.close()
	print("VOCES frases=%d ya=%d generadas=%d faltan=%d" % [pedidos.size(), ya, generados, faltan.size()])
	quit(0 if faltan.is_empty() else 1)


func _guardar(ruta: String, datos: PackedByteArray) -> bool:
	var g: FileAccess = FileAccess.open(ruta, FileAccess.WRITE)
	if g == null:
		return false
	g.store_buffer(datos)
	g.close()
	return FileAccess.get_file_as_bytes(ruta).size() == datos.size()
