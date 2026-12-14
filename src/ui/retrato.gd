class_name Retrato
extends Control
## El retrato de un rival dentro de un medallon. Si hay ilustraciones suyas en arte/rivales/<id>/ (una por
## expresion: neutral, pensando, contento, molesto, sorprendido) se usan, con un fundido suave al cambiar de cara;
## si no, lo dibuja el programa. Todos son personajes inventados.
## El animo solo lo mueven cosas que se ven en el tablero (un jaque, una captura, que le toca pensar, el final):
## nunca la evaluacion del motor.

enum Animo { NEUTRO, CONTENTO, SERIO, SORPRENDIDO, PENSANDO }

## El archivo de cada expresion.
const ARCHIVOS: Dictionary = {Animo.NEUTRO: "neutral", Animo.CONTENTO: "contento", Animo.SERIO: "molesto",
	Animo.SORPRENDIDO: "sorprendido", Animo.PENSANDO: "pensando"}
const FUNDIDO: float = 0.35

## Donde estan las ilustraciones (las pruebas lo cambian).
static var carpeta: String = "res://arte/rivales"
static var _imagenes: Dictionary = {}
static var _cargando: Dictionary = {}

var rival: Dictionary = {}:
	set(valor):
		rival = valor
		if is_node_ready():
			_preparar()
		queue_redraw()
var animo: int = Animo.NEUTRO:
	set(valor):
		if valor == animo:
			return
		var antes: Texture2D = imagen(str(rival.get("id", "")), animo)
		animo = valor
		_fundir_desde(antes)
		queue_redraw()
## La cara anterior mientras se funde con la nueva, y cuanto va del fundido (1 = terminado).
var _anterior: Texture2D
var _mezcla: float = 1.0:
	set(valor):
		_mezcla = valor
		queue_redraw()
var _cambio: Tween
var _voz: Tween
var _brillo: float = 0.0:
	set(valor):
		_brillo = valor
		queue_redraw()
## Aro dorado: el rival elegido o recomendado.
var destacado: bool = false:
	set(valor):
		destacado = valor
		queue_redraw()
## En gris: sin color, para lo que aun no se ha jugado.
var apagado: bool = false:
	set(valor):
		apagado = valor
		queue_redraw()


func _init(lado: float = 96.0) -> void:
	custom_minimum_size = Vector2(lado, lado)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_preparar()


func _preparar() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var id: String = str(rival.get("id", ""))
	if not id.is_empty():
		precargar(id)
	set_process(not id.is_empty())


## El rival cambia de expresión en cualquier jugada; sus cinco texturas se piden al crear el retrato.
static func precargar(id: String) -> void:
	for cara: int in ARCHIVOS:
		var ruta: String = _ruta_cara(id, cara)
		if not _imagenes.has(ruta) and not _cargando.has(ruta) and ResourceLoader.exists(ruta):
			var error: Error = ResourceLoader.load_threaded_request(ruta, "Texture2D")
			if error == OK:
				_cargando[ruta] = true


func _process(_delta: float) -> void:
	var id: String = str(rival.get("id", ""))
	var quedan: bool = false
	for cara: int in ARCHIVOS:
		var ruta: String = _ruta_cara(id, cara)
		if _cargando.has(ruta):
			_cargar(ruta)
			quedan = quedan or _cargando.has(ruta)
			queue_redraw()
	set_process(quedan)


## El aro se ilumina al empezar el audio. Con movimiento reducido queda fijo hasta que acabe la frase.
func resplandecer(duracion: float) -> void:
	if _voz != null and _voz.is_valid():
		_voz.kill()
	_brillo = 0.0
	if duracion <= 0.0 or not is_inside_tree():
		return
	_brillo = 1.0
	_voz = create_tween().set_ignore_time_scale(true)
	if bool(Ajustes.leer("sobrio")) or float(Ajustes.leer("velocidad")) <= 0.0:
		_voz.tween_interval(duracion)
		_voz.tween_callback(func() -> void: _brillo = 0.0)
	else:
		var caida: float = minf(0.35, duracion)
		_voz.tween_interval(duracion - caida)
		_voz.tween_property(self, "_brillo", 0.0, caida).set_trans(Tween.TRANS_SINE)


