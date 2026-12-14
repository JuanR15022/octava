extends Node
## La voz de OCTAVA (narrador, entrenador y rivales). Orden de cada frase:
##   1. si ya se dijo antes, sale de la cache en disco y no gasta nada;
##   2. si no, se pide al servicio (ElevenLabs) mientras el tope propio de gasto lo permita;
##   3. si no hay clave, no hay red, el servicio falla o se llego al tope: voz local del sistema (o silencio).
## La partida nunca espera a la voz: todo llega despues, por senales. La clave se lee del entorno al usarla
## (src/voz/claves.gd) y jamas se escribe en ningun lado. Voces permitidas: src/voz/voces.gd.

## origen: "cache", "servicio", "local" o "" (no se pudo decir).
signal dicho(texto: String, origen: String)
signal voz_iniciada(texto: String, personaje: String, duracion: float)
## Permite mantener el subtítulo si un pedido llega al respaldo y tampoco puede sonar allí.
signal voz_solo_texto(texto: String, personaje: String)
signal gasto_cambiado

const MODELO: String = "eleven_multilingual_v2"
const URL: String = "https://api.elevenlabs.io/v1/text-to-speech/%s?output_format=mp3_44100_128"
const CARPETA: String = "user://voz"
const MAXIMO_TEXTO: int = 600
## Tras un fallo del servicio no se insiste durante este rato: se usa el respaldo.
const ENFRIAMIENTO_MS: int = 300000
const VARIABLE: String = "ELEVENLABS_API_KEY"
const CARPETA_ESTUDIO: String = "res://sonido/ensenanza"
## Frases fijas de partida (rivales, narrador, prueba de voz) que vienen con el programa: suenan en cualquier PC,
## sin clave ni conexion. Las deja tools/empaquetar_voces.gd.
const CARPETA_FRASES: String = "res://sonido/voz"

var presupuesto: PresupuestoVoz = PresupuestoVoz.new()
var revision: VozRevision
## Solo para pruebas: reemplaza a la red. func(texto, voz_id, modelo, al_terminar) y al_terminar.call(codigo, audio).
var transporte: Callable = Callable()
## Solo para pruebas: reemplaza a la voz local. func(texto) -> bool.
var respaldo: Callable = Callable()
## Solo para pruebas: false para que las frases fijas no salgan del audio que trae el programa.
var usar_frases: bool = true
## De donde salio el ultimo audio que sono de lo guardado: "usuario" (su cache) o "programa" (sonido/voz).
var ultima_fuente: String = ""
var ultimo_origen: String = ""
var _altavoz: AudioStreamPlayer
var _tono: AudioEffectPitchShift
var _http: HTTPRequest
var _en_curso: Dictionary = {}
var _pendiente: Dictionary = {}
var _fallo_hasta: int = 0
var _voz_local: String = ""
var _voz_local_de: String = "?"


func _ready() -> void:
	_altavoz = AudioStreamPlayer.new()
	_altavoz.bus = &"Voz"
	add_child(_altavoz)
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.timeout = 20.0
	_http.request_completed.connect(_al_responder)
	add_child(_http)
	revision = VozRevision.new()
	add_child(revision)
	# El gasto se lee ya: ninguna frase puede pedirse antes de saber cuanto se lleva gastado.
	presupuesto.cargar()
	_enlazar.call_deferred()


func _enlazar() -> void:
	presupuesto.poner_tope(int(Ajustes.leer("voz_tope")))
	Ajustes.cambiado.connect(func(clave: String) -> void:
		if clave == "voz_tope":
			presupuesto.poner_tope(int(Ajustes.leer("voz_tope")))
			gasto_cambiado.emit()
		elif clave == "hablar" and Hablar.general() < Hablar.Nivel.VOZ:
			callar()
		elif clave == "hablar_por_que" and not Hablar.voz("por_que"):
			revision.callar(true, true))


## Si el servicio de voz se puede usar ahora mismo (hay clave y no acaba de fallar).
func servicio_disponible() -> bool:
	if Time.get_ticks_msec() < _fallo_hasta:
		return false
	return transporte.is_valid() or Claves.hay(VARIABLE)


## Si hay alguna forma de hablar: el servicio o la voz local del sistema.
func disponible() -> bool:
	return servicio_disponible() or hay_voz_local()


