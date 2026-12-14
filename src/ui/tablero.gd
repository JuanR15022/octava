class_name Tablero
extends Node2D
## El tablero que se ve: dibuja casillas y piezas, deja mover con arrastre o con dos clics, y anima cada jugada.
## No decide nada del juego: avisa de la jugada elegida (jugada_elegida) y anima la que le digan (animar).

signal jugada_elegida(j: int)
signal animacion_terminada

const ARCHIVOS: String = " PNBRQK"

var lado: float = 720.0
## 0 = blancas abajo; 1 = negras abajo.
var orientacion: int = 0
var interactivo: bool = true:
	set(valor):
		var antes: bool = interactivo
		interactivo = valor
		if valor:
			_activar_zona()
			if not antes:
				tomar_foco()
		_ver_pista()
## Verdadero si lo ultimo que uso el jugador fue el teclado o el mando: entonces se ve el cursor de casillas y el
## tablero pide el foco cuando toca mover. Lo comparten todos los tableros (lo pone al dia quien recibe la entrada).
static var con_teclas: bool = false
## Verdadero si eso ultimo fue el mando (no el teclado): en la revision las flechas del teclado pasan jugadas, y solo el
## mando, que las pasa con los gatillos, necesita un boton enfocado para su cruceta.
static var con_mando: bool = false
## Que colores mueve una persona en este tablero: [blancas, negras].
var mueve_humano: Array[bool] = [true, true]
## Mano y cerebro: 0 = se puede mover cualquier pieza; 1 a 6 = solo las de ese tipo; -1 = ninguna todavia (el
## cerebro aun no ha dicho la pieza).
var solo_tipo: int = 0:
	set(valor):
		solo_tipo = valor
		_deseleccionar()
		queue_redraw()
var posicion: Posicion = Posicion.inicial()
var ocupado: bool = false
## Cuanto se alarga el viaje de una pieza (1 = como al jugar). La revision lo sube un poco: ahi no corre ningun reloj
## y se quiere ver de donde a donde fue la pieza.
var calma: float = 1.0
## Sin sonidos (tablero de adorno del menu y vistas previas).
var mudo: bool = false
## Cuanto mas bajo suena este tablero (en decibelios, negativo): la partida de exhibicion del menu suena de fondo.
var suavidad_db: float = 0.0
## En 3D, con «La camara acompana», la camara se acerca un momento en cada captura, jaque o promocion. Al jugar ayuda;
## al pasar jugadas en la revision cansaba (un acercamiento por jugada), asi que la revision lo apaga.
var acercar_en_jugadas: bool = true
## Casillas resaltadas desde fuera (las pistas de los ejercicios): casilla -> color.
var marcas: Dictionary = {}
var _fondo: ColorRect
## Control invisible del tamano de las casillas: por el entran el raton, el teclado y el mando. Asi no importa que
## controles haya debajo o alrededor: el tablero recibe sus clics de primera mano y puede tener el foco.
var _zona: Control
var _pista: Label
var _cursor: int = -1
var _tema: Dictionary = Estilo.TABLEROS["nogal"]
var _juego: String = "chessnut"
var _nodos: Dictionary = {}
## Una textura nitida por pieza y juego. El sprite escala con el tablero; no se vuelve a rasterizar al redimensionar.
static var _texturas: Dictionary = {}
var _seleccion: int = -1
var _destinos: Dictionary = {}
var _arrastrada: Node2D = null
var _ultima: int = 0
var _casilla_jaque: int = -1
var _pulso_jaque: float = 0.0
var _promocion: Dictionary = {}
var _temblor: Vector2 = Vector2.ZERO
var _respira: float = 0.0
var _capa_efectos: Node2D
var _azar: RandomNumberGenerator = RandomNumberGenerator.new()
## El rey vencido esta cayendo (caer_rey): como ocupado, no se puede cambiar de vista a medias.
var _cayendo: bool = false
## Sube cada vez que se pone una posicion de golpe. Una animacion que estaba esperando ve que cambio y no toca piezas
## que ya no existen (pasa si se cambia un ajuste a media jugada: aplicar_ajustes vuelve a poner la posicion).
var _generacion: int = 0
## Piezas capturadas que todavia no se han roto (la que captura va en camino): ya no estan en _nodos, asi que si
## poner() corta la jugada tiene que borrarlas el; si no, se veian un instante sobre la posicion nueva.
var _capturadas: Array[Node2D] = []
## Animaciones (animar) que todavia no han vuelto a quien las espera. Aunque poner() limpie "ocupado" a media jugada,
## mientras alguna siga pendiente el tablero no se puede soltar (cambiar de vista): quien la espera se quedaria colgado.
var _animando: int = 0
## Lo que sube la pieza tomada con la mano (en casillas) y el Tween que la sube.
const ALTO_EN_LA_MANO: float = 0.5
## Hacia donde iba la ultima pieza que capturo (los trozos de la capturada salen empujados hacia alla).
var _rumbo_golpe: Vector2 = Vector2.ZERO
var _alzando: Tween


func _ready() -> void:
	_fondo = ColorRect.new()
	_fondo.show_behind_parent = true
	_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pintura: ShaderMaterial = ShaderMaterial.new()
	pintura.shader = load("res://src/ui/tablero.gdshader")
	_fondo.material = pintura
	add_child(_fondo)
	_capa_efectos = Node2D.new()
	_capa_efectos.z_index = 50
	add_child(_capa_efectos)
	_zona = Control.new()
	_zona.name = "zona"
	_zona.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zona.focus_mode = Control.FOCUS_NONE
	_zona.gui_input.connect(_al_entrar)
	_zona.focus_entered.connect(_al_enfocar)
	_zona.focus_exited.connect(queue_redraw)
	add_child(_zona)
	if interactivo:
		_activar_zona()
	aplicar_ajustes()


func aplicar_ajustes() -> void:
	_tema = Estilo.TABLEROS.get(str(Ajustes.leer("tablero")), Estilo.TABLEROS["nogal"])
	_juego = str(Ajustes.leer("piezas"))
	if not mudo:
		Sonido.material = "marmol" if str(_tema["material"]) != "madera" else "madera"
	_ajustar_fondo()
	if is_inside_tree():
		poner(posicion, _ultima)


func cambiar_lado(nuevo: float) -> void:
	if absf(nuevo - lado) < 1.0:
		return
	lado = nuevo
	_ajustar_fondo()
	poner(posicion, _ultima)


## El hueco que una pantalla tiene para el tablero. Mientras la pantalla se arma, el hueco puede medir, por un
## instante, mas que la ventana (un texto largo que aun no sabe su ancho estira la columna de al lado, como pasa al
## continuar una partida con su lista de jugadas): nunca se toma mas de lo que mide la pantalla entera.
static func hueco_de(marco: Control, pantalla: Vector2) -> Vector2:
	if pantalla.x < 1.0 or pantalla.y < 1.0:
		return marco.size
	return marco.size.min(pantalla)


## El tablero se ve bien encuadrado si sus casillas caben en la ventana y ocupan mas o menos el sitio que la pantalla
## le dio (ni lejos y pequeno, ni corrido a un lado). Lo usan las pruebas y la prueba de humo del programa exportado.
static func encuadre_bueno(casillas: Rect2, sitio: Rect2, ventana: Rect2) -> bool:
	return ventana.grow(1.0).encloses(casillas) and casillas.size.x >= sitio.size.x * 0.85 \
		and absf(casillas.get_center().x - sitio.get_center().x) <= sitio.size.x * 0.05 \
		and absf(casillas.get_center().y - sitio.get_center().y) <= sitio.size.y * 0.12


## Marco de madera alrededor de las casillas y margen de la sombra, en pixeles.
func _marco() -> float:
	return lado / 8.0 * 0.32


func _ajustar_fondo() -> void:
	if _fondo == null:
		return
	var marco: float = _marco()
	var extra: float = lado / 8.0 * 0.45
	var total: float = lado + 2.0 * (marco + extra)
	if _zona != null:
		_zona.size = Vector2(lado, lado)
	_ver_pista()
	_fondo.size = Vector2(total, total)
	_fondo.position = -Vector2(marco + extra, marco + extra) + _temblor
	var pintura: ShaderMaterial = _fondo.material
	var materiales: Dictionary = {"madera": 0.0, "marmol": 1.0, "pizarra": 2.0, "pintado": 3.0}
	pintura.set_shader_parameter("sombra", extra / total)
	pintura.set_shader_parameter("marco", marco / (lado + 2.0 * marco))
	pintura.set_shader_parameter("material", float(materiales.get(str(_tema["material"]), 0.0)))
	for nombre: String in ["clara", "oscura", "borde"]:
		var color: Color = _tema[nombre]
		pintura.set_shader_parameter(nombre, Vector3(color.r, color.g, color.b))
	pintura.set_shader_parameter("filete", Vector3(Estilo.ORO.r, Estilo.ORO.g, Estilo.ORO.b) * 0.8)


