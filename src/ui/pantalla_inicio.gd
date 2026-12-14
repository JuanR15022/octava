class_name PantallaInicio
extends Control
## Lo primero que se ve, y cuenta de donde sale el nombre: se enciende la lampara, un peon sube por su columna
## casilla a casilla hasta la octava fila, crece, le cae la corona (suena el salto de octava), estalla la luz y
## aparece el nombre. Unos cinco segundos; cualquier tecla, clic o boton del mando la salta.
## Todo sale de un solo reloj (_reloj) y del tamano de la ventana en ese instante: da igual si la ventana cambia
## de tamano a media entrada. En modo sobrio o sin animaciones se muestra quieta un momento.

signal terminado

const DURACION: float = 5.1
## El peon sale de la segunda fila; a que fila llega en cada salto y en que segundo aterriza.
const FILAS: Array[int] = [4, 5, 6, 7, 8]
const ATERRIZA: Array[float] = [0.85, 1.2, 1.5, 1.74, 1.94]
const SALTO: float = 0.22
const CRECE: Vector2 = Vector2(2.02, 2.6)
const CORONA: Vector2 = Vector2(2.6, 3.12)
const ESTALLA: float = 2.9

var marca: Marca
var _halo: ColorRect
var _polvo: Polvo
var _chispas: CPUParticles2D
var _titulo: Label
var _lema: Label
var _linea: ColorRect
var _fuente: FontVariation
var _reloj: float = 0.0
var _quieta: bool = false
var _hecho: bool = false
var _saltos_sonados: int = 0
var _sono_corona: bool = false
var _estallo: bool = false
var _pieza_por_precargar: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quieta = not Polvo.hace_falta()
	_halo = ColorRect.new()
	_halo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pintura: ShaderMaterial = ShaderMaterial.new()
	pintura.shader = load("res://src/ui/inicio.gdshader")
	_halo.material = pintura
	add_child(_halo)
	if not _quieta:
		_polvo = Polvo.new()
		add_child(_polvo)
	marca = Marca.new(210.0)
	# Aqui el logo cambia de tamano a mano (nace chico sobre su casilla): no puede tener un minimo.
	marca.custom_minimum_size = Vector2.ZERO
	marca.corona = 0.0
	add_child(marca)
	_chispas = CPUParticles2D.new()
	_chispas.emitting = false
	_chispas.one_shot = true
	_chispas.amount = 90
	_chispas.lifetime = 1.5
	_chispas.explosiveness = 0.96
	_chispas.direction = Vector2(0, -1)
	_chispas.spread = 180.0
	_chispas.gravity = Vector2(0, 110)
	_chispas.initial_velocity_min = 90.0
	_chispas.initial_velocity_max = 420.0
	_chispas.damping_min = 120.0
	_chispas.damping_max = 220.0
	_chispas.scale_amount_min = 1.5
	_chispas.scale_amount_max = 4.5
	var rampa: Gradient = Gradient.new()
	rampa.colors = PackedColorArray([Color(1.0, 0.95, 0.78, 1.0), Color(Estilo.ORO, 0.0)])
	_chispas.color_ramp = rampa
	add_child(_chispas)
	_fuente = Estilo.titular(10)
	_titulo = Estilo.titulo("OCTAVA", 92, Estilo.ORO)
	_titulo.add_theme_font_override("font", _fuente)
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_titulo)
	_linea = ColorRect.new()
	_linea.color = Color(Estilo.ORO, 0.75)
	_linea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_linea)
	_lema = Estilo.titulo(tr("LEMA"), 24, Estilo.TEXTO_SUAVE)
	_lema.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lema.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lema)
	if _quieta:
		# Sin animaciones: el cuadro final, quieto, un instante.
		_reloj = DURACION - 0.9
	_componer()


