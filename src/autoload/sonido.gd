extends Node
## Sonidos del tablero, fabricados aqui mismo (sin archivos de terceros): cada material tiene su timbre y cada pieza
## su peso. Un peon suena ligero; una torre, grave.

const FRECUENCIA: int = 44100
const MATERIALES: Dictionary = {
	"madera": {"modos": [240.0, 530.0, 910.0], "caida": 26.0, "chasquido": 0.5, "brillo": 0.25},
	"marmol": {"modos": [820.0, 1900.0, 3300.0], "caida": 42.0, "chasquido": 0.9, "brillo": 0.7},
	"porcelana": {"modos": [1300.0, 2900.0, 4700.0], "caida": 30.0, "chasquido": 0.7, "brillo": 0.9},
}
## Sonidos que no dependen del material ni de la pieza y que no se desafinan al azar.
const FIJOS: Array[String] = ["marca", "ui_clic", "ui_pasar", "jaque", "promocion", "victoria", "derrota", "tablas", "latido", "ilegal",
	"acierto", "fallo", "logro"]
const PESOS: Array[float] = [1.0, 0.75, 1.0, 1.0, 1.25, 1.4, 1.5]
const VIGENCIA_PASAR_MS: int = 150
## Golpes de pieza (mover, capturar, enroque) en tres versiones algo distintas (timbre y chasquido): una partida
## entera con un solo golpe repetido suena a maquina.
const VARIANTES: int = 3

var material: String = "madera":
	set(nuevo):
		material = nuevo
		if is_node_ready():
			_precargar_material(nuevo)
var _voces: Array[AudioStreamPlayer] = []
var _siguiente: int = 0
var _cache: Dictionary = {}
var _preparando: Dictionary = {}
var _por_fabricar: Array[Dictionary] = []
var _al_llegar: Dictionary = {}
var _tarea: int = -1
var _azar: RandomNumberGenerator = RandomNumberGenerator.new()
var _foco: float = 1.0
## Todo callado en esta sesion (las herramientas de prueba lo piden con -- --silencio); no toca los ajustes guardados.
var silencio: bool = false
var _tween_foco: Tween
## Ultima version que sono de cada golpe: la siguiente nunca es la misma.
var _ultima_variante: Dictionary = {}
## El chasquido de cada version sale de otro ruido (se fija antes de fabricar; cada hilo fabrica un sonido a la vez).
var _semilla_ruido: float = 0.0


func _ready() -> void:
	_azar.seed = 1
	_crear_buses()
	for i: int in 8:
		var voz: AudioStreamPlayer = AudioStreamPlayer.new()
		voz.bus = &"Efectos"
		add_child(voz)
		_voces.append(voz)
	# Diferido: al arrancar con un guion (pruebas, herramientas) Ajustes aun no esta listo en este punto.
	_enlazar.call_deferred()
	if DisplayServer.get_name() != "headless":
		## El primer peon puede moverse mientras se preparan las fanfarrias mas largas.
		_encolar("mover", material, Posicion.PEON)
		for evento: String in FIJOS:
			_encolar(evento, material, 1)
		_precargar_material(material)


func _enlazar() -> void:
	aplicar_volumenes()
	Ajustes.cambiado.connect(func(clave: String) -> void:
		if clave.begins_with("volumen"):
			aplicar_volumenes())


## Tres canales bajo el general: asi efectos, musica y voz se bajan por separado.
func _crear_buses() -> void:
	for nombre: String in ["Efectos", "Musica", "Voz"]:
		if AudioServer.get_bus_index(nombre) < 0:
			AudioServer.add_bus()
			var indice: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(indice, nombre)
			AudioServer.set_bus_send(indice, &"Master")


## El oido no oye lineal: el deslizador al 50 % debe sonar "a la mitad", por eso va al cuadrado.
static func a_db(valor: float) -> float:
	return linear_to_db(maxf(0.0001, valor * valor))