func _process(delta: float) -> void:
	_respira += delta
	var marco: float = _marco() + lado / 8.0 * 0.45
	_fondo.position = -Vector2(marco, marco) + _temblor
	# El tablero "respira" muy suave mientras alguien piensa.
	var aliento: float = 0.0
	if interactivo and not ocupado and not bool(Ajustes.leer("sobrio")):
		aliento = 0.012 * sin(_respira * 1.3)
	(_fondo.material as ShaderMaterial).set_shader_parameter("aliento", aliento)
	if _casilla_jaque >= 0 or _temblor != Vector2.ZERO:
		_pulso_jaque += delta
		queue_redraw()


## Espera sin dejar cabos sueltos: si el tablero se cierra a media espera, el temporizador muere con el.
func _esperar(segundos: float) -> void:
	var temporizador: Timer = Timer.new()
	temporizador.one_shot = true
	add_child(temporizador)
	temporizador.start(segundos)
	await temporizador.timeout
	temporizador.queue_free()


func _sonar(evento: String, tipo: int = 1) -> void:
	if not mudo:
		Sonido.tocar(evento, tipo, suavidad_db)


# --- Geometria ------------------------------------------------------------------------------------------------------

func _centro(casilla: int) -> Vector2:
	var t: float = lado / 8.0
	var columna: int = casilla & 7
	var fila: int = casilla >> 3
	if orientacion == 0:
		return Vector2((columna + 0.5) * t, (7 - fila + 0.5) * t)
	return Vector2((7 - columna + 0.5) * t, (fila + 0.5) * t)


func _casilla_en(punto: Vector2) -> int:
	var t: float = lado / 8.0
	if punto.x < 0.0 or punto.y < 0.0 or punto.x >= lado or punto.y >= lado:
		return -1
	var x: int = int(punto.x / t)
	var y: int = int(punto.y / t)
	if orientacion == 0:
		return (7 - y) * 8 + x
	return y * 8 + (7 - x)


# --- Dibujo ---------------------------------------------------------------------------------------------------------

func _draw() -> void:
	var t: float = lado / 8.0
	var marco: float = _marco()
	var d: Vector2 = _temblor
	# Las casillas y el marco los pinta el sombreador de _fondo; aqui va solo lo que cambia con la partida.
	if _ultima != 0:
		for casilla: int in [Posicion.desde_de(_ultima), _hacia_visible(_ultima)]:
			draw_rect(Rect2(_centro(casilla) - Vector2(t, t) * 0.5 + d, Vector2(t, t)), Color(Estilo.ORO, 0.34))
	if _seleccion >= 0:
		draw_rect(Rect2(_centro(_seleccion) - Vector2(t, t) * 0.5 + d, Vector2(t, t)), Color(Estilo.VERDE, 0.45))
	if _casilla_jaque >= 0:
		var fuerza: float = 0.45 + 0.25 * sin(_pulso_jaque * 6.0)
		var centro: Vector2 = _centro(_casilla_jaque) + d
		for anillo: int in 6:
			draw_circle(centro, t * (0.62 - anillo * 0.09), Color(Estilo.ROJO, fuerza * 0.22))
	for casilla: Variant in marcas:
		draw_arc(_centro(int(casilla)) + d, t * 0.43, 0.0, TAU, 48, marcas[casilla], t * 0.075, true)
	# Mano y cerebro: se senalan las piezas del tipo que dijo el cerebro.
	if solo_tipo > 0 and _puede_mover() and _seleccion < 0:
		for casilla: int in 64:
			var pieza_aqui: int = posicion.pieza(casilla)
			if pieza_aqui != 0 and Posicion.color_de(pieza_aqui) == posicion.turno and Posicion.tipo_de(pieza_aqui) == solo_tipo:
				draw_arc(_centro(casilla) + d, t * 0.45, 0.0, TAU, 48, Color(Estilo.ORO, 0.85), t * 0.05, true)
	if _cursor >= 0 and con_teclas and _zona != null and _zona.has_focus():
		draw_rect(Rect2(_centro(_cursor) - Vector2(t, t) * 0.5 + d, Vector2(t, t)), Color(Estilo.ORO, 0.2))
		draw_rect(Rect2(_centro(_cursor) - Vector2(t, t) * 0.5 + d + Vector2(2, 2), Vector2(t - 4, t - 4)), Estilo.ORO,
			false, maxf(3.0, t * 0.05))
	for casilla: Variant in (_destinos if bool(Ajustes.leer("destinos")) else {}):
		var centro: Vector2 = _centro(int(casilla)) + d
		if posicion.pieza(int(casilla)) != 0:
			draw_arc(centro, t * 0.44, 0.0, TAU, 40, Color(Estilo.VERDE.darkened(0.35), 0.8), t * 0.08, true)
		else:
			draw_circle(centro, t * 0.17, Color(0, 0, 0, 0.2))
			draw_circle(centro, t * 0.14, Color(Estilo.VERDE.darkened(0.3), 0.72))
	if bool(Ajustes.leer("coordenadas")):
		var fuente: Font = Estilo.texto()
		var tamano: int = int(maxf(10.0, t * 0.17))
		for i: int in 8:
			var columna: int = i if orientacion == 0 else 7 - i
			var fila: int = 7 - i if orientacion == 0 else i
			var tinta: Color = Color(Estilo.TEXTO, 0.7)
			draw_string(fuente, d + Vector2((i + 0.5) * t - tamano * 0.3, lado + marco * 0.78), char(97 + columna),
				HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, tinta)
			draw_string(fuente, d + Vector2(-marco * 0.72, (i + 0.5) * t + tamano * 0.35), char(49 + fila),
				HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, tinta)
	if not _promocion.is_empty():
		draw_rect(Rect2(d, Vector2(lado, lado)), Color(0, 0, 0, 0.45))
		for casilla: int in _casillas_promocion():
			draw_rect(Rect2(_centro(casilla) - Vector2(t, t) * 0.5 + d, Vector2(t, t)), Estilo.PANEL_CLARO)
			draw_rect(Rect2(_centro(casilla) - Vector2(t, t) * 0.5 + d, Vector2(t, t)), Estilo.ORO, false, 2.0)


## Casilla donde se ve llegar la pieza (en el enroque, el destino del rey, no la torre).
func _hacia_visible(j: int) -> int:
	if Posicion.es_enroque(j):
		var color: int = Posicion.desde_de(j) >> 3
		return Posicion.destinos_enroque(0 if color == 0 else 1, Posicion.marca_de(j))[0]
	return Posicion.hacia_de(j)


# --- Piezas ---------------------------------------------------------------------------------------------------------

func _textura(p: int) -> Texture2D:
	return _textura_del_juego(_juego, p)


## La entrada reparte la primera lectura y rasterizacion entre cuadros antes de mostrar el tablero.
static func precargar_pieza(juego: String, indice: int) -> void:
	var pieza: int = ((indice / 6) << 3) | (indice % 6 + 1)
	_textura_del_juego(juego, pieza)


static func _textura_del_juego(juego: String, p: int) -> Texture2D:
	var nombre: String = ("w" if Posicion.color_de(p) == 0 else "b") + ARCHIVOS[Posicion.tipo_de(p)]
	var ruta: String = "res://arte/piezas/%s/%s.svg" % [juego, nombre]
	if _texturas.has(ruta):
		return _texturas[ruta]
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(ruta)
	var imagen: Image = Image.new()
	var textura: Texture2D = null
	if not bytes.is_empty() and imagen.load_svg_from_buffer(bytes, 1.0) == OK and imagen.get_width() > 0:
		var objetivo: float = 192.0
		var escala: float = objetivo / imagen.get_width()
		var nitida: Image = Image.new()
		if nitida.load_svg_from_buffer(bytes, escala) == OK:
			nitida.generate_mipmaps()
			textura = ImageTexture.create_from_image(nitida)
	if textura == null:
		var relleno: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
		relleno.fill(Color.WHITE if Posicion.color_de(p) == 0 else Color.BLACK)
		textura = ImageTexture.create_from_image(relleno)
	_texturas[ruta] = textura
	return textura