func _process(delta: float) -> void:
	if _pieza_por_precargar < 12:
		Tablero.precargar_pieza(str(Ajustes.leer("piezas")), _pieza_por_precargar)
		_pieza_por_precargar += 1
	_reloj += delta
	if not _quieta:
		while _saltos_sonados < ATERRIZA.size() and _reloj >= ATERRIZA[_saltos_sonados]:
			_saltos_sonados += 1
			Sonido.tocar("mover", Posicion.PEON, -5.0)
		if not _sono_corona and _reloj >= CORONA.x:
			_sono_corona = true
			Sonido.tocar("marca")
		if not _estallo and _reloj >= ESTALLA:
			_estallo = true
			_chispas.restart()
			_chispas.emitting = true
	_componer()
	queue_redraw()
	if _reloj >= DURACION:
		_terminar()


## Cuanto va de un tramo [desde, hasta], de 0 a 1.
func _tramo(desde: float, hasta: float) -> float:
	return clampf((_reloj - desde) / maxf(0.001, hasta - desde), 0.0, 1.0)


static func _suave(u: float) -> float:
	return u * u * (3.0 - 2.0 * u)


## Caida con rebotes (la corona al posarse).
static func _rebote(u: float) -> float:
	if u < 1.0 / 2.75:
		return 7.5625 * u * u
	if u < 2.0 / 2.75:
		var a: float = u - 1.5 / 2.75
		return 7.5625 * a * a + 0.75
	if u < 2.5 / 2.75:
		var b: float = u - 2.25 / 2.75
		return 7.5625 * b * b + 0.9375
	var c: float = u - 2.625 / 2.75
	return 7.5625 * c * c + 0.984375


func _celda() -> float:
	return clampf(size.y * 0.088, 36.0, 96.0)


## Centro de la casilla de esa fila en la columna por la que sube el peon.
func _casilla(fila: float) -> Vector2:
	var celda: float = _celda()
	return Vector2(size.x * 0.5, size.y * 0.5 + (4.5 - fila) * celda)


## Donde queda el logo ya crecido.
func _centro_logo() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.38)


func _lado_logo() -> float:
	return clampf(size.y * 0.25, 130.0, 300.0)


## En que fila (con decimales, a medio salto) va el peon y cuanto se levanta del tablero.
func _peon() -> Vector2:
	var fila: float = 2.0
	var altura: float = 0.0
	for i: int in FILAS.size():
		var desde: float = 2.0 if i == 0 else float(FILAS[i - 1])
		var dura: float = SALTO * (1.3 if i == 0 else 1.0)
		if _reloj >= ATERRIZA[i]:
			fila = float(FILAS[i])
		elif _reloj > ATERRIZA[i] - dura:
			var u: float = (_reloj - (ATERRIZA[i] - dura)) / dura
			fila = lerpf(desde, float(FILAS[i]), _suave(u))
			altura = sin(u * PI)
			break
	return Vector2(fila, altura)