func aplicar_volumenes() -> void:
	var canales: Dictionary = {"Master": "volumen", "Efectos": "volumen_efectos", "Musica": "volumen_musica", "Voz": "volumen_voz"}
	for nombre: Variant in canales:
		var indice: int = AudioServer.get_bus_index(str(nombre))
		var valor: float = float(Ajustes.leer(str(canales[nombre])))
		if str(nombre) == "Master":
			valor *= 0.0 if silencio else _foco
		AudioServer.set_bus_volume_db(indice, a_db(valor))
		AudioServer.set_bus_mute(indice, valor <= 0.001)


## Con la ventana en segundo plano el programa baja la voz poco a poco (y la recupera igual al volver).
func en_segundo_plano(lejos: bool) -> void:
	var destino: float = 0.0 if lejos and bool(Ajustes.leer("silenciar_sin_foco")) else 1.0
	if _tween_foco != null:
		_tween_foco.kill()
	_tween_foco = create_tween()
	_tween_foco.tween_method(func(v: float) -> void:
		_foco = v
		aplicar_volumenes(), _foco, destino, 0.6)


## Eventos: mover, capturar, capturar_dama, enroque, jaque, promocion, victoria, derrota, tablas, latido, ilegal, inicio,
## marca (el salto de octava del logo), acierto, fallo, logro, ui_clic, ui_pasar.
## "db" baja ese golpe en concreto (la partida de exhibicion del menu suena de fondo, mas bajo).
func tocar(evento: String, tipo_pieza: int = 1, db: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless" or float(Ajustes.leer("volumen")) <= 0.0:
		return
	var fijo: bool = evento in FIJOS
	var clave: String = _clave(evento, material, tipo_pieza)
	if not fijo:
		clave = _clave(evento, material, tipo_pieza, _elegir_variante(evento, material, tipo_pieza))
	if _cache.has(clave):
		_reproducir(_cache[clave], fijo, db)
	else:
		_al_llegar[clave] = {"fijo": fijo, "db": db, "hasta": Time.get_ticks_msec() + VIGENCIA_PASAR_MS}
		_encolar(evento, material, tipo_pieza, true)


## Que version del golpe suena: nunca la misma que la vez anterior, y solo una que ya este hecha (las que faltan se
## encargan para despues). Si solo hay una hecha, suena esa. Anota la que de verdad suena.
func _elegir_variante(evento: String, mat: String, tipo_pieza: int) -> int:
	var grupo: String = _clave(evento, mat, tipo_pieza)
	var anterior: int = int(_ultima_variante.get(grupo, -1))
	var listas: Array[int] = []
	for v: int in VARIANTES:
		if _cache.has(_clave(evento, mat, tipo_pieza, v)):
			if v != anterior:
				listas.append(v)
		elif v != anterior:
			_encolar(evento, mat, tipo_pieza, false, v)
	var elegida: int = listas[_azar.randi_range(0, listas.size() - 1)] if not listas.is_empty() else maxi(anterior, 0)
	_ultima_variante[grupo] = elegida
	return elegida


func _reproducir(pista: AudioStreamWAV, fijo: bool, db: float) -> void:
	var voz: AudioStreamPlayer = _voces[_siguiente]
	_siguiente = (_siguiente + 1) % _voces.size()
	voz.stream = pista
	voz.pitch_scale = 1.0 if fijo else _azar.randf_range(0.96, 1.04)
	voz.volume_db = db + (0.0 if fijo else _azar.randf_range(-1.5, 0.5))
	voz.play()


func _precargar_material(tipo: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_encolar("inicio", tipo, 1)
	_encolar("enroque", tipo, 6)
	_encolar("capturar_dama", tipo, 5)
	for pieza: int in range(1, 7):
		_encolar("mover", tipo, pieza)
		_encolar("capturar", tipo, pieza)
	for variante: int in range(1, VARIANTES):
		_encolar("enroque", tipo, 6, false, variante)
		for pieza: int in range(1, 7):
			_encolar("mover", tipo, pieza, false, variante)
			_encolar("capturar", tipo, pieza, false, variante)


## La version 0 se llama como siempre; las otras llevan su numero.
static func _clave(evento: String, tipo: String, pieza: int, variante: int = 0) -> String:
	if evento in FIJOS:
		return evento
	## La rotura de la dama siempre tiene el mismo peso, sea quien sea la atacante.
	if evento == "capturar_dama":
		pieza = Posicion.DAMA
	return "%s/%s/%d" % [evento, tipo, pieza] if variante == 0 else "%s/%s/%d/%d" % [evento, tipo, pieza, variante]


func _encolar(evento: String, tipo: String, pieza: int, urgente: bool = false, variante: int = 0) -> void:
	var clave: String = _clave(evento, tipo, pieza, variante)
	if _cache.has(clave):
		return
	if _preparando.has(clave):
		if urgente:
			for i: int in _por_fabricar.size():
				if _por_fabricar[i]["clave"] == clave:
					_por_fabricar.push_front(_por_fabricar.pop_at(i))
					break
		return
	_preparando[clave] = true
	var pedido: Dictionary = {"clave": clave, "evento": evento, "material": tipo, "pieza": pieza, "variante": variante}
	if urgente:
		_por_fabricar.push_front(pedido)
	else:
		_por_fabricar.append(pedido)
	_siguiente_sonido()


func _siguiente_sonido() -> void:
	if _tarea != -1 or _por_fabricar.is_empty():
		return
	_tarea = WorkerThreadPool.add_task(_fabricar_en_hilo.bind(_por_fabricar.pop_front()))


func _fabricar_en_hilo(pedido: Dictionary) -> void:
	var pista: AudioStreamWAV = _fabricar(pedido["evento"], pedido["material"], PESOS[clampi(pedido["pieza"], 0, 6)],
		int(pedido.get("variante", 0)))
	_audio_listo.call_deferred(pedido["clave"], pista)


func _audio_listo(clave: String, pista: AudioStreamWAV) -> void:
	WorkerThreadPool.wait_for_task_completion(_tarea)
	_tarea = -1
	_cache[clave] = pista
	_preparando.erase(clave)
	var pendiente: Dictionary = _al_llegar.get(clave, {})
	_al_llegar.erase(clave)
	## El sonido de pasar por un botón pierde su sentido enseguida. Los demás confirman una acción o un resultado.
	if not pendiente.is_empty() and (clave != "ui_pasar" or int(pendiente["hasta"]) > Time.get_ticks_msec()) \
			and float(Ajustes.leer("volumen")) > 0.0:
		_reproducir(pista, pendiente["fijo"], pendiente["db"])
	_siguiente_sonido()


func _exit_tree() -> void:
	if _tarea != -1:
		WorkerThreadPool.wait_for_task_completion(_tarea)


func _fabricar(evento: String, tipo: String, peso: float, variante: int = 0) -> AudioStreamWAV:
	## Cada sonido parte de la misma semilla de ruido (la de su variante la pone _golpe): asi un clic de interfaz suena
	## igual siempre, sin heredar la del ultimo golpe fabricado.
	_semilla_ruido = 0.0
	var m: Dictionary = (MATERIALES.get(tipo, MATERIALES["madera"]) as Dictionary).duplicate(true)
	if variante > 0:
		## Otra version del mismo golpe: los modos un poco corridos (otra veta, otro punto de apoyo) y otro chasquido.
		var corrimiento: Array[float] = [1.0, 1.045, 0.96]
		var modos: Array = []
		for i: int in (m["modos"] as Array).size():
			modos.append(float(m["modos"][i]) * corrimiento[variante % 3] * (1.0 + 0.02 * i * (variante - 1.5)))
		m["modos"] = modos
		m["chasquido"] = float(m["chasquido"]) * (0.8 + 0.25 * variante)
		m["semilla"] = variante
	var muestras: PackedFloat32Array = PackedFloat32Array()
	match evento:
		"mover":
			muestras = _vacio(0.22)
			_golpe(muestras, 0.0, m, peso, 0.7)
		"capturar":
			muestras = _vacio(0.4)
			_golpe(muestras, 0.0, m, peso, 1.0)
			_ruido(muestras, 0.01, 0.16, 0.45 * float(m["chasquido"]), 30.0)
			_golpe(muestras, 0.05, m, peso * 1.3, 0.5)
		"capturar_dama":
			muestras = _vacio(0.9)
			_golpe(muestras, 0.0, m, 1.5, 1.0)
			_ruido(muestras, 0.01, 0.3, 0.55, 14.0)
			_tono(muestras, 0.0, 70.0, 0.6, 7.0)
			_tono(muestras, 0.06, 1560.0, 0.12, 5.0)
			_tono(muestras, 0.1, 2340.0, 0.08, 6.0)
		"enroque":
			muestras = _vacio(0.4)
			_golpe(muestras, 0.0, m, 1.5, 0.7)
			_golpe(muestras, 0.11, m, 1.25, 0.6)
		"jaque":
			muestras = _vacio(0.7)
			_tono(muestras, 0.0, 587.3, 0.28, 6.0)
			_tono(muestras, 0.0, 880.0, 0.16, 7.0)
		"promocion":
			muestras = _vacio(0.9)
			_tono(muestras, 0.0, 523.3, 0.2, 7.0)
			_tono(muestras, 0.09, 659.3, 0.2, 7.0)
			_tono(muestras, 0.18, 784.0, 0.2, 6.0)
			_tono(muestras, 0.27, 1046.5, 0.22, 4.5)
		"victoria":
			muestras = _vacio(1.8)
			for nota: Array in [[0.0, 261.6], [0.0, 329.6], [0.12, 392.0], [0.24, 523.3]]:
				_tono(muestras, nota[0], nota[1], 0.17, 2.4)
		"derrota":
			muestras = _vacio(1.8)
			for nota: Array in [[0.0, 220.0], [0.0, 261.6], [0.15, 196.0], [0.3, 146.8]]:
				_tono(muestras, nota[0], nota[1], 0.17, 2.4)
		"tablas":
			muestras = _vacio(1.4)
			_tono(muestras, 0.0, 293.7, 0.18, 3.0)
			_tono(muestras, 0.0, 440.0, 0.14, 3.0)
		"latido":
			muestras = _vacio(0.5)
			_tono(muestras, 0.0, 58.0, 0.8, 22.0)
			_tono(muestras, 0.17, 52.0, 0.55, 22.0)
		"ilegal":
			muestras = _vacio(0.15)
			_tono(muestras, 0.0, 130.0, 0.3, 40.0)
		"marca":
			# El logo sonoro: re y su octava, como el peon que llega a la octava fila.
			muestras = _vacio(2.6)
			_tono(muestras, 0.0, 293.66, 0.26, 2.2)
			_tono(muestras, 0.0, 587.33, 0.05, 3.0)
			_tono(muestras, 0.28, 587.33, 0.3, 1.7)
			_tono(muestras, 0.28, 1174.66, 0.07, 2.6)
			_tono(muestras, 0.28, 880.0, 0.05, 2.2)
		"acierto":
			muestras = _vacio(0.7)
			_tono(muestras, 0.0, 659.3, 0.2, 8.0)
			_tono(muestras, 0.08, 987.8, 0.22, 6.0)
		"fallo":
			muestras = _vacio(0.5)
			_tono(muestras, 0.0, 207.7, 0.22, 9.0)
			_tono(muestras, 0.0, 155.6, 0.2, 9.0)
		"logro":
			muestras = _vacio(1.6)
			for nota: Array in [[0.0, 587.3], [0.1, 740.0], [0.2, 880.0], [0.32, 1174.7]]:
				_tono(muestras, nota[0], nota[1], 0.16, 3.2)
		"ui_clic":
			muestras = _vacio(0.08)
			_tono(muestras, 0.0, 420.0, 0.1, 70.0)
			_ruido(muestras, 0.0, 0.008, 0.08, 300.0)
		"ui_pasar":
			muestras = _vacio(0.05)
			_tono(muestras, 0.0, 620.0, 0.03, 110.0)
		_:
			muestras = _vacio(0.5)
			_golpe(muestras, 0.0, m, 1.0, 0.6)
			_golpe(muestras, 0.13, m, 1.2, 0.5)
	return _a_wav(muestras, 0.9 if not evento.begins_with("ui_") else 0.12)


func _vacio(segundos: float) -> PackedFloat32Array:
	var muestras: PackedFloat32Array = PackedFloat32Array()
	muestras.resize(int(segundos * FRECUENCIA))
	return muestras


## Golpe de una pieza contra el tablero: varios modos de vibracion que se apagan rapido, mas un chasquido de contacto.
func _golpe(muestras: PackedFloat32Array, inicio: float, m: Dictionary, peso: float, fuerza: float) -> void:
	_semilla_ruido = float(m.get("semilla", 0))
	var modos: Array = m["modos"]
	for i: int in modos.size():
		var frecuencia: float = float(modos[i]) / (0.55 + 0.45 * peso)
		var volumen: float = fuerza * (0.5 if i == 0 else float(m["brillo"]) * 0.4 / float(i))
		_tono(muestras, inicio, frecuencia, volumen, float(m["caida"]) * (1.0 + 0.5 * i))
	_tono(muestras, inicio, 95.0 / (0.6 + 0.4 * peso), fuerza * 0.35 * peso, 38.0)
	_ruido(muestras, inicio, 0.012, fuerza * 0.5 * float(m["chasquido"]), 260.0)


func _tono(muestras: PackedFloat32Array, inicio: float, frecuencia: float, volumen: float, caida: float) -> void:
	var desde: int = int(inicio * FRECUENCIA)
	var paso: float = TAU * frecuencia / FRECUENCIA
	for i: int in range(desde, muestras.size()):
		var t: float = float(i - desde) / FRECUENCIA
		var envolvente: float = exp(-caida * t) * minf(1.0, t * 900.0)
		if envolvente < 0.0005 and t > 0.01:
			break
		muestras[i] += sin(paso * (i - desde)) * volumen * envolvente


func _ruido(muestras: PackedFloat32Array, inicio: float, duracion: float, volumen: float, caida: float) -> void:
	var desde: int = int(inicio * FRECUENCIA)
	var hasta: int = mini(muestras.size(), desde + int(duracion * FRECUENCIA))
	var previo: float = 0.0
	var azar: RandomNumberGenerator = RandomNumberGenerator.new()
	azar.seed = hash(Vector3(duracion, caida, _semilla_ruido))
	for i: int in range(desde, hasta):
		var t: float = float(i - desde) / FRECUENCIA
		previo = previo * 0.55 + azar.randf_range(-1.0, 1.0) * 0.45
		muestras[i] += previo * volumen * exp(-caida * t)


func _a_wav(muestras: PackedFloat32Array, techo: float = 0.9) -> AudioStreamWAV:
	var pico: float = 0.001
	for v: float in muestras:
		pico = maxf(pico, absf(v))
	var escala: float = minf(1.0, techo / pico)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(muestras.size() * 2)
	for i: int in muestras.size():
		bytes.encode_s16(i * 2, int(clampf(muestras[i] * escala, -1.0, 1.0) * 32767.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = FRECUENCIA
	wav.stereo = false
	wav.data = bytes
	return wav