func _crear_pieza(p: int, casilla: int) -> Node2D:
	var nodo: Node2D = Node2D.new()
	nodo.set_meta("pieza", p)
	var textura: Texture2D = _textura(p)
	var escala: float = (lado / 8.0) * 0.9 / textura.get_width()
	var sombra: Sprite2D = Sprite2D.new()
	sombra.name = "sombra"
	sombra.texture = textura
	sombra.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sombra.modulate = Color(0, 0, 0, 0.28)
	sombra.scale = Vector2(escala, escala)
	sombra.position = Vector2(lado / 8.0 * 0.03, lado / 8.0 * 0.05)
	nodo.add_child(sombra)
	var imagen: Sprite2D = Sprite2D.new()
	imagen.name = "imagen"
	imagen.texture = textura
	imagen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	imagen.scale = Vector2(escala, escala)
	nodo.add_child(imagen)
	nodo.position = _centro(casilla)
	nodo.z_index = 10
	# Valores de reposo: al soltar un arrastre se vuelve a estos, no se deshace una multiplicacion.
	nodo.set_meta("escala", imagen.scale)
	nodo.set_meta("sombra", sombra.position)
	nodo.set_meta("alto", 0.0)
	add_child(nodo)
	return nodo


## Muestra una posicion de golpe, sin animar.
func poner(nueva: Posicion, ultima: int = 0) -> void:
	_generacion += 1
	posicion = nueva.copia()
	for nodo: Variant in _nodos.values():
		(nodo as Node2D).queue_free()
	_nodos.clear()
	for capturada: Node2D in _capturadas:
		if is_instance_valid(capturada):
			capturada.queue_free()
	_capturadas.clear()
	for hijo: Node in _capa_efectos.get_children():
		hijo.queue_free()
	for casilla: int in 64:
		var p: int = posicion.pieza(casilla)
		if p != 0:
			_nodos[casilla] = _crear_pieza(p, casilla)
	_ultima = ultima
	_seleccion = -1
	_destinos.clear()
	_promocion.clear()
	_arrastrada = null
	# Si una animacion sigue pendiente (se cambio un ajuste a media jugada) el tablero sigue ocupado hasta que vuelva:
	# asi nadie mueve antes de que termine el turno anterior.
	ocupado = _animando > 0
	_casilla_jaque = posicion.reyes[posicion.turno] if posicion.en_jaque(posicion.turno) else -1
	queue_redraw()


## Rodea con un anillo esas casillas (una pista). No se borran solas: hay que llamar a desmarcar().
func marcar(casillas: Array, color: Color = Estilo.ORO) -> void:
	for casilla: Variant in casillas:
		marcas[int(casilla)] = color
	queue_redraw()


func desmarcar() -> void:
	if not marcas.is_empty():
		marcas.clear()
		queue_redraw()


## Gira el tablero para que ese color quede abajo.
func girar(nueva: int) -> void:
	if nueva == orientacion:
		return
	orientacion = nueva
	var duracion: float = _duracion(0.45)
	for casilla: Variant in _nodos:
		var nodo: Node2D = _nodos[casilla]
		if duracion <= 0.0:
			nodo.position = _centro(int(casilla))
		else:
			var giro: Tween = create_tween()
			giro.tween_property(nodo, "position", _centro(int(casilla)), duracion) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	queue_redraw()


## La luz de la sala (src/ui/ambiente.gd). En 2D la pinta la pantalla encima del tablero; la vista 3D la usa para
## templar su lampara.
func ambientar(_color: Color) -> void:
	pass


## Anima una jugada, tumba al rey o espera la pieza de una promocion: mientras tanto no se puede cambiar este tablero
## por el de la otra vista (se perderia lo que esta a medias).
func ocupado_del_todo() -> bool:
	return ocupado or _cayendo or _animando > 0 or not _promocion.is_empty()


func _duracion(base: float) -> float:
	var velocidad: float = float(Ajustes.leer("velocidad"))
	return 0.0 if velocidad <= 0.0 else base / velocidad


# --- Animar una jugada ----------------------------------------------------------------------------------------------

## Anima una jugada legal sobre la posicion que se esta mostrando y la deja aplicada.
func animar(j: int) -> void:
	_animando += 1
	await _animar(j)
	_animando -= 1


## Lo contrario de animar: deja puesta "antes" (la posicion de antes de la jugada j) y devuelve a su casilla la pieza
## que la habia hecho, viajando desde donde quedo (en el enroque, tambien la torre). La capturada reaparece creciendo.
## Es para volver una jugada atras en la revision; "ultima" es la jugada que queda marcada.
func desandar(j: int, antes: Posicion, ultima: int = 0) -> void:
	var desde: int = Posicion.desde_de(j)
	var hacia: int = Posicion.hacia_de(j)
	var marca: int = Posicion.marca_de(j)
	var color: int = antes.turno
	var estaba: int = hacia
	var estaba_torre: int = -1
	var casilla_victima: int = hacia if antes.pieza(hacia) != 0 else -1
	if Posicion.es_enroque(j):
		var destinos: PackedInt32Array = Posicion.destinos_enroque(color, marca)
		estaba = destinos[0]
		estaba_torre = destinos[1]
		casilla_victima = -1
	elif marca == Posicion.AL_PASO:
		casilla_victima = hacia - 8 if color == Posicion.BLANCO else hacia + 8
	poner(antes, ultima)
	var nodo: Node2D = _nodos.get(desde)
	var t: float = lado / 8.0
	var casillas: float = _centro(estaba).distance_to(_centro(desde)) / t
	var duracion: float = _duracion((0.15 + 0.02 * sqrt(casillas)) * calma)
	if nodo == null or duracion <= 0.0:
		return
	_animando += 1
	ocupado = true
	var generacion: int = _generacion
	var tipo: int = Posicion.tipo_de(antes.pieza(desde))
	var torre: Node2D = _nodos.get(hacia) if estaba_torre >= 0 else null
	var vuelo_torre: Tween = null
	if torre != null and estaba_torre != hacia:
		torre.position = _centro(estaba_torre)
		vuelo_torre = _viajar(torre, _centro(hacia), duracion * 1.1, Piezas3D.ALTO_MAXIMO + 0.3, true)
	var viaje: Tween = null
	if casillas > 0.01:
		nodo.position = _centro(estaba)
		nodo.z_index = 30
		var altura: float = 0.62 if tipo == Posicion.CABALLO else 0.14 + 0.035 * casillas
		## Enroque de Chess960 con la torre que no se mueve (ya estaba en su casilla) y queda en el camino de vuelta
		## del rey: el rey la salta por encima en vez de atravesarla.
		var salta: bool = false
		if torre != null and vuelo_torre == null:
			var de_x: float = minf(_centro(estaba).x, _centro(desde).x) - t / 2.0
			var a_x: float = maxf(_centro(estaba).x, _centro(desde).x) + t / 2.0
			salta = torre.position.x > de_x and torre.position.x < a_x
		viaje = _viajar(nodo, _centro(desde), duracion * (1.2 if salta else 1.0), Piezas3D.ALTO_MAXIMO + 0.3 if salta else altura, salta)
	var victima: Node2D = _nodos.get(casilla_victima) if casilla_victima >= 0 else null
	if victima != null:
		var ref: WeakRef = weakref(victima)
		var vuelve: Tween = create_tween()
		vuelve.tween_method(func(u: float) -> void:
			var pieza: Node2D = ref.get_ref() as Node2D
			if _libre(pieza):
				pieza.set_meta("aplaste", Vector2(u, u))
				_volar(pieza, 0.0), 0.25, 1.0, duracion).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if viaje != null:
		await viaje.finished
	if vuelo_torre != null and vuelo_torre.is_valid() and vuelo_torre.is_running():
		await vuelo_torre.finished
	if viaje == null and vuelo_torre == null:
		await _esperar(duracion)
	_animando -= 1
	if generacion != _generacion:
		ocupado = _animando > 0
		animacion_terminada.emit()
		return
	if is_instance_valid(nodo):
		nodo.z_index = 10
	_sonar("mover", tipo)
	ocupado = false
	animacion_terminada.emit()


