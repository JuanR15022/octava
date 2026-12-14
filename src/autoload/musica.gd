extends Node
## Musica de fondo. Dos reproductores que se relevan con fundido: nunca hay cortes ni golpes de volumen.
## Las pistas son propias (tools/musica.py); la licencia de cada una esta en CREDITS.md.

const PISTAS: Dictionary = {
	"menu": "res://sonido/musica/menu.ogg",
	"sala": "res://sonido/musica/sala.ogg",
}
## La sala de juego suena mas bajo que el menu: acompana, no distrae.
const NIVEL: Dictionary = {"menu": 1.0, "sala": 0.6}

var pista: String = ""
var _voces: Array[AudioStreamPlayer] = []
var _activa: int = 0
var _fundidos: Array[Tween] = [null, null]
var _empuje: float = 0.0


func _ready() -> void:
	for i: int in 2:
		var voz: AudioStreamPlayer = AudioStreamPlayer.new()
		voz.bus = &"Musica"
		voz.volume_db = -80.0
		add_child(voz)
		_voces.append(voz)


## Cambia de pista con fundido cruzado. "" = silencio.
func poner(nueva: String, segundos: float = 1.8) -> void:
	if nueva == pista:
		return
	pista = nueva
	if DisplayServer.get_name() == "headless":
		return
	_fundir(_activa, 0.0, segundos)
	if nueva.is_empty() or not PISTAS.has(nueva) or not ResourceLoader.exists(str(PISTAS[nueva])):
		return
	_activa ^= 1
	var voz: AudioStreamPlayer = _voces[_activa]
	var audio: AudioStream = load(str(PISTAS[nueva]))
	if audio is AudioStreamOggVorbis:
		(audio as AudioStreamOggVorbis).loop = true
	voz.stream = audio
	voz.volume_db = -80.0
	voz.play()
	_fundir(_activa, float(NIVEL.get(nueva, 1.0)), segundos * 1.4)


## La sala sube un poco cuando la partida se tensa (de 0 a 1, segun src/ui/ambiente.gd). Solo en la sala de juego.
func animar(tension: float) -> void:
	var nuevo: float = clampf(tension, 0.0, 1.0)
	if absf(nuevo - _empuje) < 0.08:
		return
	_empuje = nuevo
	if pista == "sala":
		_fundir(_activa, float(NIVEL["sala"]) * (1.0 + 0.5 * _empuje), 1.6)


## Al salir del programa: corta y suelta las pistas para que nada quede abierto.
func cerrar() -> void:
	for i: int in 2:
		if _fundidos[i] != null:
			_fundidos[i].kill()
		_voces[i].stop()
		_voces[i].stream = null
	pista = ""


func _fundir(indice: int, destino: float, segundos: float) -> void:
	var voz: AudioStreamPlayer = _voces[indice]
	if _fundidos[indice] != null:
		_fundidos[indice].kill()
	if not voz.playing:
		return
	var desde: float = db_to_linear(voz.volume_db)
	var fundido: Tween = create_tween()
	_fundidos[indice] = fundido
	fundido.tween_method(func(v: float) -> void: voz.volume_db = linear_to_db(maxf(0.0001, v)), desde, destino,
		maxf(0.05, segundos)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if destino <= 0.0:
		fundido.tween_callback(voz.stop)
