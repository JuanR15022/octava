extends Node
## Preferencias del jugador, guardadas en user://ajustes.json.
## poner() avisa siempre (el ajuste vale en la sesion aunque el disco falle); si no se pudo escribir,
## ultimo_guardado_ok queda en false y la pantalla de ajustes lo dice.

signal cambiado(clave: String)

const RUTA: String = "user://ajustes.json"
const DEFECTO: Dictionary = {
	"volumen": 0.8,           # general
	"volumen_efectos": 1.0,
	"volumen_musica": 0.55,
	"silenciar_sin_foco": true,
	"sobrio": false,          # sin particulas, sin camara lenta, sin temblor, sin transiciones
	"velocidad": 1.0,         # 0 = sin animacion; 2 = el doble de rapida
	"tablero": "nogal",
	"piezas": "chessnut",
	"giro_auto": true,        # con un amigo, el tablero gira solo
	"coordenadas": true,
	"destinos": true,         # puntos en las casillas a las que puede ir la pieza elegida
	"letras_es": true,        # C, A, T, D, R en vez de N, B, R, Q, K
	"confirmar_rendicion": true,
	"nivel": 3,
	"ritmo": "10+0",
	"color": 0,               # 0 blancas, 1 negras, 2 al azar
	"idioma": "es",
	"pantalla_completa": false,
	"escala": 1.0,            # tamano de toda la interfaz
	# Quien habla y como (src/voz/hablar.gd): 0 apagado, 1 solo texto, 2 voz y texto. "hablar" es el mando general.
	"hablar": 2,
	"hablar_rival": 2,        # el rival y sus frases
	"hablar_narrador": 2,     # el comentarista (solo cuenta lo que se ve en el tablero) y la cronica
	"hablar_calidad": 0,      # el entrenador avisa la calidad de cada jugada EN la partida: es ayuda, apagada de fabrica
	"hablar_por_que": 2,      # la voz del "por que" (su texto se muestra siempre que se pide)
	"revision_automatica": true,
	"revision_silenciada": false,
	"volumen_voz": 0.9,
	"velocidad_voz": 1,
	"voz_narrador": "george", # clave de src/voz/voces.gd
	"voz_tope": 30000,        # creditos de voz al mes; interno, no se muestra en ninguna pantalla (src/voz/presupuesto_voz.gd)
	"ia_redacta": true,       # el redactor vuelve a escribir las explicaciones (src/voz/redactor.gd); sin clave no hace nada
	"sabe_mover": false,       # ya hizo su primera jugada: la pista de como mover no vuelve a salir (src/ui/tablero.gd)
	"mis_usuarios": "",       # nombres del dueno en otros sitios (lichess, chess.com), separados por comas: para saber que partidas importadas son suyas (src/bots/bot_juan.gd)
	"bot_juan_exigente": false,  # Bot Juan juega 100 puntos por encima del nivel del dueno
	"voz_juan_verificada": false,  # solo lo enciende Juan cuando su voz quede verificada; solo vale para "Bot Juan"
	"vista_3d": false,        # tablero en 3D (src/ui/vista3d/tablero_3d.gd) en partida, revision, menu y ajustes
	"calidad_3d": 2,          # 0 baja, 1 media, 2 alta, 3 ultra (src/ui/vista3d/calidad_3d.gd)
	"limite_fps": 0,          # 0 = los de la pantalla (sincronia vertical); 30, 60 o 120
	"piezas_3d": "clasico",   # juego de piezas de la vista 3D: "clasico" (esculpido, CC0) o "torneado" (src/ui/vista3d/piezas_3d.gd)
	"fondo_3d": "estudio",    # lo que rodea al tablero 3D: "estudio", "sala" o "ninguno" (src/ui/vista3d/fondo_3d.gd)
	"camara_3d": true,        # la camara 3D se mueve un poco sola y se acerca en capturas, jaques, promociones y mate
}

var ultimo_guardado_ok: bool = true
var _datos: Dictionary = DEFECTO.duplicate()


func _ready() -> void:
	_preparar_mando()
	_cargar()
	# El idioma lo elige el jugador, no el idioma de Windows.
	TranslationServer.set_locale(str(_datos["idioma"]))


## Godot trae "aceptar" y "cancelar" solo con teclas; aqui se les suman los botones del mando (en uno de PlayStation,
## la equis y el circulo). Sin esto el mando mueve el foco con la cruceta pero no puede pulsar nada.
func _preparar_mando() -> void:
	for par: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var boton: InputEventJoypadButton = InputEventJoypadButton.new()
		boton.button_index = par[1]
		boton.device = -1
		if not InputMap.action_has_event(str(par[0]), boton):
			InputMap.action_add_event(str(par[0]), boton)


## El tamano de la interfaz con que conviene empezar en una pantalla de ese alto: 100 % hasta 1080, 130 % en 1440,
## 200 % en 4K. Solo se usa la primera vez (sin ajustes guardados); despues manda lo que elija el jugador.
static func escala_para(alto_pantalla: int) -> float:
	var mejor: float = 1.0
	for escala: float in [1.0, 1.15, 1.3, 1.5, 1.75, 2.0]:
		if escala <= float(alto_pantalla) / 1080.0 + 0.04:
			mejor = escala
	return mejor


func _cargar() -> void:
	var leido: Variant = Guardado.leer_json(RUTA, null)
	if leido == null and DisplayServer.get_name() != "headless":
		_datos["escala"] = escala_para(DisplayServer.screen_get_size().y)
	if leido is Dictionary:
		for clave: Variant in leido:
			if DEFECTO.has(clave) and typeof(leido[clave]) == typeof(DEFECTO[clave]):
				_datos[clave] = leido[clave]
			elif DEFECTO.has(clave) and DEFECTO[clave] is int and leido[clave] is float:
				_datos[clave] = int(leido[clave])


func leer(clave: String) -> Variant:
	return _datos.get(clave, DEFECTO.get(clave))


func poner(clave: String, valor: Variant) -> void:
	if _datos.get(clave) == valor:
		return
	_datos[clave] = valor
	ultimo_guardado_ok = Guardado.escribir_json(RUTA, _datos)
	if clave == "idioma":
		TranslationServer.set_locale(str(valor))
	cambiado.emit(clave)


## Vuelve todo a los valores de fabrica (menos el idioma, que el jugador ya eligio).
func restablecer() -> void:
	for clave: Variant in DEFECTO:
		if str(clave) != "idioma":
			poner(str(clave), DEFECTO[clave])