func _animar(j: int) -> void:
	var desde: int = Posicion.desde_de(j)
	var hacia: int = Posicion.hacia_de(j)
	var marca: int = Posicion.marca_de(j)
	var color: int = posicion.turno
	var tipo: int = Posicion.tipo_de(posicion.pieza(desde))
	var nodo: Node2D = _nodos.get(desde)
	var victima: Node2D = null
	var destino: int = hacia
	var torre: Node2D = null
	var destino_torre: int = -1
	if Posicion.es_enroque(j):
		var destinos: PackedInt32Array = Posicion.destinos_enroque(color, marca)
		destino = destinos[0]
		destino_torre = destinos[1]
		torre = _nodos.get(hacia)
		_nodos.erase(hacia)
	elif marca == Posicion.AL_PASO:
		var casilla_victima: int = hacia - 8 if color == Posicion.BLANCO else hacia + 8
		victima = _nodos.get(casilla_victima)
		_nodos.erase(casilla_victima)
	elif posicion.pieza(hacia) != 0:
		victima = _nodos.get(hacia)
		_nodos.erase(hacia)
	var tipo_victima: int = Posicion.tipo_de(int(victima.get_meta("pieza"))) if victima != null else 0
	if victima != null:
		_capturadas.append(victima)
	_tomar(nodo)
	if torre != null:
		_tomar(torre)
	_nodos.erase(desde)
	_nodos[destino] = nodo
	if torre != null:
		_nodos[destino_torre] = torre
	posicion.hacer(j)
	_ultima = j
	_seleccion = -1
	_destinos.clear()
	_casilla_jaque = -1
	ocupado = true
	queue_redraw()
	var generacion: int = _generacion
	var t: float = lado / 8.0
	var llegada: Vector2 = _centro(destino)
	var ya_estaba: bool = nodo.position.distance_to(llegada) < t / 2.0
	var casillas: float = nodo.position.distance_to(llegada) / t
	var rumbo: Vector2 = (llegada - nodo.position).normalized() if not ya_estaba else Vector2.RIGHT
	_rumbo_golpe = rumbo if not ya_estaba else Vector2.ZERO
	if absf(rumbo.x) > 0.1 and not ya_estaba:
		nodo.set_meta("mira", signf(rumbo.x))
	## Mas lejos, algo mas de tiempo, pero poco: el reloj del rival ya corre mientras se anima (de 0,17 s una casilla a
	## 0,2 s siete, como antes del pulido).
	var duracion: float = _duracion((0.15 + 0.02 * sqrt(casillas)) * calma)
	var promocion: int = Posicion.promocion_de(j)
	## La captura suena y rompe a la otra pieza cuando la que llega la toca, no despues.
	## (Las funciones que esperan guardan las piezas por referencia debil: si una se borra a medias, no fallan.)
	## Si es captura, se decide aqui: la capturada se libera a mitad del viaje y despues ya no se puede preguntar por ella.
	var es_captura: bool = victima != null
	var golpeada: Array[bool] = [false]
	var ref_victima: WeakRef = weakref(victima)
	var golpear: Callable = func() -> void:
		var capturada: Node2D = ref_victima.get_ref() as Node2D
		if golpeada[0] or capturada == null:
			return
		golpeada[0] = true
		_capturadas.erase(capturada)
		if generacion != _generacion:
			capturada.queue_free()
			return
		_romper(capturada)
		_sonar("capturar_dama" if tipo_victima == Posicion.DAMA else "capturar", tipo)
		_temblar(1.6 if tipo_victima == Posicion.DAMA else 1.0)
	if duracion <= 0.0:
		nodo.position = llegada
		_volar(nodo, 0.0)
	elif ya_estaba:
		## Se solto con el raton encima de su casilla (o, en Chess960, el rey ya estaba en ella): cae desde donde la dejo
		## la mano y, si es un enroque, la torre hace despues su salto.
		nodo.position = llegada
		nodo.z_index = 30
		var alto: float = float(nodo.get_meta("alto", 0.0))
		## En un enroque la torre sube primero (puede estar justo debajo del rey, en Chess960) y el rey baja despues.
		var salto_torre: Tween = null
		if torre != null and is_instance_valid(torre):
			salto_torre = _viajar(torre, _centro(destino_torre), duracion * 1.5, Piezas3D.ALTO_MAXIMO + 0.3, true)
			## Chess960: el rey se solto sobre su propia torre. Se queda por encima de ella mientras la torre sale.
			if torre.position.distance_to(llegada) < t / 2.0:
				alto = maxf(alto, Piezas3D.ALTO_MAXIMO + 0.05)
				_volar(nodo, alto)
		if alto > 0.01:
			var ref_soltada: WeakRef = weakref(nodo)
			var caida: Tween = create_tween()
			if salto_torre != null:
				caida.tween_interval(duracion * 0.6)
			caida.tween_method(func(u: float) -> void:
				_volar(ref_soltada.get_ref() as Node2D, alto * (1.0 - u * u)), 0.0, 1.0, _duracion(0.09))
			if victima != null:
				caida.tween_callback(golpear)
			await caida.finished
			if salto_torre != null and generacion == _generacion and is_instance_valid(nodo):
				_sonar("mover", Posicion.REY)
		if salto_torre != null and salto_torre.is_valid() and salto_torre.is_running():
			await salto_torre.finished
	else:
		nodo.z_index = 30
		## El caballo salta; las demas suben un poco, mas cuanto mas lejos van.
		var altura: float = 0.62 if tipo == Posicion.CABALLO else 0.14 + 0.035 * casillas
		if torre != null:
			## Enroque: primero el rey; la torre lo salta por encima despues, como se hace con la mano.
			## En Chess960 la torre puede estar en el camino del rey (o en su casilla de llegada): entonces la torre
			## sube primero y el rey pasa por debajo.
			var de_x: float = minf(nodo.position.x, llegada.x) - t / 2.0
			var a_x: float = maxf(nodo.position.x, llegada.x) + t / 2.0
			var estorba: bool = torre.position.x > de_x and torre.position.x < a_x
			## (Con la torre en el camino, el rey sale cuando ella ya esta arriba y llega antes de que ella baje.)
			var rey: Tween = _viajar(nodo, llegada, duracion * (0.85 if estorba else 1.0), 0.12, false, duracion * 0.25 if estorba else 0.0)
			var ref_rey: WeakRef = weakref(nodo)
			rey.tween_callback(func() -> void:
				var el_rey: Node2D = ref_rey.get_ref() as Node2D
				## El intervalo entre las dos llegadas depende de la distancia y del ritmo de la partida.
				if generacion == _generacion and el_rey != null:
					_sonar("mover", Posicion.REY)
					_asentar(el_rey, rumbo, 0.6))
			var por_encima: float = Piezas3D.ALTO_MAXIMO + 0.3
			## Todo el enroque dura poco mas que una jugada (el reloj del rival ya corre).
			var vuelo_torre: Tween = _viajar(torre, _centro(destino_torre), duracion * (1.3 if estorba else 1.1), por_encima,
				true, 0.0 if estorba else duracion * 0.3)
			await vuelo_torre.finished
			if rey.is_valid() and rey.is_running():
				await rey.finished
		else:
			var viaje: Tween = _viajar(nodo, llegada, duracion, altura)
			if victima != null:
				var impacto: Tween = create_tween()
				## Al 68 % del tiempo la curva ya hizo el 84 % del camino: el golpe cae justo al tocarse, no ya encima.
				impacto.tween_interval(duracion * 0.68)
				impacto.tween_callback(golpear)
			await viaje.finished
	## Tras cualquier espera (tambien la caida de una pieza soltada), poner() pudo cambiar la posicion y borrar los nodos.
	if generacion != _generacion or not is_instance_valid(nodo):
		# La capturada ya no esta en _nodos: poner() no la ve, se borra aqui.
		if victima != null and is_instance_valid(victima):
			victima.queue_free()
		ocupado = false
		animacion_terminada.emit()
		return
	if torre != null:
		torre.position = _centro(destino_torre)
	nodo.z_index = 10
	if promocion != 0:
		var peon: Node2D = nodo
		nodo = _crear_pieza((color << 3) | promocion, destino)
		_nodos[destino] = nodo
		_transformar(peon, nodo, generacion)
		_destello(_centro(destino))
	else:
		_asentar(torre if torre != null else nodo, rumbo if torre == null else -rumbo, 1.25 if es_captura else 1.0)
	var jaque: bool = posicion.en_jaque(posicion.turno)
	if es_captura:
		golpear.call()
		if not bool(Ajustes.leer("sobrio")) and duracion > 0.0:
			# Pausa de impacto: un instante quieto para que el golpe pese.
			await _esperar(0.06)
			if generacion != _generacion:
				ocupado = false
				animacion_terminada.emit()
				return
	elif torre != null:
		## Sin animacion se conserva el doble golpe sintetizado.
		if duracion <= 0.0:
			_sonar("enroque", Posicion.REY)
		else:
			_sonar("mover", Posicion.TORRE)
	elif promocion != 0:
		_sonar("promocion")
	else:
		_sonar("mover", tipo)
	if jaque:
		_casilla_jaque = posicion.reyes[posicion.turno]
		_pulso_jaque = 0.0
		_sonar("jaque")
		_sacudir(_nodos.get(_casilla_jaque), 0.11)
	## (La transformacion de la promocion sigue sola: no se espera, el reloj del rival ya corre.)
	ocupado = false
	queue_redraw()
	animacion_terminada.emit()


# --- Como se mueve una pieza (lo leen el 2D y el 3D) ------------------------------------------------------------------

## Curva de avance con peso: arranca y frena suave (sin el tirón de una recta ni el frenazo de un "ease out").
static func _avance(u: float) -> float:
	return u * u * u * (u * (6.0 * u - 15.0) + 10.0)