func activa() -> bool:
	return Hablar.general() >= Hablar.Nivel.VOZ and disponible()


func hay_voz_local() -> bool:
	if respaldo.is_valid():
		return true
	if DisplayServer.get_name() == "headless" or Claves.aislado():
		return false
	return DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH) and not _elegir_voz_local().is_empty()


## El texto tal como se manda a decir: sin marcas de formato, sin saltos y sin pasarse de largo.
static func _sin_formato(texto: String) -> String:
	var marcas: RegEx = RegEx.create_from_string("\\[/?[a-z_]+(=[^\\]]*)?\\]")
	var limpio: String = marcas.sub(texto, "", true)
	return " ".join(limpio.replace("\n", " ").replace("\t", " ").split(" ", false)).strip_edges()


static func limpiar(texto: String) -> String:
	var limpio: String = _sin_formato(texto)
	if limpio.length() > MAXIMO_TEXTO:
		limpio = limpio.left(MAXIMO_TEXTO)
	return limpio


static func texto_para_voz(texto: String) -> String:
	return limpiar(TextoHablado.convertir(_sin_formato(texto), Estilo.letras()))


## Donde queda guardado el audio de esa frase con esa voz y ese modelo.
static func ruta_cache(texto: String, voz_id: String, modelo: String = MODELO) -> String:
	return CARPETA.path_join(("%s|%s|%s" % [modelo, voz_id, texto]).sha256_text().left(40) + ".mp3")


## Las frases de estudio se distribuyen con el programa. Aprender no consume saldo del jugador.
func decir_fija(texto: String) -> bool:
	if not Hablar.voz("por_que"):
		return false
	var hablado: String = texto_para_voz(texto)
	if hablado.is_empty():
		return false
	var id: String = Voces.id_para("entrenador", "", false)
	var ruta: String = CARPETA_ESTUDIO.path_join(ruta_cache(hablado, id).get_file())
	_cancelar_espera()
	if ResourceLoader.exists(ruta, "AudioStreamMP3"):
		var audio: AudioStreamMP3 = load(ruta) as AudioStreamMP3
		if audio != null:
			_sonar(audio.data, hablado, "cache", "entrenador", VozRevision.velocidad())
			return true
	return _decir_local(hablado, "entrenador", VozRevision.velocidad())


## Dice el texto en voz alta con la voz del personaje ("narrador", "entrenador", un rival...). "voz": clave de
## src/voz/voces.gd; vacia = la del personaje. Devuelve si de verdad se mando a decir (por alguna de las tres vias).
## "forzar": decirlo aunque el mando general este en solo texto o en silencio (el boton "probar la voz").
func decir(texto: String, personaje: String = "narrador", voz: String = "", forzar: bool = false) -> bool:
	if not forzar and Hablar.general() < Hablar.Nivel.VOZ:
		return false
	var limpio: String = texto_para_voz(texto)
	if limpio.is_empty():
		return false
	var juan_verificada: bool = bool(Ajustes.leer("voz_juan_verificada"))
	var voz_id: String = Voces.id_para(personaje, voz, juan_verificada)
	if not Voces.permitida(voz_id, personaje, juan_verificada):
		return false
	var ruta: String = ruta_cache(limpio, voz_id)
	if FileAccess.file_exists(ruta):
		var guardado: PackedByteArray = FileAccess.get_file_as_bytes(ruta)
		if not guardado.is_empty():
			_cancelar_espera()
			ultima_fuente = "usuario"
			_sonar(guardado, limpio, "cache", personaje)
			return true
	var empaquetada: String = CARPETA_FRASES.path_join(ruta.get_file())
	if usar_frases and ResourceLoader.exists(empaquetada, "AudioStreamMP3"):
		var audio: AudioStreamMP3 = load(empaquetada) as AudioStreamMP3
		if audio != null and not audio.data.is_empty():
			_cancelar_espera()
			ultima_fuente = "programa"
			_sonar(audio.data, limpio, "cache", personaje)
			return true
	var creditos: int = PresupuestoVoz.costo(limpio, MODELO)
	if servicio_disponible() and presupuesto.puede(creditos, PresupuestoVoz.hoy()):
		_pedir({"texto": limpio, "voz": voz_id, "ruta": ruta, "creditos": creditos, "personaje": personaje})
		return true
	_cancelar_espera()
	return _decir_local(limpio, personaje)


