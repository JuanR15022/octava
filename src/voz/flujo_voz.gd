class_name FlujoVoz
extends Node
## Lee el PCM de ElevenLabs por partes. Cada fotograma recoge una cantidad acotada sin esperar a la red.

signal fragmento(datos: PackedByteArray)
signal terminado(codigo: int)

const HOST: String = "api.elevenlabs.io"
const MUESTRAS: int = 24000
const MAX_BYTES: int = MUESTRAS * 2 * 75
const LIMITE_MS: int = 16000

var _cliente: HTTPClient
var _ruta: String
var _cabeceras: PackedStringArray
var _cuerpo: String
var _limite: int
var _enviado: bool
var _codigo: int
var _bytes: int


func _ready() -> void:
	set_process(false)


func abrir(voz_id: String, clave: String, cuerpo: String) -> void:
	cerrar()
	_cliente = HTTPClient.new()
	_cliente.read_chunk_size = 4096
	_ruta = "/v1/text-to-speech/%s/stream?output_format=pcm_24000" % voz_id
	_cabeceras = PackedStringArray(["xi-api-key: " + clave, "Content-Type: application/json",
		"Accept: application/octet-stream"])
	_cuerpo = cuerpo
	_limite = Time.get_ticks_msec() + LIMITE_MS
	_enviado = false
	_codigo = 0
	_bytes = 0
	if _cliente.connect_to_host(HOST, 443, TLSOptions.client()) != OK:
		_finalizar(0)
		return
	set_process(true)


func cerrar() -> void:
	if _cliente != null:
		_cliente.close()
		_cliente = null
	_cabeceras = PackedStringArray()
	_cuerpo = ""
	set_process(false)


func solicitud_enviada() -> bool:
	return _enviado


func _finalizar(codigo: int) -> void:
	cerrar()
	terminado.emit(codigo)


func _process(_delta: float) -> void:
	if Time.get_ticks_msec() >= _limite or _cliente.poll() != OK:
		_finalizar(0)
		return
	match _cliente.get_status():
		HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING:
			return
		HTTPClient.STATUS_CONNECTED:
			if not _enviado:
				var resultado: Error = _cliente.request(HTTPClient.METHOD_POST, _ruta, _cabeceras, _cuerpo)
				_enviado = resultado == OK
				_cabeceras = PackedStringArray()
				_cuerpo = ""
				if resultado != OK:
					_finalizar(0)
			else:
				_finalizar(_codigo if _codigo != 0 else _cliente.get_response_code())
		HTTPClient.STATUS_BODY:
			_codigo = _cliente.get_response_code()
			if _codigo != 200:
				_finalizar(_codigo)
				return
			## El limite evita que una respuesta larga vacie toda la cola de red en un solo fotograma.
			for i: int in 8:
				if _cliente.get_status() != HTTPClient.STATUS_BODY:
					break
				var datos: PackedByteArray = _cliente.read_response_body_chunk()
				if datos.is_empty():
					break
				_bytes += datos.size()
				if _bytes > MAX_BYTES:
					_finalizar(0)
					return
				fragmento.emit(datos)
		_:
			_finalizar(0)