## Lo que una pieza hace fuera de su casilla: alto sobre el tablero (en casillas), inclinacion (radianes) hacia
## "rumbo", aplaste (escala de ancho y alto al asentarse) y giro sobre si misma (promocion). Quedan como metadatos del
## nodo: el 2D los pinta aqui y la vista 3D los copia a su pieza.
func _volar(nodo: Node2D, alto: float, inclinacion: float = 0.0, rumbo: Vector2 = Vector2.RIGHT) -> void:
	if not is_instance_valid(nodo):
		return
	nodo.set_meta("alto", alto)
	nodo.set_meta("inclinacion", inclinacion)
	nodo.set_meta("rumbo", rumbo)
	_pintar_vuelo(nodo)


func _aplastar(nodo: Node2D, aplaste: Vector2) -> void:
	if not is_instance_valid(nodo):
		return
	nodo.set_meta("aplaste", aplaste)
	_pintar_vuelo(nodo)


## En 2D: en el aire la pieza sube un poco, crece (esta mas cerca) y se inclina; su sombra se separa, crece y se aclara.
func _pintar_vuelo(nodo: Node2D) -> void:
	var imagen: Node2D = nodo.get_node_or_null("imagen")
	var sombra: Node2D = nodo.get_node_or_null("sombra")
	if imagen == null or sombra == null:
		return
	var t: float = lado / 8.0
	var alto: float = minf(float(nodo.get_meta("alto", 0.0)), 1.2)
	var base: Vector2 = nodo.get_meta("escala")
	var aplaste: Vector2 = nodo.get_meta("aplaste", Vector2.ONE)
	var rumbo: Vector2 = nodo.get_meta("rumbo", Vector2.RIGHT)
	var crecer: float = 1.0 + alto * 0.16
	imagen.position = Vector2(0.0, -alto * t * 0.22)
	imagen.scale = base * crecer * aplaste
	## Aplastada, la pieza sigue apoyada en su pie (el sprite crece y se encoge desde su centro).
	imagen.position.y += (1.0 - aplaste.y) * t * 0.42
	imagen.rotation = float(nodo.get_meta("inclinacion", 0.0)) * 0.6 * rumbo.x
	## El giro sobre si misma (promocion) en plano: se estrecha y se da la vuelta, como una moneda.
	imagen.scale.x *= cos(float(nodo.get_meta("giro", 0.0)))
	sombra.position = (nodo.get_meta("sombra") as Vector2) * (1.0 + alto * 5.0)
	sombra.scale = base * (1.0 + alto * 0.22) * aplaste
	sombra.modulate.a = 0.28 * clampf(1.0 - alto * 0.5, 0.4, 1.0) if sombra is Sprite2D else sombra.modulate.a


## Lleva una pieza de donde esta a "hasta": arranca y frena con peso, sube en arco ("altura" en casillas; el caballo
## salta) y se inclina un poco hacia donde va. "plano" es un arco de techo plano: sube casi recto, pasa por encima y
## baja (la torre del enroque salta al rey). Devuelve el Tween para esperarlo.
func _viajar(nodo: Node2D, hasta: Vector2, duracion: float, altura: float, plano: bool = false, retraso: float = 0.0) -> Tween:
	var desde: Vector2 = nodo.position
	var rumbo: Vector2 = (hasta - desde).normalized() if desde.distance_to(hasta) > 0.5 else Vector2.RIGHT
	## Modo sobrio (menos movimiento): arco bajo y sin inclinarse. La torre del enroque igual pasa por encima del rey.
	var sobrio: bool = bool(Ajustes.leer("sobrio"))
	if sobrio and not plano:
		altura *= 0.35
	var inclinar: float = 0.0 if sobrio else 0.15
	var ref: WeakRef = weakref(nodo)
	var viaje: Tween = create_tween()
	if retraso > 0.0:
		viaje.tween_interval(retraso)
	viaje.tween_method(func(u: float) -> void:
		var pieza: Node2D = ref.get_ref() as Node2D
		if not _libre(pieza):
			return
		pieza.position = desde.lerp(hasta, _avance(u))
		var arco: float = (1.0 - pow(2.0 * u - 1.0, 4.0)) if plano else 4.0 * u * (1.0 - u)
		_volar(pieza, altura * arco, inclinar * sin(PI * u) * (0.4 if plano else 1.0), rumbo), 0.0, 1.0, duracion)
	viaje.tween_callback(func() -> void:
		var pieza: Node2D = ref.get_ref() as Node2D
		if _libre(pieza):
			_volar(pieza, 0.0, 0.0, rumbo))
	return viaje


## Al tocar el tablero: se aplasta un poco y rebota (las ligeras mas que las pesadas) y se balancea hacia donde iba
## hasta quedarse quieta.
func _asentar(nodo: Node2D, rumbo: Vector2 = Vector2.RIGHT, fuerza: float = 1.0) -> void:
	if _duracion(1.0) <= 0.0 or not is_instance_valid(nodo) or bool(Ajustes.leer("sobrio")):
		return
	var tipo: int = Posicion.tipo_de(int(nodo.get_meta("pieza")))
	var ligera: float = 1.0 if tipo in [Posicion.PEON, Posicion.CABALLO, Posicion.ALFIL] else 0.65
	var ref: WeakRef = weakref(nodo)
	_parar_asiento(nodo)
	var golpe: Tween = create_tween()
	## Se guarda en la pieza: si la vuelven a tomar mientras rebota, _alzar lo para (si no, le bajaria la altura).
	nodo.set_meta("asiento", golpe)
	golpe.tween_method(func(u: float) -> void:
		var pieza: Node2D = ref.get_ref() as Node2D
		if not _libre(pieza):
			return
		var amortiguado: float = exp(-u * 5.0) * fuerza * ligera
		var alto_relativo: float = 1.0 - 0.075 * amortiguado * cos(u * PI * 3.0)
		pieza.set_meta("aplaste", Vector2(1.0 + (1.0 - alto_relativo) * 0.7, alto_relativo))
		_volar(pieza, 0.0, 0.06 * amortiguado * sin(u * PI * 3.0), rumbo), 0.0, 1.0, _duracion(0.36))
	golpe.tween_callback(func() -> void:
		var pieza: Node2D = ref.get_ref() as Node2D
		if _libre(pieza):
			pieza.set_meta("aplaste", Vector2.ONE)
			_volar(pieza, 0.0, 0.0, rumbo))


## Un temblor corto de lado a lado: el rey que recibe un jaque, o la pieza que no puede ir a donde se solto.
func _sacudir(nodo: Variant, fuerza: float) -> void:
	if _duracion(1.0) <= 0.0 or bool(Ajustes.leer("sobrio")) or nodo == null or not is_instance_valid(nodo):
		return
	var ref: WeakRef = weakref(nodo)
	## Si otra animacion toma la pieza (el rey responde enseguida al jaque), el temblor la deja.
	var dueno: int = int((nodo as Node2D).get_meta("dueno", 0))
	var temblor: Tween = create_tween()
	temblor.tween_method(func(u: float) -> void:
		var pieza: Node2D = ref.get_ref() as Node2D
		if _libre(pieza) and int(pieza.get_meta("dueno", 0)) == dueno:
			_volar(pieza, float(pieza.get_meta("alto", 0.0)), fuerza * exp(-u * 4.0) * sin(u * PI * 6.0), Vector2.RIGHT), 0.0, 1.0, 0.45)
	temblor.tween_callback(func() -> void:
		var pieza: Node2D = ref.get_ref() as Node2D
		if _libre(pieza) and int(pieza.get_meta("dueno", 0)) == dueno:
			_volar(pieza, float(pieza.get_meta("alto", 0.0)), 0.0))