## Corta lo que este sonando y olvida lo que estuviera por decirse.
func callar() -> void:
	_cancelar_espera()
	_parar_audio()
	if revision != null:
		revision.callar(false, true)


func _parar_audio() -> void:
	if _altavoz != null:
		_altavoz.stop()
	if not Claves.aislado() and DisplayServer.get_name() != "headless" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()


## Una frase nueva deja sin efecto la que aun no habia llegado: el comentario viejo ya no viene a cuento.
func _cancelar_espera() -> void:
	_pendiente = {}
	if not _en_curso.is_empty():
		_en_curso["mudo"] = true


func _pedir(pedido: Dictionary) -> void:
	if not _en_curso.is_empty():
		_en_curso["mudo"] = true
		_pendiente = pedido
		return
	# Entre que se pidio y que sale pudo apagarse el interruptor de la voz de Juan: se vuelve a mirar el permiso.
	# Y el gasto se aparta y se escribe antes de pedir: sin poder escribirlo, no se pide.
	if not _permitido(pedido) or not presupuesto.reservar(int(pedido["creditos"]), PresupuestoVoz.hoy()):
		if not bool(pedido.get("mudo", false)):
			_decir_local(str(pedido["texto"]), str(pedido["personaje"]))
		return
	_en_curso = pedido
	if transporte.is_valid():
		transporte.call(str(pedido["texto"]), str(pedido["voz"]), MODELO, _al_llegar)
		return
	var cuerpo: String = JSON.stringify({"text": pedido["texto"], "model_id": MODELO,
		"voice_settings": Voces.ajustes_de(str(pedido["personaje"]))})
	var cabeceras: PackedStringArray = PackedStringArray(["xi-api-key: " + Claves.leer(VARIABLE),
		"Content-Type: application/json", "Accept: audio/mpeg"])
	if _http.request(URL % str(pedido["voz"]), cabeceras, HTTPClient.METHOD_POST, cuerpo) != OK:
		# El pedido ni siquiera salio: seguro que no se cobro, asi que lo apartado se devuelve.
		presupuesto.devolver(int(pedido["creditos"]), PresupuestoVoz.hoy())
		_al_llegar(0, PackedByteArray())


## Si ese pedido puede sonar AHORA con su voz (la de Juan solo vale para Bot Juan y con su interruptor encendido).
func _permitido(pedido: Dictionary) -> bool:
	return Voces.permitida(str(pedido["voz"]), str(pedido.get("personaje", "narrador")), bool(Ajustes.leer("voz_juan_verificada")))


func _al_responder(resultado: int, codigo: int, _cabeceras: PackedStringArray, cuerpo: PackedByteArray) -> void:
	_al_llegar(codigo if resultado == HTTPRequest.RESULT_SUCCESS else 0, cuerpo)


func _al_llegar(codigo: int, audio: PackedByteArray) -> void:
	var pedido: Dictionary = _en_curso
	_en_curso = {}
	if pedido.is_empty():
		return
	var mudo: bool = bool(pedido.get("mudo", false))
	if codigo == 200 and not audio.is_empty():
		DirAccess.make_dir_recursive_absolute(CARPETA)
		var archivo: FileAccess = FileAccess.open(str(pedido["ruta"]), FileAccess.WRITE)
		if archivo != null:
			archivo.store_buffer(audio)
			archivo.close()
		# El gasto ya quedo apartado y escrito al pedir (presupuesto.reservar).
		# El gasto no se muestra en ninguna pantalla (regla de Juan): queda aqui, en el registro del programa.
		print("Voz: +%d creditos (mes %d de %d, hoy %d)" % [int(pedido["creditos"]),
			presupuesto.gastado_mes(PresupuestoVoz.hoy()), presupuesto.tope_mes, presupuesto.gastado_dia(PresupuestoVoz.hoy())])
		gasto_cambiado.emit()
		# Si mientras llegaba se apago el permiso de esa voz, no suena.
		if not mudo and _permitido(pedido):
			_sonar(audio, str(pedido["texto"]), "servicio", str(pedido["personaje"]))
	else:
		# Lo apartado solo se devuelve si el servicio contesto que NO lo hizo (un error con su codigo). Si no hubo
		# respuesta (se corto la red, se agoto la espera) pudo haberlo cobrado igual: se queda contado.
		if codigo >= 400:
			presupuesto.devolver(int(pedido["creditos"]), PresupuestoVoz.hoy())
		# Sin red, clave rechazada o cuenta sin credito: se deja descansar al servicio y se usa el respaldo.
		_fallo_hasta = Time.get_ticks_msec() + ENFRIAMIENTO_MS
		if not mudo:
			_decir_local(str(pedido["texto"]), str(pedido["personaje"]))
	if not _pendiente.is_empty():
		var siguiente: Dictionary = _pendiente
		_pendiente = {}
		if servicio_disponible() and presupuesto.puede(int(siguiente["creditos"]), PresupuestoVoz.hoy()):
			_pedir(siguiente)
		else:
			_decir_local(str(siguiente["texto"]), str(siguiente["personaje"]))


