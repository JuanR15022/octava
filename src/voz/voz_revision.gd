class_name VozRevision
extends Node
## Voz del entrenador en revision. La reproduccion y la precarga tienen conexiones independientes.

signal inicio(origen: String, ms: int)
signal respaldo_local(disponible: bool)
signal subtitulo(texto: String)

const PERSONAJE: String = "entrenador"
const INICIO_BYTES: int = FlujoVoz.MUESTRAS * 2 / 10
const BUFFER_S: float = 0.30
const REANUDAR_MIN: int = FlujoVoz.MUESTRAS / 5
const REANUDAR_PASO: int = FlujoVoz.MUESTRAS / 20
const PAUSA_FRASE_MS: int = 170
const FUNDIDO_MUESTRAS: int = FlujoVoz.MUESTRAS * 4 / 100
const VELOCIDADES: Array[float] = [0.8, 0.92, 1.0, 1.12, 1.25]

## En pruebas admite el mismo contrato que el flujo HTTP, sin usar la cuenta del jugador.
var transporte: Callable
var _reproductor: AudioStreamPlayer
var _fundido: Tween
var _audible: FlujoVoz
var _precarga: FlujoVoz
var _pedido: Dictionary = {}
var _previo: Dictionary = {}
var _hablando: Dictionary = {}
var _precargas: Array[String] = []
var _intentos: Dictionary = {}
var _generador: AudioStreamGeneratorPlayback
var _leido: int = 0
var _capacidad: int = 0
var _reanudar_frames: int = 0
var _empezo: bool = false
var _solicitado_en: int = 0
var _sin_red_hasta: int = 0
var _pausa_servicio_hasta: int = 0
var _frases: PackedStringArray = []
var _texto_completo: String = ""
var _inicio_guion: int = 0
var _local_hasta: int = 0
var _local_inicio: int = 0
var _local_simulada: bool = false
var _pista_en_curso: bool = false
var _continua_en: int = 0
var _subtitulo_hasta: int = 0
var _cola_voz: Timer


func _ready() -> void:
	_reproductor = AudioStreamPlayer.new()
	_reproductor.bus = &"Voz"
	add_child(_reproductor)
	_audible = _crear_flujo(false)
	_precarga = _crear_flujo(true)
	_cola_voz = Timer.new()
	_cola_voz.wait_time = 0.04
	_cola_voz.timeout.connect(_seguir_guion)
	add_child(_cola_voz)
	set_process(false)


func _crear_flujo(preparado: bool) -> FlujoVoz:
	var flujo: FlujoVoz = FlujoVoz.new()
	add_child(flujo)
	flujo.fragmento.connect(func(datos: PackedByteArray) -> void:
		_fragmento(_previo if preparado else _pedido, datos))
	flujo.terminado.connect(func(codigo: int) -> void: _finalizado(preparado, codigo))
	return flujo


static func _ruta(texto: String, id: String) -> String:
	return Voz.ruta_cache(texto, id, Voz.MODELO + "|pcm_24000").get_basename() + ".pcm"


static func _audio_valido(datos: PackedByteArray) -> bool:
	return datos.size() >= 2 and datos.size() % 2 == 0 and datos.size() <= FlujoVoz.MAX_BYTES


func hay_cache(texto: String) -> bool:
	var id: String = Voces.id_para(PERSONAJE, "", false)
	return FileAccess.file_exists(_ruta(Voz.texto_para_voz(texto), id))


func tiene_audio(texto: String) -> bool:
	var id: String = Voces.id_para(PERSONAJE, "", false)
	var partes: PackedStringArray = _separar(texto)
	if partes.is_empty():
		return false
	var ruta: String = _ruta(partes[0], id)
	return FileAccess.file_exists(ruta) or _previo.get("ruta", "") == ruta


func decir(frase: String, solicitado_en: int) -> void:
	callar(false)
	_decidir_audio(Voz.texto_para_voz(frase), solicitado_en)


## Cada petición contiene una oración. Al navegar solo se reemplazan las que aún no han empezado.
func narrar(texto: String, solicitado_en: int) -> void:
	aplazar()
	_frases = _separar(texto)
	_texto_completo = texto
	_inicio_guion = solicitado_en
	_seguir_guion()
	if not _frases.is_empty() or _pista_en_curso:
		_cola_voz.start()


func aplazar() -> void:
	_frases.clear()
	if not _pista_en_curso or (not _reproductor.playing and _local_hasta == 0):
		_pista_en_curso = false
		_detener_audio(false)