func _componer() -> void:
	if size.x < 4.0 or size.y < 4.0:
		return
	var celda: float = _celda()
	var centro: Vector2 = _centro_logo()
	var lado: float = _lado_logo()
	var crece: float = _suave(_tramo(CRECE.x, CRECE.y))
	# El peon: primero chico sobre su casilla, despues crece hasta ser el logo.
	var peon: Vector2 = _peon()
	var en_columna: Vector2 = _casilla(peon.x) - Vector2(0.0, peon.y * celda * 0.34)
	var tamano: float = lerpf(celda * 0.92, lado, crece)
	var donde: Vector2 = en_columna.lerp(centro, crece)
	marca.size = Vector2(tamano, tamano)
	marca.position = (donde - marca.size * 0.5).round()
	marca.modulate.a = _tramo(0.25, 0.6)
	marca.corona = _rebote(_tramo(CORONA.x, CORONA.y)) if _reloj >= CORONA.x else 0.0
	marca.brillo = _tramo(CORONA.x + 0.12, ESTALLA + 0.1) * (1.0 - _suave(_tramo(ESTALLA + 0.1, ESTALLA + 1.3)))
	# La luz.
	var pintura: ShaderMaterial = _halo.material
	var luz: float = 0.22 * _suave(_tramo(0.0, 0.7)) + 0.5 * crece + 0.5 * _tramo(CORONA.x, ESTALLA)
	luz -= 0.42 * _suave(_tramo(ESTALLA + 0.2, ESTALLA + 1.6))
	pintura.set_shader_parameter("fuerza", luz)
	pintura.set_shader_parameter("centro", Vector2(donde.x / size.x, (donde.y - tamano * 0.12) / size.y))
	pintura.set_shader_parameter("onda", (_reloj - ESTALLA) * 0.75 if _reloj >= ESTALLA and _reloj < ESTALLA + 1.2 else -1.0)
	_chispas.position = centro - Vector2(0.0, lado * 0.3)
	if _polvo != null:
		_polvo.ajustar(size)
		_polvo.modulate.a = _tramo(0.2, 1.4)
	# El nombre, la linea y el lema.
	var letra: int = int(clampf(size.y * 0.105, 54.0, 132.0))
	var aparece: float = _tramo(ESTALLA + 0.05, ESTALLA + 0.75)
	_titulo.add_theme_font_size_override("font_size", letra)
	_fuente.spacing_glyph = int(lerpf(letra * 0.42, letra * 0.11, _suave(_tramo(ESTALLA + 0.05, ESTALLA + 1.0))))
	_titulo.size = Vector2(size.x, letra * 1.3)
	_titulo.position = Vector2(0.0, centro.y + lado * 0.5 + letra * 0.02).round()
	_titulo.modulate.a = aparece
	var ancho_linea: float = letra * 4.6 * _suave(_tramo(ESTALLA + 0.35, ESTALLA + 1.05))
	_linea.size = Vector2(ancho_linea, 2.0)
	_linea.position = Vector2((size.x - ancho_linea) * 0.5, _titulo.position.y + letra * 1.34).round()
	_lema.add_theme_font_size_override("font_size", int(clampf(letra * 0.27, 16.0, 34.0)))
	_lema.size = Vector2(size.x, letra * 0.5)
	_lema.position = Vector2(0.0, _linea.position.y + letra * 0.16).round()
	_lema.modulate.a = _suave(_tramo(ESTALLA + 0.6, ESTALLA + 1.3))


## La columna por la que sube el peon: ocho casillas apenas dibujadas, la que pisa se enciende y deja estela, y a
## la izquierda el numero de cada fila. Se desvanece cuando el peon llega arriba.
func _draw() -> void:
	if _quieta:
		return
	var visible_columna: float = _suave(_tramo(0.1, 0.5)) * (1.0 - _suave(_tramo(CRECE.x - 0.05, CRECE.x + 0.4)))
	if visible_columna <= 0.001:
		return
	var celda: float = _celda()
	var peon: Vector2 = _peon()
	var fuente: Font = Estilo.serif()
	for fila: int in range(1, 9):
		var centro: Vector2 = _casilla(float(fila))
		var marco: Rect2 = Rect2(centro - Vector2(celda, celda) * 0.5, Vector2(celda, celda))
		var oscura: bool = fila % 2 == 0
		draw_rect(marco, Color(Estilo.ORO, (0.1 if oscura else 0.045) * visible_columna))
		# Estela: las casillas por las que ya paso quedan encendidas un rato, mas la que pisa ahora.
		var pisada: float = clampf(1.0 - absf(peon.x - float(fila)) * 0.42, 0.0, 1.0) if float(fila) <= peon.x + 0.5 else 0.0
		if fila >= 2 and pisada > 0.0:
			draw_rect(marco, Color(Estilo.ORO, 0.34 * pisada * visible_columna))
		draw_rect(marco, Color(Estilo.ORO, 0.22 * visible_columna), false, 1.0)
		var llegada: float = 1.0 if fila == 8 and peon.x >= 7.5 else 0.0
		draw_string(fuente, centro + Vector2(-celda * 0.95, celda * 0.14), str(fila), HORIZONTAL_ALIGNMENT_CENTER, celda * 0.5,
			int(celda * 0.36), Color(Estilo.ORO.lightened(0.3 * llegada), (0.3 + 0.7 * llegada) * visible_columna))


## Cualquier tecla, clic o boton del mando salta la entrada (y ese toque no llega a lo que haya debajo).
func _input(evento: InputEvent) -> void:
	if _hecho or evento.is_echo() or not evento.is_pressed():
		return
	if evento is InputEventKey or evento is InputEventMouseButton or evento is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		_terminar()


func _terminar() -> void:
	if _hecho:
		return
	_hecho = true
	terminado.emit()