## pitch_scale cambia tambien la altura. Solo las grabaciones aceleradas o lentas pasan por el
## compensador, antes del volumen de Voz. El narrador y la voz del sistema conservan su ruta.
func ajustar_ritmo(altavoz: AudioStreamPlayer, ritmo: float) -> void:
	altavoz.pitch_scale = ritmo
	if is_equal_approx(ritmo, 1.0):
		altavoz.bus = &"Voz"
		return
	## La mezcla puede sobrevivir a la instancia de Voz. Reutilizar su canal y
	## su efecto para evitar dos compensaciones o ajustar un bus que no suena.
	var indice: int = AudioServer.get_bus_index(&"VozEstudio")
	if indice < 0:
		AudioServer.add_bus()
		indice = AudioServer.bus_count - 1
		AudioServer.set_bus_name(indice, &"VozEstudio")
	AudioServer.set_bus_send(indice, &"Voz")
	_tono = null
	for i: int in AudioServer.get_bus_effect_count(indice):
		_tono = AudioServer.get_bus_effect(indice, i) as AudioEffectPitchShift
		if _tono != null:
			break
	if _tono == null:
		_tono = AudioEffectPitchShift.new()
		_tono.fft_size = AudioEffectPitchShift.FFT_SIZE_1024
		_tono.oversampling = 4
		AudioServer.add_bus_effect(indice, _tono)
	_tono.pitch_scale = 1.0 / ritmo
	altavoz.bus = &"VozEstudio"


func _sonar(audio: PackedByteArray, texto: String, origen: String, personaje: String, velocidad: float = 1.0) -> void:
	_parar_audio()
	ultimo_origen = origen
	var duracion: float = _duracion_aproximada(texto)
	if DisplayServer.get_name() != "headless":
		var pista: AudioStreamMP3 = AudioStreamMP3.new()
		pista.data = audio
		_altavoz.stream = pista
		ajustar_ritmo(_altavoz, velocidad)
		_altavoz.play()
		duracion = pista.get_length() / velocidad
	voz_iniciada.emit(texto, personaje, duracion)
	dicho.emit(texto, origen)


func _decir_local(texto: String, personaje: String, velocidad: float = 1.0) -> bool:
	var hablo: bool = false
	if respaldo.is_valid():
		hablo = bool(respaldo.call(texto))
	elif hay_voz_local():
		_parar_audio()
		var volumen: int = clampi(roundi(100.0 * float(Ajustes.leer("volumen")) * float(Ajustes.leer("volumen_voz"))), 0, 100)
		DisplayServer.tts_speak(texto, _elegir_voz_local(), volumen, 1.0, velocidad)
		hablo = true
	ultimo_origen = "local" if hablo else ""
	if hablo:
		voz_iniciada.emit(texto, personaje, _duracion_aproximada(texto) / velocidad)
	else:
		voz_solo_texto.emit(texto, personaje)
	dicho.emit(texto, ultimo_origen)
	return hablo


func _duracion_aproximada(texto: String) -> float:
	return clampf(float(texto.length()) / 13.0, 0.6, 12.0)


## La voz del sistema para el idioma de la interfaz ("" si Windows no tiene ninguna para ese idioma).
func _elegir_voz_local() -> String:
	var idioma: String = TranslationServer.get_locale().left(2)
	if _voz_local_de != idioma:
		_voz_local_de = idioma
		var voces: PackedStringArray = DisplayServer.tts_get_voices_for_language(idioma)
		_voz_local = voces[0] if not voces.is_empty() else ""
	return _voz_local