static func _separar(texto: String) -> PackedStringArray:
	var limpio: String = Voz.texto_para_voz(texto)
	var frases: PackedStringArray = []
	var limites: RegEx = RegEx.create_from_string("[^.!?]+[.!?]*")
	for tramo: RegExMatch in limites.search_all(limpio):
		var frase: String = tramo.get_string().strip_edges()
		if not frase.is_empty():
			frases.append(frase)
	return frases


func _seguir_guion() -> void:
	var ahora: int = Time.get_ticks_msec()
	if _pista_en_curso:
		var local_activa: bool = _local_hasta > ahora if _local_simulada else (
			_local_hasta > 0 and (ahora - _local_inicio < 200 or DisplayServer.tts_is_speaking()))
		if _reproductor.playing or not _hablando.is_empty() or local_activa:
			return
		_local_hasta = 0
		_pista_en_curso = false
		_continua_en = ahora + PAUSA_FRASE_MS
	if _frases.is_empty():
		if ahora < _subtitulo_hasta:
			return
		if _subtitulo_hasta != 0:
			_subtitulo_hasta = 0
			subtitulo.emit("")
		_cola_voz.stop()
		return
	if ahora < _continua_en:
		return
	var texto: String = _frases[0]
	_frases.remove_at(0)
	_subtitulo_hasta = ahora + maxi(2300, roundi(float(_texto_completo.length()) * 75.0))
	subtitulo.emit(_texto_completo)
	_pista_en_curso = true
	_decidir_audio(texto, _inicio_guion)


func _decidir_audio(texto: String, solicitado_en: int) -> void:
	_solicitado_en = solicitado_en
	var id: String = Voces.id_para(PERSONAJE, "", false)
	if texto.is_empty() or not Voces.permitida(id, PERSONAJE, false):
		return
	var ruta: String = _ruta(texto, id)
	if FileAccess.file_exists(ruta):
		var datos: PackedByteArray = FileAccess.get_file_as_bytes(ruta)
		if _audio_valido(datos):
			_sonar_cache(datos)
			return
	if str(_previo.get("ruta", "")) == ruta:
		_hablando = _previo
		set_process(true)
		return
	if not transporte.is_valid() and (Time.get_ticks_msec() < _sin_red_hasta or not Claves.hay(Voz.VARIABLE)):
		_local(texto)
		return
	if Time.get_ticks_msec() < _pausa_servicio_hasta:
		_local(texto)
		return
	_pedido = _trabajo(texto, id, ruta)
	if _pedido.is_empty():
		_local(texto)
		return
	_hablando = _pedido
	set_process(true)
	_abrir(false)


func preparar(frases: Array[String]) -> void:
	_precargas = frases.duplicate()
	_siguiente_precarga()


func _siguiente_precarga() -> void:
	if _precargas.is_empty() or not _previo.is_empty() or not _pedido.is_empty() or not _servicio_disponible():
		return
	var id: String = Voces.id_para(PERSONAJE, "", false)
	if not Voces.permitida(id, PERSONAJE, false):
		return
	while not _precargas.is_empty():
		var partes: PackedStringArray = _separar(_precargas.pop_front())
		var texto: String = partes[0] if not partes.is_empty() else ""
		var ruta: String = _ruta(texto, id)
		if texto.is_empty() or _intentos.has(ruta) or FileAccess.file_exists(ruta):
			continue
		_previo = _trabajo(texto, id, ruta)
		if not _previo.is_empty():
			_intentos[ruta] = true
			_abrir(true)
		return


func _servicio_disponible() -> bool:
	var ahora: int = Time.get_ticks_msec()
	return ahora >= _pausa_servicio_hasta and (transporte.is_valid() or (ahora >= _sin_red_hasta and Claves.hay(Voz.VARIABLE)))


func _trabajo(texto: String, id: String, ruta: String) -> Dictionary:
	var costo: int = PresupuestoVoz.costo(texto, Voz.MODELO)
	var hoy: String = PresupuestoVoz.hoy()
	if not Voz.presupuesto.reservar(costo, hoy):
		return {}
	return {"texto": texto, "id": id, "ruta": ruta, "costo": costo, "hoy": hoy,
		"pcm": PackedByteArray(), "completo": false}