## Promocion: el peon sube girando y se encoge; la pieza nueva aparece girando, crece de mas y se asienta.
## Devuelve el tween (null si no hay animacion). La pieza nueva ya esta en _nodos: se puede tocar mientras aparece.
## Si poner() cambia la posicion en medio, el peon (que ya no esta en _nodos) se borra en el acto.
func _transformar(peon: Node2D, nueva: Node2D, generacion: int) -> Tween:
	if _duracion(1.0) <= 0.0 or bool(Ajustes.leer("sobrio")):
		peon.queue_free()
		return null
	peon.z_index = 31
	var dueno: int = int(nueva.get_meta("dueno", 0))
	nueva.set_meta("aplaste", Vector2(0.001, 0.001))
	_pintar_vuelo(nueva)
	var ref_peon: WeakRef = weakref(peon)
	var ref_nueva: WeakRef = weakref(nueva)
	var cambio: Tween = create_tween()
	cambio.tween_method(func(u: float) -> void:
		var viejo: Node2D = ref_peon.get_ref() as Node2D
		var llega: Node2D = ref_nueva.get_ref() as Node2D
		## Otra animacion (o la mano) tomo la pieza nueva, o cambio la posicion: el peon se va y no se toca mas nada.
		if generacion != _generacion or llega == null or int(llega.get_meta("dueno", 0)) != dueno:
			if viejo != null:
				viejo.queue_free()
			return
		if viejo != null:
			var k: float = clampf(u / 0.4, 0.0, 1.0)
			viejo.set_meta("giro", k * k * PI)
			viejo.set_meta("aplaste", Vector2.ONE * maxf(0.001, 1.0 - k * k))
			_volar(viejo, 0.35 * sin(k * PI * 0.5))
		if _libre(llega):
			var m: float = clampf((u - 0.25) / 0.75, 0.0, 1.0)
			## Crece de mas y vuelve (curva "back"): la pieza nueva llega con fuerza.
			var c: float = 1.70158
			var escala: float = 0.0 if m <= 0.0 else 1.0 + (c + 1.0) * pow(m - 1.0, 3.0) + c * pow(m - 1.0, 2.0)
			llega.set_meta("giro", -(1.0 - m) * (1.0 - m) * TAU * 0.75)
			llega.set_meta("aplaste", Vector2.ONE * maxf(0.001, escala))
			_volar(llega, 0.3 * sin(m * PI)), 0.0, 1.0, _duracion(0.55))
	cambio.tween_callback(func() -> void:
		var viejo: Node2D = ref_peon.get_ref() as Node2D
		var llega: Node2D = ref_nueva.get_ref() as Node2D
		if viejo != null:
			viejo.queue_free()
		if _libre(llega) and generacion == _generacion and int(llega.get_meta("dueno", 0)) == dueno:
			llega.set_meta("giro", 0.0)
			llega.set_meta("aplaste", Vector2.ONE)
			_volar(llega, 0.0)
			_asentar(llega, Vector2.RIGHT, 0.8))
	return cambio


## La pieza capturada se quiebra en fragmentos de su propia imagen, que saltan y se apagan.
func _romper(nodo: Node2D) -> void:
	var imagen: Sprite2D = nodo.get_node("imagen")
	var textura: Texture2D = imagen.texture
	var centro: Vector2 = nodo.position
	var escala: float = imagen.scale.x
	nodo.queue_free()
	if bool(Ajustes.leer("sobrio")) or _duracion(1.0) <= 0.0:
		return
	var ancho: float = textura.get_width()
	var celdas: int = 4
	var puntos: Array[Vector2] = []
	for y: int in celdas + 1:
		for x: int in celdas + 1:
			var punto: Vector2 = Vector2(x, y) / celdas
			if x > 0 and x < celdas and y > 0 and y < celdas:
				punto += Vector2(_azar.randf_range(-0.09, 0.09), _azar.randf_range(-0.09, 0.09))
			puntos.append(punto * ancho)
	for y: int in celdas:
		for x: int in celdas:
			var a: Vector2 = puntos[y * (celdas + 1) + x]
			var b: Vector2 = puntos[y * (celdas + 1) + x + 1]
			var c: Vector2 = puntos[(y + 1) * (celdas + 1) + x]
			var e: Vector2 = puntos[(y + 1) * (celdas + 1) + x + 1]
			for triangulo: Array in [[a, b, c], [b, e, c]]:
				_fragmento(textura, triangulo, centro, escala, ancho)
	var polvo: CPUParticles2D = CPUParticles2D.new()
	polvo.position = centro
	polvo.one_shot = true
	polvo.amount = 22
	polvo.lifetime = 0.5
	polvo.explosiveness = 0.95
	polvo.direction = Vector2(0, -1)
	polvo.spread = 180.0
	polvo.gravity = Vector2(0, 240)
	polvo.initial_velocity_min = lado * 0.05
	polvo.initial_velocity_max = lado * 0.2
	polvo.scale_amount_min = lado / 720.0 * 1.5
	polvo.scale_amount_max = lado / 720.0 * 4.0
	polvo.color = Color(_tema["clara"], 0.7)
	_capa_efectos.add_child(polvo)
	polvo.emitting = true
	_borrar_luego(polvo, 1.2)


func _borrar_luego(nodo: Node, segundos: float) -> void:
	var limpieza: Tween = nodo.create_tween()
	limpieza.tween_interval(segundos)
	limpieza.tween_callback(nodo.queue_free)


func _fragmento(textura: Texture2D, triangulo: Array, centro: Vector2, escala: float, ancho: float) -> void:
	var medio: Vector2 = (triangulo[0] + triangulo[1] + triangulo[2]) / 3.0
	var trozo: Polygon2D = Polygon2D.new()
	trozo.texture = textura
	trozo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	trozo.polygon = PackedVector2Array([triangulo[0] - medio, triangulo[1] - medio, triangulo[2] - medio])
	trozo.uv = PackedVector2Array([triangulo[0], triangulo[1], triangulo[2]])
	trozo.scale = Vector2(escala, escala)
	var desde_centro: Vector2 = (medio - Vector2(ancho, ancho) * 0.5) * escala
	trozo.position = centro + desde_centro
	_capa_efectos.add_child(trozo)
	var empuje: Vector2 = desde_centro.normalized() * _azar.randf_range(0.12, 0.42) * lado / 8.0
	empuje.y -= lado / 8.0 * _azar.randf_range(0.05, 0.25)
	var vida: float = _azar.randf_range(0.38, 0.6)
	var vuelo: Tween = create_tween().set_parallel(true)
	vuelo.tween_property(trozo, "position:x", trozo.position.x + empuje.x, vida).set_ease(Tween.EASE_OUT)
	vuelo.tween_property(trozo, "position:y", trozo.position.y + empuje.y + lado / 8.0 * 0.5, vida) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	vuelo.tween_property(trozo, "rotation", _azar.randf_range(-2.4, 2.4), vida)
	vuelo.tween_property(trozo, "modulate:a", 0.0, vida).set_ease(Tween.EASE_IN)
	vuelo.chain().tween_callback(trozo.queue_free)


func _destello(centro: Vector2) -> void:
	if bool(Ajustes.leer("sobrio")) or _duracion(1.0) <= 0.0:
		return
	var chispas: CPUParticles2D = CPUParticles2D.new()
	chispas.position = centro
	chispas.one_shot = true
	chispas.amount = 28
	chispas.lifetime = 0.7
	chispas.explosiveness = 0.9
	chispas.spread = 180.0
	chispas.gravity = Vector2(0, -60)
	chispas.initial_velocity_min = lado * 0.06
	chispas.initial_velocity_max = lado * 0.22
	chispas.scale_amount_min = lado / 720.0 * 2.0
	chispas.scale_amount_max = lado / 720.0 * 4.5
	chispas.color = Color(Estilo.ORO.lightened(0.3), 0.9)
	_capa_efectos.add_child(chispas)
	chispas.emitting = true
	_borrar_luego(chispas, 1.4)


func _temblar(fuerza: float) -> void:
	if bool(Ajustes.leer("sobrio")) or _duracion(1.0) <= 0.0:
		return
	var px: float = lado / 720.0 * 3.0 * fuerza
	var sacudida: Tween = create_tween()
	for i: int in 4:
		var punto: Vector2 = Vector2(_azar.randf_range(-px, px), _azar.randf_range(-px, px)) * (1.0 - i * 0.22)
		sacudida.tween_property(self, "_temblor", punto, 0.03)
	sacudida.tween_property(self, "_temblor", Vector2.ZERO, 0.04)


## El rey de ese color cae de lado (mate, rendicion o tiempo). En el mate, con un instante de camara lenta.
func caer_rey(color: int, camara_lenta: bool) -> void:
	var nodo: Node2D = _nodos.get(posicion.reyes[color])
	if nodo == null:
		return
	_casilla_jaque = -1
	_cayendo = true
	var lento: bool = camara_lenta and not bool(Ajustes.leer("sobrio")) and _duracion(1.0) > 0.0
	if lento:
		Engine.time_scale = 0.3
	var hacia: float = 1.0 if color == 0 else -1.0
	if _duracion(1.0) <= 0.0:
		nodo.rotation = PI / 2.0 * hacia
	else:
		nodo.z_index = 30
		var y0: float = nodo.position.y
		var ref: WeakRef = weakref(nodo)
		var caida: Tween = create_tween()
		caida.tween_method(func(u: float) -> void:
			var rey: Node2D = ref.get_ref() as Node2D
			if rey != null:
				var k: float = caida_en(u)
				rey.rotation = PI / 2.0 * hacia * k
				rey.position.y = y0 + lado / 8.0 * 0.22 * clampf(k, 0.0, 1.0), 0.0, 1.0, 0.7)
		await caida.finished
	await _recuperar_tiempo()
	_cayendo = false
	queue_redraw()