func _pintar_aro(centro: Vector2, radio: float) -> void:
	var color: Color = Estilo.ORO if destacado else Color(Estilo.TEXTO_SUAVE, 0.45)
	if _brillo > 0.0:
		draw_arc(centro, radio - 3.5, 0.0, TAU, 64, Color(Estilo.ORO, 0.36 * _brillo), 7.0, true)
	draw_arc(centro, radio - 1.5, 0.0, TAU, 64, color.lerp(Estilo.ORO, _brillo), 3.0 if destacado else 1.5, true)


## Olvida las ilustraciones cargadas (para las pruebas, o tras cambiar la carpeta).
static func olvidar(nueva_carpeta: String = "") -> void:
	if not nueva_carpeta.is_empty():
		carpeta = nueva_carpeta
	_imagenes.clear()


static func _cargar(ruta: String) -> Texture2D:
	if _imagenes.has(ruta):
		return _imagenes[ruta]
	var textura: Texture2D = null
	if _cargando.has(ruta):
		var estado: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(ruta)
		if estado == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return null
		textura = ResourceLoader.load_threaded_get(ruta) as Texture2D
		_cargando.erase(ruta)
	elif ResourceLoader.exists(ruta):
		textura = load(ruta) as Texture2D
	elif FileAccess.file_exists(ruta):
		var leida: Image = Image.load_from_file(ruta)
		if leida != null and not leida.is_empty():
			textura = ImageTexture.create_from_image(leida)
	_imagenes[ruta] = textura
	return textura


## La ilustracion de ese rival con esa cara; si falta esa cara, la neutral; null si no tiene ilustraciones.
static func imagen(id: String, cara: int) -> Texture2D:
	if id.is_empty():
		return null
	var textura: Texture2D = _cargar(_ruta_cara(id, cara))
	if textura == null and cara != Animo.NEUTRO:
		textura = _cargar(_ruta_cara(id, Animo.NEUTRO))
	return textura


static func _ruta_cara(id: String, cara: int) -> String:
	return "%s/%s/%s.png" % [carpeta, id, str(ARCHIVOS.get(cara, "neutral"))]


static func tiene_ilustracion(id: String) -> bool:
	return imagen(id, Animo.NEUTRO) != null


## Empieza el fundido de la cara que habia a la nueva (solo con ilustraciones y con animaciones encendidas).
func _fundir_desde(antes: Texture2D) -> void:
	if _cambio != null and _cambio.is_valid():
		_cambio.kill()
	_anterior = null
	_mezcla = 1.0
	var ahora: Texture2D = imagen(str(rival.get("id", "")), animo)
	if antes == null or ahora == null or antes == ahora or not is_inside_tree() or float(Ajustes.leer("velocidad")) <= 0.0 \
			or bool(Ajustes.leer("sobrio")):
		return
	_anterior = antes
	_mezcla = 0.0
	_cambio = create_tween()
	_cambio.tween_property(self, "_mezcla", 1.0, FUNDIDO).set_trans(Tween.TRANS_SINE)
	_cambio.tween_callback(func() -> void: _anterior = null)


## La ilustracion recortada en circulo.
func _pintar_imagen(textura: Texture2D, centro: Vector2, radio: float, opacidad: float) -> void:
	var puntos: PackedVector2Array = PackedVector2Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	for i: int in 64:
		var angulo: float = TAU * float(i) / 64.0
		var direccion: Vector2 = Vector2(cos(angulo), sin(angulo))
		puntos.append(centro + direccion * radio)
		uvs.append(Vector2(0.5, 0.5) + direccion * 0.5)
	var gris: float = 0.42 if apagado else 1.0
	draw_colored_polygon(puntos, Color(gris, gris, gris, opacidad), uvs, textura)


