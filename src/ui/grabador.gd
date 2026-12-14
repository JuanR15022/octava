class_name Grabador
extends Node
## Graba un momento de la partida como GIF animado: las jugadas que llevan a el, la jugada misma y un rotulo.
## Los cuadros salen de un tablero de verdad dibujado fuera de la pantalla, asi el GIF se ve como el juego
## (mismo tablero, mismas piezas, la misma animacion). Si el nodo se borra a media grabacion, todo muere con el.

signal avance(fraccion: float)

const ANCHO: int = 480
const ALTO: int = 568
const LADO: float = 400.0
const POR_SEGUNDO: int = 10
## Cuantas medias jugadas anteriores se muestran para dar contexto.
const PREVIAS: int = 3

var _reloj: Timer
var _cuadros: Array[Image] = []
var _duraciones: PackedInt32Array = PackedInt32Array()


## Que medias jugadas se ven: de x (la primera que se anima) a y (el momento). (-1, -1) si el indice no vale.
static func plan(total: int, indice: int) -> Vector2i:
	if indice < 0 or indice >= total:
		return Vector2i(-1, -1)
	return Vector2i(maxi(0, indice - PREVIAS), indice)


func _ready() -> void:
	_reloj = Timer.new()
	_reloj.one_shot = true
	add_child(_reloj)


func _esperar(segundos: float) -> void:
	_reloj.start(segundos)
	await _reloj.timeout


## Devuelve los bytes del GIF, o vacio si no se pudo (sin pantalla o indice fuera de la partida).
## "titulo" va arriba (quien juega); "pie" aparece al llegar el momento, con su color.
func grabar(partida: Partida, indice: int, titulo: String, pie: String, color_pie: Color) -> PackedByteArray:
	var tramo: Vector2i = plan(partida.jugadas.size(), indice)
	if tramo.x < 0 or not Exportar.puede_dibujar():
		return PackedByteArray()
	var vista: SubViewport = SubViewport.new()
	vista.size = Vector2i(ANCHO, ALTO)
	vista.transparent_bg = false
	vista.msaa_2d = Viewport.MSAA_4X
	vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vista)
	var raiz: Control = Control.new()
	raiz.theme = Estilo.tema()
	raiz.size = Vector2(ANCHO, ALTO)
	vista.add_child(raiz)
	var fondo: ColorRect = ColorRect.new()
	fondo.color = Estilo.FONDO
	fondo.size = Vector2(ANCHO, ALTO)
	raiz.add_child(fondo)
	var logo: Marca = Marca.new(26.0)
	logo.position = Vector2(14, 8)
	logo.size = Vector2(26, 26)
	raiz.add_child(logo)
	var nombre: Label = Label.new()
	nombre.text = "OCTAVA"
	nombre.add_theme_font_override("font", Estilo.titular(5))
	nombre.add_theme_font_size_override("font_size", 17)
	nombre.add_theme_color_override("font_color", Estilo.ORO)
	nombre.position = Vector2(48, 9)
	raiz.add_child(nombre)
	var arriba: Label = Label.new()
	arriba.text = titulo
	arriba.add_theme_font_size_override("font_size", 14)
	arriba.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	arriba.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	arriba.clip_text = true
	arriba.position = Vector2(170, 11)
	arriba.size = Vector2(ANCHO - 184, 22)
	raiz.add_child(arriba)
	var tablero: Tablero = Tablero.new()
	tablero.interactivo = false
	tablero.mudo = true
	raiz.add_child(tablero)
	tablero.cambiar_lado(LADO)
	tablero.position = Vector2((ANCHO - LADO) * 0.5, 62)
	var abajo: Label = Label.new()
	abajo.add_theme_font_override("font", Estilo.serif())
	abajo.add_theme_font_size_override("font_size", 25)
	abajo.add_theme_color_override("font_color", color_pie)
	abajo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	abajo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	abajo.clip_text = true
	abajo.position = Vector2(10, 506)
	abajo.size = Vector2(ANCHO - 20, 52)
	raiz.add_child(abajo)

	var p: Posicion = partida.posicion_inicial()
	p.ajedrez960 = partida.posicion.ajedrez960
	for n: int in tramo.x:
		p.hacer(partida.jugadas[n])
	tablero.poner(p, partida.jugadas[tramo.x - 1] if tramo.x > 0 else 0)
	_cuadros = []
	_duraciones = PackedInt32Array()
	# Dos cuadros para que el tablero ya este pintado antes de la primera foto.
	await _esperar(0.12)
	_foto(vista, 70)
	for n: int in range(tramo.x, tramo.y + 1):
		tablero.animar(partida.jugadas[n])
		var pasos: int = 0
		# Se fotografia mientras la pieza viaja y un poco mas (los fragmentos de una captura), con tope por si acaso.
		while pasos < 40 and (tablero.ocupado or pasos < 5):
			await _esperar(1.0 / POR_SEGUNDO)
			_foto(vista, 100 / POR_SEGUNDO)
			pasos += 1
		if n < tramo.y:
			_duraciones[_duraciones.size() - 1] = 45
	abajo.text = pie
	await _esperar(0.12)
	_foto(vista, 260)
	vista.queue_free()
	if _cuadros.is_empty():
		return PackedByteArray()

	var gif: Gif = Gif.new()
	@warning_ignore("integer_division")
	var muestras: Array[Image] = [_cuadros[0], _cuadros[_cuadros.size() / 2], _cuadros[_cuadros.size() - 1]]
	if not gif.empezar(ANCHO, ALTO, muestras):
		return PackedByteArray()
	for n: int in _cuadros.size():
		gif.agregar(_cuadros[n], _duraciones[n])
		avance.emit(float(n + 1) / _cuadros.size())
		# Codificar tarda: se suelta el control en cada cuadro para que la ventana no se quede quieta.
		await _esperar(0.005)
	_cuadros = []
	return gif.cerrar()


func _foto(vista: SubViewport, centesimas: int) -> void:
	var imagen: Image = vista.get_texture().get_image()
	if imagen != null and imagen.get_width() == ANCHO:
		_cuadros.append(imagen)
		_duraciones.append(centesimas)