## Como cae un rey (0 de pie, 1 tumbado), u de 0 a 1: duda un instante (tiembla), se va inclinando cada vez mas rapido
## (como algo que vuelca de verdad), golpea y rebota un par de veces cada vez menos.
static func caida_en(u: float) -> float:
	if u < 0.18:
		return 0.05 * sin(u / 0.18 * PI * 2.0) * (1.0 - u / 0.18)
	if u < 0.68:
		var k: float = (u - 0.18) / 0.5
		return k * k
	var r: float = (u - 0.68) / 0.32
	return 1.0 - 0.09 * absf(sin(r * PI * 2.0)) * (1.0 - r)


## Despues de la camara lenta el tiempo vuelve a su paso poco a poco (un corte seco se nota como un tiron).
## Si el tablero se va en medio (salir al menu), _exit_tree deja el tiempo en 1: nunca queda una partida lenta.
func _recuperar_tiempo() -> void:
	if Engine.time_scale >= 1.0:
		return
	var vuelta: Tween = create_tween().set_ignore_time_scale(true)
	vuelta.tween_property(Engine, "time_scale", 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await vuelta.finished
	Engine.time_scale = 1.0


func _exit_tree() -> void:
	## Si la camara lenta es de este tablero (esta cayendo su rey), al irse el tiempo vuelve a su paso (su tween muere
	## con el). La de otro tablero no se toca.
	if _cayendo and Engine.time_scale < 1.0:
		Engine.time_scale = 1.0


# --- Entrada --------------------------------------------------------------------------------------------------------

## Enciende la zona de entrada (una vez encendida no se apaga: un tablero que se juega sigue recibiendo el raton
## aunque este un momento quieto mientras se anima una jugada). Los tableros de adorno nunca la encienden.
func _activar_zona() -> void:
	if _zona == null or _zona.focus_mode == Control.FOCUS_ALL:
		return
	_zona.mouse_filter = Control.MOUSE_FILTER_STOP
	_zona.focus_mode = Control.FOCUS_ALL
	_zona.size = Vector2(lado, lado)


## Lleva el foco al tablero para jugar con teclado o mando. No se lo quita a un campo donde se esta escribiendo,
## ni molesta a quien juega con raton.
func tomar_foco() -> void:
	if _zona == null or not is_inside_tree() or not con_teclas or _zona.focus_mode != Control.FOCUS_ALL:
		return
	var dueno: Control = get_viewport().gui_get_focus_owner()
	if dueno is LineEdit or dueno is TextEdit or not _zona.is_visible_in_tree():
		return
	_zona.grab_focus.call_deferred()


## Donde esta en la pantalla esa casilla (en 3D, la cabeza de su pieza si la tiene: es lo que toca el jugador).
func punto_global_de(casilla: int) -> Vector2:
	return get_global_transform() * _centro(casilla)


## La casilla que recibe un clic en ese punto de la pantalla (-1 si ninguna).
func casilla_en_global(punto: Vector2) -> int:
	return _casilla_en(get_global_transform().affine_inverse() * punto)


## El rectangulo de la pantalla que ocupan las 64 casillas tal como se ven.
func casillas_en_pantalla() -> Rect2:
	return get_global_transform() * Rect2(0.0, 0.0, lado, lado)


func tiene_foco() -> bool:
	return _zona != null and _zona.has_focus()


## Con que se esta jugando: el cursor de casillas solo se ve con teclado o mando.
func _input(evento: InputEvent) -> void:
	if anotar_entrada(evento):
		_ver_pista()
		queue_redraw()


## Mira un evento y recuerda si se juega con raton o con teclado/mando. Devuelve verdadero si eso cambio.
static func anotar_entrada(evento: InputEvent) -> bool:
	var antes: bool = con_teclas
	if evento is InputEventMouseButton or (evento is InputEventMouseMotion \
			and (evento as InputEventMouseMotion).relative.length_squared() > 4.0):
		con_teclas = false
		con_mando = false
	elif (evento is InputEventKey or evento is InputEventJoypadButton) and evento.is_pressed():
		con_teclas = true
		con_mando = evento is InputEventJoypadButton
	elif evento is InputEventJoypadMotion and absf((evento as InputEventJoypadMotion).axis_value) > 0.5:
		con_teclas = true
		con_mando = true
	return antes != con_teclas


func _al_enfocar() -> void:
	if _cursor < 0:
		_cursor = _casilla_de_partida()
	queue_redraw()


## Donde aparece el cursor: la pieza elegida, la ultima jugada o, si no hay nada, delante del rey propio.
func _casilla_de_partida() -> int:
	if _seleccion >= 0:
		return _seleccion
	if _ultima != 0:
		return _hacia_visible(_ultima)
	return 12 if orientacion == 0 else 52


func _al_entrar(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion:
		if _arrastrada != null:
			_arrastrada.position = (evento as InputEventMouseMotion).position
			_zona.accept_event()
	elif evento is InputEventMouseButton:
		var boton: InputEventMouseButton = evento
		if boton.button_index == MOUSE_BUTTON_LEFT:
			_cursor = -1
			if boton.pressed:
				_al_presionar(boton.position)
			else:
				_al_soltar(boton.position)
			queue_redraw()
			_zona.accept_event()
		elif boton.button_index == MOUSE_BUTTON_RIGHT and boton.pressed:
			_soltar_arrastre(true)
			_deseleccionar()
			_zona.accept_event()
	else:
		if _al_teclado(evento):
			_zona.accept_event()


## Jugar sin raton (teclado o mando): las flechas, la cruceta o la palanca mueven un cursor por las casillas; Intro,
## Espacio o el boton de aceptar eligen la pieza y despues la casilla; Escape o el boton de cancelar la sueltan.
## Al salirse por un borde el foco pasa a los botones de al lado. Devuelve verdadero si uso el evento.
func _al_teclado(evento: InputEvent) -> bool:
	var paso: Vector2i = Vector2i.ZERO
	if evento.is_action_pressed("ui_left", true):
		paso = Vector2i(-1, 0)
	elif evento.is_action_pressed("ui_right", true):
		paso = Vector2i(1, 0)
	elif evento.is_action_pressed("ui_up", true):
		paso = Vector2i(0, 1)
	elif evento.is_action_pressed("ui_down", true):
		paso = Vector2i(0, -1)
	if paso != Vector2i.ZERO:
		con_teclas = true
		if _cursor < 0:
			_cursor = _casilla_de_partida()
		else:
			if orientacion == 1:
				paso = -paso
			var columna: int = (_cursor & 7) + paso.x
			var fila: int = (_cursor >> 3) + paso.y
			if columna < 0 or columna > 7 or fila < 0 or fila > 7:
				# Fuera del tablero: que el foco siga su camino hacia los botones (si no hay ninguno, no pasa nada).
				return false
			_cursor = fila * 8 + columna
		_ver_pista()
		queue_redraw()
		return true
	if evento.is_action_pressed("ui_accept") and _cursor >= 0:
		_al_presionar(_centro(_cursor))
		_soltar_arrastre(true)
		queue_redraw()
		return true
	if evento.is_action_pressed("ui_cancel") and (_seleccion >= 0 or not _promocion.is_empty()):
		if not _promocion.is_empty():
			_al_presionar(Vector2(-1.0, -1.0))
		_deseleccionar()
		queue_redraw()
		return true
	return false


# --- Pista de como mover (solo hasta la primera jugada del jugador) ---------------------------------------------------

## Un renglon bajo el tablero que dice como se mueve, con raton o con mando segun lo que se este usando. Desaparece
## para siempre cuando el jugador hace su primera jugada.
func _ver_pista() -> void:
	if not is_inside_tree() or _zona == null:
		return
	var hace_falta: bool = interactivo and _zona.focus_mode == Control.FOCUS_ALL and not bool(Ajustes.leer("sabe_mover"))
	if not hace_falta:
		if _pista != null:
			_pista.visible = false
		return
	if _pista == null:
		_pista = Label.new()
		_pista.name = "pista"
		_pista.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pista.z_index = 70
		_pista.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pista.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_pista.add_theme_color_override("font_color", Estilo.TEXTO)
		_pista.add_theme_stylebox_override("normal", Estilo.caja(Color(Estilo.FONDO, 0.94), 8, Color(Estilo.ORO, 0.7), 6))
		add_child(_pista)
		# El tablero se coloca despues de medirse: la pista se vuelve a sujetar cuando cambia de sitio.
		set_notify_transform(true)
	_pista.visible = true
	_pista.text = tr("PISTA_MOVER_MANDO") if con_teclas else tr("PISTA_MOVER")
	_pista.add_theme_font_size_override("font_size", int(clampf(lado / 8.0 * 0.2, 13.0, 18.0)))
	_pista.size = _pista.get_minimum_size()
	_sujetar_pista()


## La pista va debajo del marco (no encima de las letras de las columnas); si ahi se saldria de la ventana (a 1280x720
## quedaba cortada por abajo), sube lo justo para verse entera.
func _sujetar_pista() -> void:
	if _pista == null or not _pista.visible or not is_inside_tree():
		return
	var abajo: float = lado + _marco() + 2.0
	var tope: float = get_viewport_rect().size.y - global_position.y - _pista.size.y - 6.0
	if tope > lado * 0.5:
		abajo = minf(abajo, tope)
	_pista.position = Vector2((lado - _pista.size.x) * 0.5, abajo).floor()


func _notification(que: int) -> void:
	if que == NOTIFICATION_TRANSFORM_CHANGED:
		_sujetar_pista()


func _ya_sabe_mover() -> void:
	if not bool(Ajustes.leer("sabe_mover")):
		Ajustes.poner("sabe_mover", true)
	_ver_pista()


func _puede_mover() -> bool:
	return interactivo and not ocupado and mueve_humano[posicion.turno]


func _al_presionar(punto: Vector2) -> void:
	var casilla: int = _casilla_en(punto)
	if not _promocion.is_empty():
		var opciones: PackedInt32Array = _casillas_promocion()
		var indice: int = opciones.find(casilla)
		var jugadas: Array = _promocion["jugadas"]
		_promocion.clear()
		for nodo: Node in get_tree().get_nodes_in_group("octava_promocion"):
			nodo.queue_free()
		queue_redraw()
		if indice >= 0:
			jugada_elegida.emit(int(jugadas[indice]))
		else:
			poner(posicion, _ultima)
		return
	if casilla < 0 or not _puede_mover():
		_deseleccionar()
		return
	if _seleccion >= 0 and _destinos.has(casilla) and casilla != _seleccion:
		_intentar(casilla)
		return
	var p: int = posicion.pieza(casilla)
	if p != 0 and Posicion.color_de(p) == posicion.turno and solo_tipo != 0 and Posicion.tipo_de(p) != solo_tipo:
		# Mano y cerebro: esa no es la pieza que dijo el cerebro.
		_sonar("ilegal")
		_deseleccionar()
		return
	if p != 0 and Posicion.color_de(p) == posicion.turno:
		_seleccion = casilla
		_destinos.clear()
		for j: int in posicion.legales():
			if Posicion.desde_de(j) != casilla:
				continue
			_anotar_destino(Posicion.hacia_de(j), j)
			if Posicion.es_enroque(j):
				_anotar_destino(_hacia_visible(j), j)
		_arrastrada = _nodos.get(casilla)
		if _arrastrada != null:
			_arrastrada.z_index = 40
			_arrastrada.position = punto
			_alzar(_arrastrada, ALTO_EN_LA_MANO)
		queue_redraw()
	else:
		_deseleccionar()


func _anotar_destino(casilla: int, j: int) -> void:
	if not _destinos.has(casilla):
		_destinos[casilla] = []
	# Si a una casilla se llega con una jugada normal y con un enroque (Chess960), gana la normal.
	if Posicion.es_enroque(j) and not (_destinos[casilla] as Array).is_empty():
		return
	(_destinos[casilla] as Array).append(j)


func _al_soltar(punto: Vector2) -> void:
	if _arrastrada == null:
		return
	var casilla: int = _casilla_en(punto)
	if casilla >= 0 and casilla != _seleccion and _destinos.has(casilla):
		var nodo: Node2D = _arrastrada
		_soltar_arrastre(false)
		nodo.position = _centro(casilla)
		_intentar(casilla)
	else:
		var invalida: bool = casilla >= 0 and casilla != _seleccion
		if invalida:
			_sonar("ilegal")
		_soltar_arrastre(true, invalida)


func _soltar_arrastre(volver: bool, negar: bool = false) -> void:
	if _arrastrada == null:
		return
	var nodo: Node2D = _arrastrada
	_arrastrada = null
	nodo.z_index = 10
	if _alzando != null and _alzando.is_valid():
		_alzando.kill()
	if not volver:
		## Va a jugarse: la animacion de la jugada la baja desde donde quedo.
		return
	var regreso: Vector2 = _centro(_seleccion) if _seleccion >= 0 else nodo.position
	var alto: float = float(nodo.get_meta("alto", 0.0))
	if _duracion(1.0) <= 0.0:
		nodo.position = regreso
		_volar(nodo, 0.0)
		return
	## Vuelve a su casilla por el aire y se posa (con un "no" si se solto donde no podia ir).
	var desde: Vector2 = nodo.position
	var ref: WeakRef = weakref(nodo)
	var vuelta: Tween = create_tween()
	## Guardado en la pieza como su animacion en curso: si la vuelven a agarrar, _alzar lo cancela.
	nodo.set_meta("asiento", vuelta)
	vuelta.tween_method(func(u: float) -> void:
		var pieza: Node2D = ref.get_ref() as Node2D
		if _libre(pieza):
			pieza.position = desde.lerp(regreso, _avance(u))
			_volar(pieza, alto * (1.0 - u * u)), 0.0, 1.0, _duracion(0.16))
	vuelta.tween_callback(func() -> void:
		var pieza: Node2D = ref.get_ref() as Node2D
		if _libre(pieza):
			_volar(pieza, 0.0)
			if negar:
				_sacudir(pieza, 0.14)
			elif alto > 0.05:
				_asentar(pieza, Vector2.RIGHT, 0.6))


## Una pieza que alguna animacion puede mover: existe y no la tiene la mano. Lo que el jugador agarra manda sobre
## cualquier animacion que le quede (regreso, asentamiento, transformacion): esas dejan de escribirla.
func _libre(pieza: Node2D) -> bool:
	return pieza != null and pieza != _arrastrada


## Una animacion nueva toma la pieza: las que quedaban (regreso, asentamiento, transformacion) dejan de escribirla.
## Devuelve la marca de esta toma; la transformacion la compara para saber si sigue siendo suya.
func _tomar(nodo: Node2D) -> int:
	_parar_asiento(nodo)
	## La animacion cortada pudo dejarla encogida o de canto (promocion): la nueva empieza con la pieza entera.
	nodo.set_meta("giro", 0.0)
	nodo.set_meta("aplaste", Vector2.ONE)
	var marca: int = int(nodo.get_meta("dueno", 0)) + 1
	nodo.set_meta("dueno", marca)
	return marca


func _parar_asiento(nodo: Node2D) -> void:
	if not nodo.has_meta("asiento"):
		return
	var previo: Variant = nodo.get_meta("asiento")
	if previo is Tween and (previo as Tween).is_valid():
		(previo as Tween).kill()
		nodo.set_meta("aplaste", Vector2.ONE)
	nodo.remove_meta("asiento")


## Sube la pieza que se toma con la mano (en 3D se ve subir y su sombra crecer).
func _alzar(nodo: Node2D, alto: float) -> void:
	if _alzando != null and _alzando.is_valid():
		_alzando.kill()
	_tomar(nodo)
	nodo.set_meta("aplaste", Vector2.ONE)
	nodo.set_meta("giro", 0.0)
	if _duracion(1.0) <= 0.0:
		_volar(nodo, alto)
		return
	var desde: float = float(nodo.get_meta("alto", 0.0))
	var ref: WeakRef = weakref(nodo)
	_alzando = create_tween()
	_alzando.tween_method(func(valor: float) -> void:
		_volar(ref.get_ref() as Node2D, valor), desde, alto, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _deseleccionar() -> void:
	if _seleccion >= 0:
		_seleccion = -1
		_destinos.clear()
		queue_redraw()


func _intentar(casilla: int) -> void:
	var jugadas: Array = _destinos[casilla]
	_ya_sabe_mover()
	if jugadas.size() == 1:
		jugada_elegida.emit(int(jugadas[0]))
		return
	# Varias jugadas a la misma casilla: es una promocion. Se muestran las cuatro piezas para elegir.
	## Si el peon llego arrastrado, se posa: en el aire taparia las piezas para elegir.
	var peon: Node2D = _nodos.get(_seleccion)
	if peon != null:
		_tomar(peon)
		_volar(peon, 0.0)
	_promocion = {"casilla": casilla, "jugadas": jugadas, "color": posicion.turno}
	_seleccion = -1
	_destinos.clear()
	var casillas: PackedInt32Array = _casillas_promocion()
	for i: int in jugadas.size():
		var pieza_nueva: int = (posicion.turno << 3) | Posicion.promocion_de(int(jugadas[i]))
		var nodo: Node2D = _crear_pieza(pieza_nueva, casillas[i])
		nodo.z_index = 60
		nodo.add_to_group("octava_promocion")
	queue_redraw()


## Las cuatro casillas donde se ofrecen dama, torre, alfil y caballo: desde la de coronacion hacia el centro.
func _casillas_promocion() -> PackedInt32Array:
	var casilla: int = int(_promocion["casilla"])
	var paso: int = -8 if (casilla >> 3) == 7 else 8
	return PackedInt32Array([casilla, casilla + paso, casilla + paso * 2, casilla + paso * 3])