func _abrir(preparado: bool) -> void:
	var trabajo: Dictionary = _previo if preparado else _pedido
	if transporte.is_valid():
		transporte.call(trabajo["texto"], trabajo["id"], Voz.MODELO,
			func(datos: PackedByteArray) -> void:
				if is_same(trabajo, _previo if preparado else _pedido):
					_fragmento(trabajo, datos),
			func(codigo: int) -> void:
				if is_same(trabajo, _previo if preparado else _pedido):
					_finalizado(preparado, codigo))
		return
	var cuerpo: String = JSON.stringify({"text": trabajo["texto"], "model_id": Voz.MODELO,
		"voice_settings": Voces.ajustes_de(PERSONAJE)})
	var flujo: FlujoVoz = _precarga if preparado else _audible
	flujo.abrir(str(trabajo["id"]), Claves.leer(Voz.VARIABLE), cuerpo)


func _fragmento(trabajo: Dictionary, datos: PackedByteArray) -> void:
	var audio: PackedByteArray = trabajo["pcm"]
	audio.append_array(datos)
	trabajo["pcm"] = audio


func _finalizado(preparado: bool, codigo: int) -> void:
	var trabajo: Dictionary = _previo if preparado else _pedido
	var flujo: FlujoVoz = _precarga if preparado else _audible
	if preparado:
		_previo = {}
	else:
		_pedido = {}
	var audio: PackedByteArray = trabajo["pcm"]
	var bien: bool = codigo == 200 and _audio_valido(audio)
	if bien:
		trabajo["completo"] = true
		_guardar(str(trabajo["ruta"]), audio)
	else:
		if codigo >= 400 or not transporte.is_valid() and not flujo.solicitud_enviada():
			_devolver(trabajo)
		var sin_servicio: bool = codigo in [0, 401, 403]
		if sin_servicio:
			_sin_red_hasta = Time.get_ticks_msec() + Voz.ENFRIAMIENTO_MS
		elif codigo == 429 or codigo >= 500:
			_pausa_servicio_hasta = Time.get_ticks_msec() + Voz.ENFRIAMIENTO_MS
		if is_same(_hablando, trabajo):
			_detener_audio(false)
			_local(str(trabajo["texto"]))
	_siguiente_precarga.call_deferred()


func _devolver(trabajo: Dictionary) -> void:
	if not trabajo.is_empty() and str(trabajo["hoy"]) == PresupuestoVoz.hoy():
		Voz.presupuesto.devolver(int(trabajo["costo"]), PresupuestoVoz.hoy())