func _tinte(clave: String, defecto: String) -> Color:
	var color: Color = Color(str(rival.get(clave, defecto)))
	if apagado:
		var gris: float = color.get_luminance()
		color = Color(gris, gris, gris).lerp(Estilo.PANEL, 0.35)
	return color


func _arco(centro: Vector2, radio: float, desde: float, hasta: float, pasos: int = 24) -> PackedVector2Array:
	var puntos: PackedVector2Array = PackedVector2Array()
	for i: int in pasos + 1:
		var angulo: float = lerpf(desde, hasta, float(i) / float(pasos))
		puntos.append(centro + Vector2(cos(angulo), sin(angulo)) * radio)
	return puntos


func _draw() -> void:
	var r: float = minf(size.x, size.y) * 0.5
	var c: Vector2 = size * 0.5
	var piel: Color = _tinte("piel", "d9a47e")
	var pelo: Color = _tinte("pelo", "3a2a1e")
	var ropa: Color = _tinte("ropa", "4a7a8c")
	var fondo: Color = _tinte("fondo", "3f4f5a")
	var tinta: Color = Color("1a130d")
	var peinado: int = int(rival.get("peinado", 0))
	var accesorio: int = int(rival.get("accesorio", 0))
	var ilustracion: Texture2D = imagen(str(rival.get("id", "")), animo)
	if ilustracion != null:
		draw_circle(c, r, fondo.darkened(0.4))
		if _anterior != null and _mezcla < 1.0:
			_pintar_imagen(_anterior, c, r - 1.0, 1.0)
		_pintar_imagen(ilustracion, c, r - 1.0, _mezcla if _anterior != null else 1.0)
		_pintar_aro(c, r)
		return
	draw_circle(c, r, fondo)
	draw_circle(c + Vector2(0, -r * 0.2), r * 0.72, Color(fondo.lightened(0.12), 0.6))
	var cabeza: Vector2 = c + Vector2(0, -r * 0.14)
	var rc: float = r * 0.33
	# Pelo largo: va por detras de la cabeza y los hombros.
	if peinado == 1:
		draw_circle(cabeza + Vector2(0, r * 0.06), rc * 1.34, pelo)
		draw_rect(Rect2(cabeza.x - rc * 1.3, cabeza.y, rc * 2.6, r * 0.62), pelo)
	# Hombros: el arco de abajo del medallon, cerrado por arriba con una curva.
	var hombros: PackedVector2Array = _arco(c, r, deg_to_rad(22.0), deg_to_rad(158.0))
	var izquierda: Vector2 = hombros[hombros.size() - 1]
	var derecha: Vector2 = hombros[0]
	for i: int in 13:
		var t: float = float(i) / 12.0
		hombros.append(Vector2(lerpf(izquierda.x, derecha.x, t), izquierda.y - sin(t * PI) * r * 0.2))
	draw_colored_polygon(hombros, ropa)
	# Cuello y cabeza.
	draw_rect(Rect2(cabeza.x - rc * 0.36, cabeza.y + rc * 0.6, rc * 0.72, rc * 0.75), piel.darkened(0.12))
	if accesorio == 5:
		# Panuelo al cuello.
		draw_colored_polygon(PackedVector2Array([cabeza + Vector2(-rc * 0.6, rc * 1.12), cabeza + Vector2(rc * 0.6, rc * 1.12),
			cabeza + Vector2(0, rc * 1.75)]), Estilo.ORO if not apagado else Color("8a8a8a"))
	draw_circle(cabeza, rc, piel)
	# Barba: la mitad de abajo de la cara.
	if accesorio == 3:
		var barba: PackedVector2Array = _arco(cabeza, rc * 1.03, deg_to_rad(8.0), deg_to_rad(172.0))
		for i: int in 9:
			var t: float = float(i) / 8.0
			barba.append(cabeza + Vector2(lerpf(-rc * 0.98, rc * 0.98, t), rc * 0.14 + sin(t * PI) * rc * 0.2))
		draw_colored_polygon(barba, pelo)
	# Pelo por delante.
	match peinado:
		0, 1, 3:
			var casco: PackedVector2Array = _arco(cabeza, rc * 1.06, deg_to_rad(188.0), deg_to_rad(352.0))
			for i: int in 9:
				var t: float = float(i) / 8.0
				casco.append(cabeza + Vector2(lerpf(rc * 1.02, -rc * 1.02, t), -rc * 0.2 - sin(t * PI) * rc * 0.3))
			draw_colored_polygon(casco, pelo)
			if peinado == 3:
				draw_circle(cabeza + Vector2(0, -rc * 1.2), rc * 0.36, pelo)
		4:
			for i: int in 7:
				var angulo: float = deg_to_rad(200.0 + 23.3 * float(i))
				draw_circle(cabeza + Vector2(cos(angulo), sin(angulo)) * rc * 0.92, rc * 0.36, pelo)
	if accesorio == 2:
		# Gorra con visera.
		var gorra: PackedVector2Array = _arco(cabeza + Vector2(0, -rc * 0.3), rc * 1.08, PI, TAU)
		draw_colored_polygon(gorra, ropa.lightened(0.15))
		draw_rect(Rect2(cabeza.x - rc * 0.2, cabeza.y - rc * 0.42, rc * 1.6, rc * 0.16), ropa.darkened(0.25))
	# Ojos y cejas.
	var ojo_y: float = cabeza.y + rc * 0.02
	var abierto: float = rc * (0.13 if animo == Animo.SORPRENDIDO else 0.095)
	for lado: float in [-1.0, 1.0]:
		var ojo: Vector2 = Vector2(cabeza.x + lado * rc * 0.38, ojo_y)
		draw_circle(ojo, abierto, tinta)
		var caida: float = rc * 0.1 if animo == Animo.SERIO else (-rc * 0.06 if animo == Animo.SORPRENDIDO else
			(rc * 0.045 if animo == Animo.PENSANDO else 0.0))
		draw_line(ojo + Vector2(-lado * rc * 0.16, -rc * 0.3 + caida), ojo + Vector2(lado * rc * 0.2, -rc * 0.3 - caida * 0.4),
			pelo.darkened(0.3) if pelo.get_luminance() < 0.6 else tinta, maxf(1.5, rc * 0.07), true)
	if accesorio == 1:
		# Gafas.
		for lado: float in [-1.0, 1.0]:
			draw_arc(Vector2(cabeza.x + lado * rc * 0.38, ojo_y), rc * 0.27, 0.0, TAU, 20, tinta, maxf(1.5, rc * 0.07), true)
		draw_line(Vector2(cabeza.x - rc * 0.11, ojo_y), Vector2(cabeza.x + rc * 0.11, ojo_y), tinta, maxf(1.5, rc * 0.07), true)
	# Boca.
	var boca: Vector2 = cabeza + Vector2(0, rc * 0.5)
	var grosor: float = maxf(1.5, rc * 0.08)
	var color_boca: Color = Color("f2ece0") if accesorio == 3 else tinta
	match animo:
		Animo.CONTENTO:
			draw_arc(boca + Vector2(0, -rc * 0.16), rc * 0.34, deg_to_rad(25.0), deg_to_rad(155.0), 14, color_boca, grosor, true)
		Animo.SERIO:
			draw_arc(boca + Vector2(0, rc * 0.3), rc * 0.34, deg_to_rad(215.0), deg_to_rad(325.0), 14, color_boca, grosor, true)
		Animo.SORPRENDIDO:
			draw_circle(boca, rc * 0.13, color_boca)
		_:
			draw_line(boca + Vector2(-rc * 0.24, 0), boca + Vector2(rc * 0.24, 0), color_boca, grosor, true)
	if accesorio == 4:
		# Bigote.
		draw_arc(boca + Vector2(0, rc * 0.02), rc * 0.36, deg_to_rad(205.0), deg_to_rad(335.0), 12, pelo, maxf(2.5, rc * 0.16), true)
	# El aro del medallon.
	_pintar_aro(c, r)