static func _guardar(ruta: String, datos: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(Voz.CARPETA)
	var temporal: String = ruta + ".tmp"
	var archivo: FileAccess = FileAccess.open(temporal, FileAccess.WRITE)
	if archivo != null:
		var escrito: bool = archivo.store_buffer(datos)
		archivo.close()
		if escrito:
			DirAccess.rename_absolute(temporal, ruta)


func _sonar_cache(datos: PackedByteArray) -> void:
	_parar_reproductor()
	var pista: AudioStreamWAV = AudioStreamWAV.new()
	pista.format = AudioStreamWAV.FORMAT_16_BITS
	pista.mix_rate = FlujoVoz.MUESTRAS
	pista.data = _suavizar_final(datos)
	_reproductor.stream = pista
	Voz.ajustar_ritmo(_reproductor, velocidad())
	_reproductor.play()
	_anunciar("cache")


func _local(texto: String) -> void:
	_parar_reproductor()
	var disponible: bool = Voz._decir_local(texto, PERSONAJE, velocidad())
	respaldo_local.emit(disponible)
	if disponible:
		_local_simulada = Voz.respaldo.is_valid()
		_local_inicio = Time.get_ticks_msec()
		_local_hasta = _local_inicio + roundi(Voz._duracion_aproximada(texto) * 1000 / velocidad())
		_anunciar("local")


func _anunciar(origen: String) -> void:
	var ms: int = maxi(0, Time.get_ticks_msec() - _solicitado_en)
	inicio.emit(origen, ms)
	if origen != "local":
		print("Voz revisión | %s | primer audio: %d ms" % [origen, ms])


func _process(_delta: float) -> void:
	var pcm: PackedByteArray = _hablando["pcm"]
	var completo: bool = bool(_hablando["completo"])
	var cola: int = FUNDIDO_MUESTRAS if _pista_en_curso else 0
	if not _empezo and (pcm.size() >= INICIO_BYTES + cola * 2 or completo):
		_parar_reproductor()
		var pista: AudioStreamGenerator = AudioStreamGenerator.new()
		pista.mix_rate = FlujoVoz.MUESTRAS
		pista.buffer_length = BUFFER_S
		_reproductor.stream = pista
		Voz.ajustar_ritmo(_reproductor, velocidad())
		_reproductor.play()
		_generador = _reproductor.get_stream_playback() as AudioStreamGeneratorPlayback
		## Con el anillo vacio, get_frames_available da su capacidad fija para este stream.
		_capacidad = _generador.get_frames_available()
		_empezo = true
	if _generador == null:
		return
	## Enviar como maximo lo que cabe, preservando un byte suelto entre fragmentos HTTP.
	var libres: int = _generador.get_frames_available()
	var restantes: int = (pcm.size() - _leido) >> 1
	# Los últimos 40 ms se guardan hasta conocer el final y poder bajar su volumen progresivamente.
	var cuantos: int = mini(libres, restantes if completo else maxi(0, restantes - cola))
	## Si la red dejó el anillo vacío, acumular muestras antes de seguir evita reproducir a saltos.
	## Con más cortes, pedimos algo más de margen. Al finalizar se reproduce también una cola corta.
	if not completo and _leido > 0 and libres >= _capacidad and not _reproductor.stream_paused:
		_reanudar_frames = mini(_capacidad, maxi(REANUDAR_MIN, _reanudar_frames + REANUDAR_PASO))
		_reproductor.stream_paused = true
	if _reproductor.stream_paused and not completo and cuantos < _reanudar_frames:
		return
	if cuantos > 0:
		var muestras: PackedVector2Array = PackedVector2Array()
		muestras.resize(cuantos)
		for i: int in cuantos:
			var muestra: float = float(pcm.decode_s16(_leido + i * 2)) / 32768.0
			if completo and cola > 0:
				muestra *= _ganancia_final(restantes - i)
			muestras[i] = Vector2(muestra, muestra)
		## Si el anillo rechaza las muestras, el cursor se queda aquí y el siguiente cuadro vuelve a intentarlo.
		if not _generador.push_buffer(muestras):
			return
		var primera: bool = _leido == 0
		_leido += cuantos * 2
		_reproductor.stream_paused = false
		if primera:
			_anunciar("servicio")
	elif completo and libres >= _capacidad:
		_parar_reproductor()
		_hablando = {}
		set_process(false)


static func _ganancia_final(restantes: int) -> float:
	return minf(1.0, float(restantes - 1) / FUNDIDO_MUESTRAS)


static func _suavizar_final(datos: PackedByteArray) -> PackedByteArray:
	var total: int = datos.size() >> 1
	for i: int in range(maxi(0, total - FUNDIDO_MUESTRAS), total):
		var offset: int = i * 2
		datos.encode_s16(offset, roundi(float(datos.decode_s16(offset)) * _ganancia_final(total - i)))
	return datos


func _parar_reproductor() -> void:
	if _fundido != null and _fundido.is_valid():
		_fundido.kill()
	_reproductor.stop()
	_reproductor.stream_paused = false
	_reproductor.stream = null
	_reproductor.volume_db = 0.0


static func velocidad() -> float:
	return VELOCIDADES[clampi(int(Ajustes.leer("velocidad_voz")), 0, VELOCIDADES.size() - 1)]


func callar(fundir: bool = true, olvidar_precarga: bool = false) -> void:
	_frases.clear()
	_cola_voz.stop()
	_pista_en_curso = false
	_continua_en = 0
	if _subtitulo_hasta != 0:
		_subtitulo_hasta = 0
		subtitulo.emit("")
	_detener_audio(fundir, olvidar_precarga)


func _detener_audio(fundir: bool, olvidar_precarga: bool = false) -> void:
	_local_hasta = 0
	if not transporte.is_valid() and not _audible.solicitud_enviada():
		_devolver(_pedido)
	_audible.cerrar()
	_pedido = {}
	_hablando = {}
	_generador = null
	_leido = 0
	_reanudar_frames = 0
	_empezo = false
	set_process(false)
	if olvidar_precarga:
		if not transporte.is_valid() and not _precarga.solicitud_enviada():
			_devolver(_previo)
		_precarga.cerrar()
		_precargas.clear()
		_intentos.clear()
		_previo = {}
	if not Claves.aislado() and DisplayServer.get_name() != "headless" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()
	if fundir and _reproductor.playing:
		if _fundido != null and _fundido.is_valid():
			_fundido.kill()
		_fundido = create_tween().set_ignore_time_scale(true)
		_fundido.tween_property(_reproductor, "volume_db", -45.0, 0.07)
		_fundido.tween_callback(func() -> void:
			_reproductor.stop()
			_reproductor.stream = null)
	else:
		_parar_reproductor()
