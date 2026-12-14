class_name Tablero3D
extends Tablero
## La vista 3D del tablero. Hereda todo lo que decide Tablero (seleccion, destinos, promocion, cursor de teclado y
## mando, animacion de cada jugada): lo de alla sigue moviendo "apoderados" 2D invisibles en una cuadricula vista
## desde arriba, y aqui cada apoderado tiene su pieza 3D que lo sigue. El raton se traduce con un rayo de la camara a
## esa cuadricula, asi las reglas y la entrada son las mismas en 2D y en 3D.
## Nada de lo que se ve aqui sale de la evaluacion del motor: los acercamientos de camara son por hechos del tablero
## (captura, jaque, promocion, mate), los mismos que ya suenan en 2D.

## Ancho del marco y grosor del tablero, en casillas.
const MARCO: float = 0.55
const GROSOR: float = 0.32
const INCLINACION: float = 58.0
const LUZ_LAMPARA: Color = Color(1.0, 0.8, 0.6)
const CAMPO_VISION: float = 30.0
const CAPA_MUNDO: int = 1
const CAPA_TROZOS: int = 2

var _caja: SubViewportContainer
var _vista: SubViewport
var _reduccion: SubViewport
var _raiz: Node3D
var _camara: Camera3D
var _lampara: SpotLight3D
var _entorno: Environment
var _atributos: CameraAttributesPractical
var _cara: MeshInstance3D
var _cuerpo: MeshInstance3D
var _mesa: MeshInstance3D
var _ambiente3d: Fondo3D
var _velo: MeshInstance3D
var _efectos3d: Node3D
var _rotulos: Array[Label3D] = []
## Apoderado 2D (Node2D) -> su pieza 3D (MeshInstance3D).
var _mallas: Dictionary = {}
var _img_relleno: Image
var _img_anillo: Image
var _img_forma: Image
var _tex_relleno: ImageTexture
var _tex_anillo: ImageTexture
var _tex_forma: ImageTexture
var _calidad: int = -1
var _clase: String = "madera"
## Camara: giro y altura que elige el jugador (rueda del raton apretada), acercamiento con la rueda, y lo que mueven
## las jugadas fuertes y el temblor.
var _giro: float = 0.0
var _altura: float = INCLINACION
var _zoom: float = 1.0
var _dist_base: float = 16.0
var _objetivo_base: Vector3 = Vector3(0, 0.3, 0)
var _foco_jugada: Vector3 = Vector3.ZERO
var _zoom_jugada: float = 1.0
var _sacudida: Vector3 = Vector3.ZERO
var _vaiven: float = 0.0
var _orbitando: bool = false
## Hacia donde va la camara cuando la gira el jugador (raton o palanca derecha del mando): llega suave, sin saltos.
## INF = nadie la esta girando.
var _giro_objetivo: float = INF
var _altura_objetivo: float = INF
## Donde se apreto el boton (pantalla) y que punto de la cuadricula dio: si se suelta casi en el mismo sitio es un clic,
## no un arrastre, y vale la misma casilla (si no, al soltar sobre la cabeza de la pieza el rayo seguiria de largo
## hasta la casilla de detras y podria jugarla sin querer).
var _apretado_en: Vector2 = Vector2(-1000.0, -1000.0)
var _apretado_cuadricula: Vector2 = Vector2.ZERO
var _encuadrado: Vector2i = Vector2i.ZERO
var _zona_encuadrada: Rect2 = Rect2()
## Pixeles de la imagen 3D por cada punto de la interfaz (ver _ajustar_fondo).
var _escala_imagen: float = 1.0
var _camara_tween: Tween
static var _suave: GradientTexture2D
## Materiales de particulas y la caja de los trozos, hechos una vez: crearlos en cada captura obliga a Godot a
## rehacer su sombreador y sus texturas en ese mismo cuadro.
static var _procesos: Dictionary = {}
static var _cuadros: Dictionary = {}
static var _caja_trozo: BoxMesh
static var _rebote: PhysicsMaterial
static var _cuna_trozo: PrismMesh
static var _sombra_suave: GradientTexture2D
## Sombras de contacto (una por pieza en el aire), reutilizadas.
var _sombras: Array[Decal] = []


## Un tablero nuevo, 2D o 3D segun el ajuste.
static func crear() -> Tablero:
	return crear_con(bool(Ajustes.leer("vista_3d")))


static func crear_con(tres_d: bool) -> Tablero:
	return Tablero3D.new() if tres_d else Tablero.new()


static func es_3d(tablero: Tablero) -> bool:
	return tablero is Tablero3D


## Cambia un tablero por el de la otra vista sin perder nada: posicion, ultima jugada, orientacion, quien mueve, las
## marcas y quien escucha sus senales. Solo se llama con el tablero quieto (ocupado_del_todo() falso).
static func reemplazar(viejo: Tablero, tres_d: bool) -> Tablero:
	var nuevo: Tablero = crear_con(tres_d)
	nuevo.lado = viejo.lado
	nuevo.orientacion = viejo.orientacion
	nuevo.mueve_humano = viejo.mueve_humano.duplicate()
	nuevo.solo_tipo = viejo.solo_tipo
	nuevo.mudo = viejo.mudo
	nuevo.calma = viejo.calma
	nuevo.suavidad_db = viejo.suavidad_db
	nuevo.acercar_en_jugadas = viejo.acercar_en_jugadas
	nuevo.marcas = viejo.marcas.duplicate()
	nuevo.position = viejo.position
	nuevo.interactivo = viejo.interactivo
	nuevo.posicion = viejo.posicion.copia()
	for conexion: Dictionary in viejo.jugada_elegida.get_connections():
		nuevo.jugada_elegida.connect(conexion["callable"])
	for conexion: Dictionary in viejo.animacion_terminada.get_connections():
		nuevo.animacion_terminada.connect(conexion["callable"])
	var padre: Node = viejo.get_parent()
	var indice: int = viejo.get_index()
	## Un fundido, no un corte: la imagen del tablero viejo se queda encima y se desvanece mientras aparece el nuevo.
	var foto: TextureRect = _foto_para_fundido(viejo)
	var tenia_foco: bool = viejo.tiene_foco()
	var ultima: int = viejo._ultima
	## La pieza elegida y sus destinos siguen elegidos en la otra vista (la promocion no: ocupa el tablero y no se cambia).
	var seleccion: int = viejo._seleccion
	var cursor: int = viejo._cursor
	var destinos: Dictionary = viejo._destinos.duplicate(true)
	padre.remove_child(viejo)
	viejo.queue_free()
	padre.add_child(nuevo)
	padre.move_child(nuevo, indice)
	nuevo.poner(nuevo.posicion, ultima)
	nuevo._cursor = cursor
	if seleccion >= 0:
		nuevo._seleccion = seleccion
		nuevo._destinos = destinos
		nuevo.queue_redraw()
		if nuevo is Tablero3D:
			(nuevo as Tablero3D).actualizar_marcas()
	if tenia_foco:
		nuevo.tomar_foco()
	if foto != null:
		## Al pasar a 3D la camara empieza mirando desde arriba (como el 2D) y baja a su sitio.
		if nuevo is Tablero3D:
			var tres: Tablero3D = nuevo
			tres._altura = 86.0
			tres._altura_objetivo = INCLINACION
		var fundido: Tween = foto.create_tween()
		fundido.tween_property(foto, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fundido.tween_callback(foto.get_parent().queue_free)
	return nuevo


## La imagen de lo que se ve ahora del tablero (con su margen), puesta en una capa encima de todo en el mismo sitio.
## Nada si no hay animaciones (velocidad 0 o modo sobrio) o sin pantalla.
static func _foto_para_fundido(viejo: Tablero) -> TextureRect:
	if not viejo.is_inside_tree() or DisplayServer.get_name() == "headless" or bool(Ajustes.leer("sobrio")) \
			or float(Ajustes.leer("velocidad")) <= 0.0:
		return null
	var margen: float = viejo._marco() + viejo.lado / 8.0 * 0.45
	var esquina: Vector2 = viejo.get_global_transform_with_canvas() * Vector2(-margen, -margen)
	var ancho: float = (viejo.lado + 2.0 * margen) * viejo.get_global_transform_with_canvas().get_scale().x
	var pantalla: Image = viejo.get_viewport().get_texture().get_image()
	var zona: Rect2i = Rect2i(Vector2i(esquina.floor()), Vector2i(ceili(ancho), ceili(ancho))).intersection(
		Rect2i(Vector2i.ZERO, pantalla.get_size()))
	if zona.size.x < 8 or zona.size.y < 8:
		return null
	var capa: CanvasLayer = CanvasLayer.new()
	capa.layer = 20
	viejo.get_tree().root.add_child(capa)
	## Un TextureRect que se queda con el raton: mientras se desvanece, nadie toca a ciegas el tablero nuevo de debajo.
	var foto: TextureRect = TextureRect.new()
	foto.texture = ImageTexture.create_from_image(pantalla.get_region(zona))
	foto.position = Vector2(zona.position)
	foto.size = Vector2(zona.size)
	foto.mouse_filter = Control.MOUSE_FILTER_STOP
	capa.add_child(foto)
	return foto


func _ready() -> void:
	_construir()
	super._ready()
	_fondo.visible = false
	_ajustar_fondo()
	if DisplayServer.get_name() != "headless":
		_precalentar.call_deferred()


func _exit_tree() -> void:
	super._exit_tree()
	## El fondo del programa deja de prolongar esta imagen en cuanto el tablero se va (no espera a notar que no se dibuja).
	if _reduccion != null and Fondo3D.imagen == _reduccion.get_texture():
		Fondo3D.imagen = null
		Fondo3D.foco_cuadro = -1
	if _cayendo:
		Engine.time_scale = 1.0


# --- El mundo 3D ----------------------------------------------------------------------------------------------------

func _construir() -> void:
	_caja = SubViewportContainer.new()
	_caja.name = "vista3d"
	_caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caja.stretch = false
	var fundido: ShaderMaterial = ShaderMaterial.new()
	fundido.shader = load("res://src/ui/vista3d/borde_3d.gdshader")
	_caja.material = fundido
	add_child(_caja)
	_vista = SubViewport.new()
	_vista.own_world_3d = true
	_vista.gui_disable_input = true
	_vista.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	_vista.size = Vector2i(64, 64)
	_caja.add_child(_vista)
	## Copia diminuta y promediada de la imagen, para que el fondo del programa prolongue su borde (Fondo3D.imagen).
	_reduccion = SubViewport.new()
	_reduccion.name = "reduccion"
	_reduccion.size = Vector2i(64, 64)
	_reduccion.disable_3d = true
	_reduccion.gui_disable_input = true
	_reduccion.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	var copia: ColorRect = ColorRect.new()
	copia.size = Vector2(64, 64)
	var promedio: ShaderMaterial = ShaderMaterial.new()
	promedio.shader = load("res://src/ui/vista3d/reducir_3d.gdshader")
	promedio.set_shader_parameter("origen", _vista.get_texture())
	copia.material = promedio
	_reduccion.add_child(copia)
	add_child(_reduccion)

	_entorno = Environment.new()
	_entorno.background_mode = Environment.BG_COLOR
	_entorno.background_color = Color(0.02, 0.015, 0.012)
	_entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_entorno.ambient_light_color = Color(0.6, 0.47, 0.38)
	_entorno.ambient_light_energy = 0.2
	_entorno.tonemap_mode = Environment.TONE_MAPPER_ACES
	_entorno.tonemap_exposure = 1.05
	_entorno.glow_intensity = 0.5
	_entorno.glow_bloom = 0.04
	_entorno.glow_hdr_threshold = 1.15
	_entorno.ssao_radius = 0.55
	_entorno.ssao_intensity = 1.6
	_entorno.volumetric_fog_density = 0.016
	_entorno.volumetric_fog_albedo = Color(0.92, 0.82, 0.72)
	_entorno.volumetric_fog_anisotropy = 0.4
	_entorno.volumetric_fog_length = 40.0
	_entorno.adjustment_enabled = true
	_entorno.adjustment_contrast = 1.06
	_entorno.adjustment_saturation = 0.92
	var ambiente: WorldEnvironment = WorldEnvironment.new()
	ambiente.environment = _entorno
	_vista.add_child(ambiente)
	_atributos = CameraAttributesPractical.new()
	_atributos.dof_blur_far_distance = 21.0
	_atributos.dof_blur_far_transition = 9.0
	_atributos.dof_blur_amount = 0.05
	_camara = Camera3D.new()
	_camara.fov = CAMPO_VISION
	_camara.near = 0.5
	_camara.far = 90.0
	_camara.attributes = _atributos
	_camara.current = true
	_vista.add_child(_camara)

	# La lampara: luz calida desde arriba y un poco de lado, con sombras suaves y su cono en la niebla.
	_lampara = SpotLight3D.new()
	_lampara.transform = Transform3D(Basis.looking_at(Vector3(-2.6, -15.0, -3.6)), Vector3(2.6, 15.0, 4.2))
	_lampara.light_color = LUZ_LAMPARA
	_lampara.light_energy = 30.0
	_lampara.spot_range = 40.0
	_lampara.spot_attenuation = 1.2
	## Un cono algo mas abierto que el tablero: la fila del fondo (piezas negras) tambien se lee.
	_lampara.spot_angle = 25.0
	_lampara.spot_angle_attenuation = 1.6
	_lampara.shadow_enabled = true
	_lampara.shadow_bias = 0.02
	_lampara.shadow_normal_bias = 1.2
	_lampara.light_volumetric_fog_energy = 1.3
	_vista.add_child(_lampara)
	# Contraluz frio desde detras: recorta las piezas oscuras contra el fondo.
	var contraluz: OmniLight3D = OmniLight3D.new()
	contraluz.position = Vector3(-2.0, 7.5, -12.0)
	contraluz.light_color = Color(0.55, 0.65, 0.95)
	contraluz.light_energy = 2.2
	contraluz.light_specular = 0.25
	contraluz.omni_range = 26.0
	contraluz.light_volumetric_fog_energy = 0.0
	_vista.add_child(contraluz)

	# La mesa y su suelo fisico (donde caen los trozos).
	_mesa = MeshInstance3D.new()
	var plano: PlaneMesh = PlaneMesh.new()
	plano.size = Vector2(60, 60)
	_mesa.mesh = plano
	_mesa.position = Vector3(0, -GROSOR, 0)
	_vista.add_child(_mesa)
	## Lo que rodea al tablero (mesa de madera o de piedra, la luz del cuarto, sus objetos): ver Fondo3D.
	_ambiente3d = Fondo3D.new()
	_ambiente3d.name = "ambiente"
	_vista.add_child(_ambiente3d)
	var suelo: StaticBody3D = StaticBody3D.new()
	suelo.collision_layer = CAPA_MUNDO
	suelo.collision_mask = 0
	var limite: CollisionShape3D = CollisionShape3D.new()
	limite.shape = WorldBoundaryShape3D.new()
	suelo.position = Vector3(0, -GROSOR, 0)
	suelo.add_child(limite)
	_vista.add_child(suelo)

	_raiz = Node3D.new()
	_raiz.name = "raiz"
	_vista.add_child(_raiz)
	var ancho: float = 8.0 + 2.0 * MARCO
	_cuerpo = MeshInstance3D.new()
	var bloque: BoxMesh = BoxMesh.new()
	bloque.size = Vector3(ancho, GROSOR, ancho)
	_cuerpo.mesh = bloque
	_cuerpo.position = Vector3(0, -GROSOR * 0.5, 0)
	_cuerpo.material_override = StandardMaterial3D.new()
	_raiz.add_child(_cuerpo)
	var cuerpo_fisico: StaticBody3D = StaticBody3D.new()
	cuerpo_fisico.collision_layer = CAPA_MUNDO
	cuerpo_fisico.collision_mask = 0
	var forma: CollisionShape3D = CollisionShape3D.new()
	var caja_forma: BoxShape3D = BoxShape3D.new()
	caja_forma.size = bloque.size
	forma.shape = caja_forma
	cuerpo_fisico.position = _cuerpo.position
	cuerpo_fisico.add_child(forma)
	_raiz.add_child(cuerpo_fisico)
	_cara = MeshInstance3D.new()
	var cara: PlaneMesh = PlaneMesh.new()
	cara.size = Vector2(ancho, ancho)
	cara.subdivide_width = 8
	cara.subdivide_depth = 8
	_cara.mesh = cara
	_cara.position = Vector3(0, 0.001, 0)
	var pintura: ShaderMaterial = ShaderMaterial.new()
	pintura.shader = load("res://src/ui/vista3d/tablero_3d.gdshader")
	_cara.material_override = pintura
	_raiz.add_child(_cara)

	_img_relleno = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	_img_anillo = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	_img_forma = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	_tex_relleno = ImageTexture.create_from_image(_img_relleno)
	_tex_anillo = ImageTexture.create_from_image(_img_anillo)
	_tex_forma = ImageTexture.create_from_image(_img_forma)
	_velo = MeshInstance3D.new()
	var velo: PlaneMesh = PlaneMesh.new()
	velo.size = Vector2(8, 8)
	_velo.mesh = velo
	_velo.position = Vector3(0, 0.006, 0)
	_velo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var marcas_3d: ShaderMaterial = ShaderMaterial.new()
	marcas_3d.shader = load("res://src/ui/vista3d/casillas_3d.gdshader")
	marcas_3d.set_shader_parameter("relleno", _tex_relleno)
	marcas_3d.set_shader_parameter("anillo", _tex_anillo)
	marcas_3d.set_shader_parameter("forma", _tex_forma)
	marcas_3d.set_shader_parameter("verde", Estilo.VERDE)
	marcas_3d.set_shader_parameter("oro", Estilo.ORO)
	marcas_3d.set_shader_parameter("rojo", Estilo.ROJO)
	_velo.material_override = marcas_3d
	_raiz.add_child(_velo)
	_efectos3d = Node3D.new()
	_efectos3d.name = "efectos"
	_raiz.add_child(_efectos3d)
	for i: int in 16:
		var rotulo: Label3D = Label3D.new()
		rotulo.font = Estilo.texto()
		rotulo.font_size = 44
		rotulo.pixel_size = 0.0055
		rotulo.outline_size = 0
		rotulo.shaded = false
		rotulo.modulate = Color(Estilo.TEXTO, 0.72)
		rotulo.rotation_degrees = Vector3(-90, 0, 0)
		rotulo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fila: int = i % 8
		if i < 8:
			rotulo.position = Vector3(fila - 3.5, 0.004, 4.0 + MARCO * 0.52)
		else:
			rotulo.position = Vector3(-4.0 - MARCO * 0.52, 0.004, fila - 3.5)
		_raiz.add_child(rotulo)
		_rotulos.append(rotulo)


func aplicar_ajustes() -> void:
	var tema: Dictionary = Estilo.TABLEROS.get(str(Ajustes.leer("tablero")), Estilo.TABLEROS["nogal"])
	_clase = str(tema["material"])
	super.aplicar_ajustes()
	if _cara == null:
		return
	var pintura: ShaderMaterial = _cara.material_override
	var materiales: Dictionary = {"madera": 0.0, "marmol": 1.0, "pizarra": 2.0, "pintado": 3.0}
	pintura.set_shader_parameter("material", float(materiales.get(_clase, 0.0)))
	pintura.set_shader_parameter("clara", tema["clara"])
	pintura.set_shader_parameter("oscura", tema["oscura"])
	pintura.set_shader_parameter("borde", tema["borde"])
	pintura.set_shader_parameter("oro", Estilo.ORO)
	var lados: StandardMaterial3D = _cuerpo.material_override
	lados.albedo_color = (tema["borde"] as Color).darkened(0.25)
	lados.roughness = 0.45
	lados.clearcoat_enabled = true
	lados.clearcoat = 0.5
	for clave: Variant in _mallas:
		var malla: MeshInstance3D = _mallas[clave]
		if is_instance_valid(clave) and is_instance_valid(malla):
			## (El juego de piezas 3D no hace falta ponerlo aqui: super.aplicar_ajustes() ya volvio a crear las piezas.)
			malla.material_override = Piezas3D.material(_clase, Posicion.color_de(int((clave as Node2D).get_meta("pieza"))))
	_aplicar_calidad()
	_ambiente3d.aplicar(_entorno, _mesa, Calidad3D.nivel())
	_rotular()


## La luz de la sala templa la lampara (calida al abrir, fria en el final, mas roja con tension). Siempre suave.
func ambientar(color: Color) -> void:
	if _lampara == null:
		return
	var destino: Color = LUZ_LAMPARA.lerp(Color(color.r, color.g, color.b), clampf(color.a * 4.0, 0.0, 0.45))
	if _duracion(1.0) <= 0.0 or bool(Ajustes.leer("sobrio")):
		_lampara.light_color = destino
		return
	create_tween().tween_property(_lampara, "light_color", destino, 1.2).set_trans(Tween.TRANS_SINE)


func _aplicar_calidad() -> void:
	var nivel: int = Calidad3D.nivel()
	if nivel == _calidad:
		return
	_calidad = nivel
	Calidad3D.aplicar(nivel, _vista, _entorno, _atributos, _lampara)


func _ajustar_fondo() -> void:
	super._ajustar_fondo()
	if _caja == null:
		return
	var margen: float = _marco() + lado / 8.0 * 0.45
	var total: float = floorf(lado + 2.0 * margen)
	## Primero la imagen y despues su caja. La caja nunca mide menos que la imagen que lleva dentro: en el otro orden,
	## al achicarse el tablero la caja se quedaba con el tamano viejo, y el raton y la camara contaban con una escala
	## que no era la de la imagen (tablero lejano y corrido, piezas que no se dejaban tocar).
	## La imagen se dibuja con los pixeles de la pantalla: con la interfaz agrandada (ajuste «Tamano de la interfaz»,
	## lo normal en 4K) lleva mas pixeles que puntos, y su caja se encoge lo mismo para ocupar su sitio. Asi el tablero
	## 3D se ve nitido tambien a 200 %.
	_escala_imagen = _factor()
	var pixeles: int = maxi(8, roundi(total * _escala_imagen))
	_vista.size = Vector2i(pixeles, pixeles)
	_caja.update_minimum_size()
	_caja.scale = Vector2.ONE / _escala_imagen
	_caja.position = Vector2(-margen, -margen)
	_caja.size = Vector2(_vista.size)
	_ajustar_zona()
	if is_inside_tree() and _falta_encuadrar():
		_encuadrar()


## Cuantos pixeles de pantalla tiene cada punto de la interfaz (el ajuste «Tamano de la interfaz»).
func _factor() -> float:
	if not is_inside_tree():
		return 1.0
	return clampf(get_window().content_scale_factor, 0.25, 4.0)


## La imagen cambio de tamano, o la parte de ella que se ve en la ventana (el tablero se movio de sitio): la camara
## tiene que volver a encuadrar.
func _falta_encuadrar() -> bool:
	return _vista.size != _encuadrado or not _zona_visible().is_equal_approx(_zona_encuadrada)


## La caja de la imagen mide lo que la imagen (se dibuja sin estirar): si algo las descuadra, o cambia el tamano de la
## interfaz con el tablero abierto, se corrige aqui.
func _cuadrar_caja() -> void:
	if not is_equal_approx(_factor(), _escala_imagen):
		_ajustar_fondo()
	elif not imagen_cuadrada():
		_caja.update_minimum_size()
		_caja.size = Vector2(_vista.size)
		_ajustar_zona()


## Verdadero si la caja que muestra la imagen 3D mide lo mismo que la imagen: de eso dependen el raton y el encuadre.
func imagen_cuadrada() -> bool:
	return _caja.size.is_equal_approx(Vector2(_vista.size)) and _caja.scale.is_equal_approx(Vector2.ONE / _escala_imagen)


## Tamano de la imagen 3D en puntos de la interfaz (lo que ocupa en la pantalla).
func _tamano_imagen() -> Vector2:
	return Vector2(_vista.size) / _escala_imagen


func _activar_zona() -> void:
	super._activar_zona()
	_ajustar_zona()


## En 3D la zona de entrada cubre toda la imagen: la perspectiva saca las esquinas de cerca fuera del cuadrado 2D.
func _ajustar_zona() -> void:
	if _zona == null or _caja == null:
		return
	_zona.position = _caja.position
	_zona.size = _tamano_imagen()


func _process(delta: float) -> void:
	if _caja != null and is_visible_in_tree():
		Fondo3D.foco = _caja.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _caja.size)
		Fondo3D.foco_cuadro = Engine.get_process_frames()
		Fondo3D.imagen = _reduccion.get_texture()
	super._process(delta)
	if _vista != null and is_inside_tree():
		_cuadrar_caja()
		if _falta_encuadrar():
			_encuadrar()
	_orbitar(delta)
	_mover_camara(delta)
	_sincronizar(delta)


# --- Camara ---------------------------------------------------------------------------------------------------------

## La palanca derecha del mando gira la camara (solo en el tablero que se juega), y el giro pedido llega suave.
func _orbitar(delta: float) -> void:
	if interactivo and _zona != null and _zona.focus_mode == Control.FOCUS_ALL and is_visible_in_tree():
		## La palanca derecha de cualquier mando conectado (Godot no siempre le da el id 0); manda la mas inclinada.
		var palanca: Vector2 = Vector2.ZERO
		for mando: int in Input.get_connected_joypads():
			var esta: Vector2 = Vector2(Input.get_joy_axis(mando, JOY_AXIS_RIGHT_X), Input.get_joy_axis(mando, JOY_AXIS_RIGHT_Y))
			if esta.length() > palanca.length():
				palanca = esta
		if palanca.length() > 0.22:
			palanca *= (palanca.length() - 0.22) / (1.0 - 0.22) / palanca.length()
			_giro_objetivo = clampf((_giro if is_inf(_giro_objetivo) else _giro_objetivo) - palanca.x * 70.0 * delta, -45.0, 45.0)
			_altura_objetivo = clampf((_altura if is_inf(_altura_objetivo) else _altura_objetivo) + palanca.y * 45.0 * delta, 30.0, 82.0)
	if is_inf(_giro_objetivo) and is_inf(_altura_objetivo):
		return
	var paso: float = 1.0 - exp(-delta * 10.0)
	if not is_inf(_giro_objetivo):
		_giro = lerpf(_giro, _giro_objetivo, paso)
		if absf(_giro - _giro_objetivo) < 0.02:
			_giro = _giro_objetivo
			_giro_objetivo = INF
	if not is_inf(_altura_objetivo):
		_altura = lerpf(_altura, _altura_objetivo, paso)
		if absf(_altura - _altura_objetivo) < 0.02:
			_altura = _altura_objetivo
			_altura_objetivo = INF
	_encuadrar()


func _camara_viva() -> bool:
	return bool(Ajustes.leer("camara_3d")) and not bool(Ajustes.leer("sobrio")) and _duracion(1.0) > 0.0


func _pose(objetivo: Vector3, giro_grados: float, altura_grados: float, distancia: float) -> Transform3D:
	var giro_r: float = deg_to_rad(giro_grados)
	var altura_r: float = deg_to_rad(clampf(altura_grados, 20.0, 88.0))
	var rumbo: Vector3 = Vector3(sin(giro_r) * cos(altura_r), sin(altura_r), cos(giro_r) * cos(altura_r))
	return Transform3D(Basis.looking_at(-rumbo, Vector3.UP), objetivo + rumbo * distancia)


## Busca la distancia y el centro para que el tablero entero (con las piezas de la fila del fondo) quepa en la imagen,
## con el giro y la altura que tenga la camara: girandola o acercandola nunca queda una casilla fuera de alcance.
func _encuadrar() -> void:
	if _camara == null or not _camara.is_inside_tree() or _vista.size.x < 8:
		return
	_encuadrado = _vista.size
	var zona: Rect2 = _zona_visible()
	_zona_encuadrada = zona
	var borde: float = 4.0 + MARCO
	var puntos: Array[Vector3] = [Vector3(-borde, 0, -borde), Vector3(borde, 0, -borde), Vector3(-borde, 0, borde),
		Vector3(borde, 0, borde), Vector3(-4, 1.65, -4), Vector3(4, 1.65, -4), Vector3(-4, 0.9, 4), Vector3(4, 0.9, 4)]
	var objetivo: Vector3 = Vector3(0, 0.3, 0)
	var distancia: float = 16.0
	for _vuelta: int in 3:
		var cerca: float = 4.0
		var lejos: float = 80.0
		for _paso: int in 22:
			distancia = (cerca + lejos) * 0.5
			_camara.transform = _pose(objetivo, _giro, _altura, distancia)
			if _cabe(puntos, zona, 0.065):
				lejos = distancia
			else:
				cerca = distancia
		distancia = lejos
		_camara.transform = _pose(objetivo, _giro, _altura, distancia)
		var caja: Rect2 = _caja_de(puntos)
		var desvio: Vector2 = caja.get_center() - zona.get_center()
		var por_unidad: float = float(_vista.size.y) / (2.0 * distancia * tan(deg_to_rad(CAMPO_VISION) * 0.5))
		var base: Basis = _camara.transform.basis
		objetivo += (base.x * desvio.x - base.y * desvio.y) / por_unidad
	_objetivo_base = objetivo
	_dist_base = distancia
	_mover_camara(0.0)


## Si todos los puntos caen dentro de la zona (en pixeles de la vista 3D), con un margen (fraccion de la zona).
func _cabe(puntos: Array[Vector3], zona: Rect2, margen: float) -> bool:
	var caja: Rect2 = _caja_de(puntos)
	var m: Vector2 = zona.size * margen
	return caja.position.x >= zona.position.x + m.x and caja.position.y >= zona.position.y + m.y \
		and caja.end.x <= zona.end.x - m.x and caja.end.y <= zona.end.y - m.y


## La parte de la imagen 3D que de verdad se ve, en pixeles de la vista: la caja lleva un margen alrededor del tablero
## que en una ventana justa puede quedar fuera de la pantalla, y lo que se acerca la camara no puede caer ahi.
func _zona_visible() -> Rect2:
	var entera: Rect2 = Rect2(Vector2.ZERO, Vector2(_vista.size))
	if not _caja.is_inside_tree() or _caja.size.x <= 0.0:
		return entera
	var escala: Vector2 = _caja.get_global_transform().get_scale()
	var global: Rect2 = Rect2(_caja.global_position, _caja.size * escala)
	var visible: Rect2 = global.intersection(get_viewport_rect())
	if visible.size.x < global.size.x * 0.3 or visible.size.y < global.size.y * 0.3:
		return entera
	var a_pixeles: Vector2 = Vector2(_vista.size) / global.size
	return Rect2((visible.position - global.position) * a_pixeles, visible.size * a_pixeles)


func _caja_de(puntos: Array[Vector3]) -> Rect2:
	var caja: Rect2 = Rect2(_camara.unproject_position(puntos[0]), Vector2.ZERO)
	for punto: Vector3 in puntos:
		caja = caja.expand(_camara.unproject_position(punto))
	return caja


func _mover_camara(delta: float) -> void:
	if _camara == null:
		return
	var vivo: bool = _camara_viva()
	if vivo:
		_vaiven += delta
	var giro_g: float = _giro + (sin(_vaiven * 0.21) * 1.4 if vivo else 0.0)
	var altura_g: float = _altura + (sin(_vaiven * 0.17) * 0.7 if vivo else 0.0)
	# El acercamiento de una jugada fuerte nunca deja una casilla fuera de la imagen (ni fuera del alcance del raton):
	# si con todo el efecto el tablero no cabe, se usa la parte del efecto que si cabe.
	var efecto: float = 1.0
	if _zoom_jugada != 1.0 or _foco_jugada != Vector3.ZERO:
		_camara.transform = _pose_con(efecto, giro_g, altura_g)
		var zona: Rect2 = _zona_visible()
		if not _cabe(_esquinas(), zona, 0.06):
			var cabe: float = 0.0
			var no_cabe: float = 1.0
			for _paso: int in 7:
				efecto = (cabe + no_cabe) * 0.5
				_camara.transform = _pose_con(efecto, giro_g, altura_g)
				if _cabe(_esquinas(), zona, 0.06):
					cabe = efecto
				else:
					no_cabe = efecto
			efecto = cabe
	var pose: Transform3D = _pose_con(efecto, giro_g, altura_g)
	pose.origin += _sacudida
	_camara.transform = pose


func _pose_con(efecto: float, giro_g: float, altura_g: float) -> Transform3D:
	return _pose(_objetivo_base + _foco_jugada * efecto, giro_g, altura_g,
		_dist_base * _zoom * lerpf(1.0, _zoom_jugada, efecto))


## Las esquinas de las casillas (lo que tiene que verse siempre para poder tocarlo) y la copa de las piezas de las
## filas de los extremos (un acercamiento no puede cortar la cabeza de un rey del fondo).
func _esquinas() -> Array[Vector3]:
	return [Vector3(-4, 0, -4), Vector3(4, 0, -4), Vector3(-4, 0, 4), Vector3(4, 0, 4), Vector3(-3.5, 1.7, -3.5),
		Vector3(3.5, 1.7, -3.5), Vector3(-3.5, 1.7, 3.5), Vector3(3.5, 1.7, 3.5)]


## La camara se acerca un momento a donde paso algo fuerte (captura, jaque, promocion) y vuelve sola.
func _acercar(punto: Vector3, zoom: float = 0.9, sostener: float = 0.25) -> void:
	if not _camara_viva() or not acercar_en_jugadas:
		return
	if _camara_tween != null and _camara_tween.is_valid():
		_camara_tween.kill()
	_camara_tween = create_tween().set_parallel(true)
	var foco: Vector3 = Vector3(punto.x, 0.0, punto.z) * 0.35
	_camara_tween.tween_property(self, "_foco_jugada", foco, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_camara_tween.tween_property(self, "_zoom_jugada", zoom, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_camara_tween.chain().tween_interval(sostener)
	_camara_tween.chain().tween_property(self, "_foco_jugada", Vector3.ZERO, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_camara_tween.tween_property(self, "_zoom_jugada", 1.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# --- Geometria: cuadricula 2D <-> mundo <-> pantalla -----------------------------------------------------------------

## Punto de la cuadricula de los apoderados (la de Tablero, con la orientacion ya puesta) -> punto sobre el tablero 3D.
func _mundo_de(punto: Vector2) -> Vector3:
	var t: float = lado / 8.0
	return Vector3(punto.x / t - 4.0, 0.0, punto.y / t - 4.0)


func _cuadricula_de(punto: Vector3) -> Vector2:
	var t: float = lado / 8.0
	return Vector2((punto.x + 4.0) * t, (punto.z + 4.0) * t)


## Donde se ve en pantalla (coordenadas de la zona de entrada) el centro de esa casilla.
func pantalla_de_casilla(casilla: int) -> Vector2:
	var mundo: Vector3 = _raiz.global_transform * _mundo_de(_centro(casilla))
	return _camara.unproject_position(mundo) / _escala_imagen


## Donde se ve la cabeza de la pieza de esa casilla (lo que el jugador toca cuando apunta a una pieza).
func pantalla_de_pieza(casilla: int) -> Vector2:
	var malla: MeshInstance3D = malla_en(casilla)
	if malla == null:
		return pantalla_de_casilla(casilla)
	var tipo: int = Posicion.tipo_de(posicion.pieza(casilla)) if posicion.pieza(casilla) != 0 else Posicion.DAMA
	var mundo: Vector3 = _raiz.global_transform * (malla.position + Vector3(0.0, Piezas3D.alto(tipo) * 0.8, 0.0))
	return _camara.unproject_position(mundo) / _escala_imagen


func punto_global_de(casilla: int) -> Vector2:
	return _zona.get_global_transform() * pantalla_de_pieza(casilla)


func casilla_en_global(punto: Vector2) -> int:
	return _casilla_en(cuadricula_de_pantalla(_zona.get_global_transform().affine_inverse() * punto, true))


func casillas_en_pantalla() -> Rect2:
	var a_pantalla: Transform2D = _zona.get_global_transform()
	var escala: float = 1.0 / _escala_imagen
	var caja: Rect2 = Rect2(a_pantalla * (_camara.unproject_position(_raiz.global_transform * Vector3(-4, 0, -4)) * escala), Vector2.ZERO)
	for esquina: Vector3 in [Vector3(4, 0, -4), Vector3(-4, 0, 4), Vector3(4, 0, 4)]:
		caja = caja.expand(a_pantalla * (_camara.unproject_position(_raiz.global_transform * esquina) * escala))
	return caja


## Un punto de la pantalla -> punto de la cuadricula. Con piezas, si el rayo da en una pieza cuenta su casilla (su
## cabeza puede tapar la casilla de detras). Fuera de todo, un punto muy lejos (ninguna casilla).
func cuadricula_de_pantalla(pantalla: Vector2, con_piezas: bool = true, salvo: Node2D = null) -> Vector2:
	var fuera: Vector2 = Vector2(-100000.0, -100000.0)
	if _camara == null or not _camara.is_inside_tree() or _caja.size.x <= 0.0:
		return fuera
	var pixel: Vector2 = pantalla * _escala_imagen
	var inversa: Transform3D = _raiz.global_transform.affine_inverse()
	var origen: Vector3 = inversa * _camara.project_ray_origin(pixel)
	var rumbo: Vector3 = (inversa.basis * _camara.project_ray_normal(pixel)).normalized()
	if con_piezas:
		var tocada: Node2D = _pieza_en_rayo(origen, rumbo, salvo)
		if tocada != null:
			return tocada.position
	if absf(rumbo.y) < 1e-6:
		return fuera
	var distancia: float = -origen.y / rumbo.y
	if distancia < 0.0:
		return fuera
	return _cuadricula_de(origen + rumbo * distancia)


func _pieza_en_rayo(origen: Vector3, rumbo: Vector3, salvo: Node2D) -> Node2D:
	var mejor: float = INF
	var elegida: Node2D = null
	for clave: Variant in _mallas:
		if not is_instance_valid(clave) or clave == salvo:
			continue
		var nodo: Node2D = clave
		var tipo: int = Posicion.tipo_de(int(nodo.get_meta("pieza")))
		var centro: Vector3 = _mundo_de(nodo.position)
		## El cilindro que la envuelve: la peana, o el hocico del caballo si sobresale mas.
		var radio: float = Piezas3D.alcance(tipo) + 0.02
		var malla: MeshInstance3D = _mallas[clave]
		## La pieza puede estar alzada (arrastre, eleccion de promocion): va de su base a su copa.
		var piso: float = malla.position.y if is_instance_valid(malla) else 0.0
		var alto: float = Piezas3D.alto(tipo) + piso
		## Primero el tramo del rayo dentro del cilindro que envuelve la pieza (cuello incluido)...
		var ox: float = origen.x - centro.x
		var oz: float = origen.z - centro.z
		var a: float = rumbo.x * rumbo.x + rumbo.z * rumbo.z
		var b: float = 2.0 * (ox * rumbo.x + oz * rumbo.z)
		var c: float = ox * ox + oz * oz - radio * radio
		var desde: float = 0.0
		var hasta: float = INF
		if a > 1e-8:
			var discriminante: float = b * b - 4.0 * a * c
			if discriminante < 0.0:
				continue
			desde = (-b - sqrt(discriminante)) / (2.0 * a)
			hasta = (-b + sqrt(discriminante)) / (2.0 * a)
		elif c > 0.0:
			continue
		if absf(rumbo.y) > 1e-6:
			var t_piso: float = (piso - origen.y) / rumbo.y
			var t_alto: float = (alto - origen.y) / rumbo.y
			desde = maxf(desde, minf(t_piso, t_alto))
			hasta = minf(hasta, maxf(t_piso, t_alto))
		desde = maxf(desde, 0.0)
		if hasta <= desde or desde >= mejor:
			continue
		## ...y en ese tramo, el primer punto que cae dentro de la forma real de la pieza (mirada desde la propia pieza,
		## con su giro: la cabeza del caballo es plana).
		var golpe: float = -1.0
		var a_la_pieza: Transform3D = malla.transform.affine_inverse() if is_instance_valid(malla) \
			else Transform3D(Basis(), -centro)
		for paso: int in 41:
			var t: float = lerpf(desde, hasta, paso / 40.0)
			if Piezas3D.contiene(tipo, a_la_pieza * (origen + rumbo * t)):
				golpe = t
				break
		if golpe > 0.0 and golpe < mejor:
			mejor = golpe
			elegida = nodo
	return elegida


# --- Piezas ---------------------------------------------------------------------------------------------------------

## El apoderado (invisible, el que mueve Tablero) y su pieza 3D.
func _crear_pieza(p: int, casilla: int) -> Node2D:
	var nodo: Node2D = Node2D.new()
	nodo.set_meta("pieza", p)
	nodo.visible = false
	var imagen: Node2D = Node2D.new()
	imagen.name = "imagen"
	nodo.add_child(imagen)
	var sombra: Node2D = Node2D.new()
	sombra.name = "sombra"
	nodo.add_child(sombra)
	nodo.position = _centro(casilla)
	nodo.z_index = 10
	nodo.set_meta("escala", Vector2.ONE)
	nodo.set_meta("sombra", Vector2.ZERO)
	nodo.set_meta("alto", 0.0)
	## El caballo mira de lado, hacia el centro del tablero (de frente solo se veria la crin o la nariz).
	nodo.set_meta("mira", 1.0 if nodo.position.x < lado * 0.5 else -1.0)
	add_child(nodo)
	var malla: MeshInstance3D = MeshInstance3D.new()
	malla.mesh = Piezas3D.malla(Posicion.tipo_de(p))
	malla.material_override = Piezas3D.material(_clase, Posicion.color_de(p))
	malla.set_instance_shader_parameter("relieve", Piezas3D.relieve(Posicion.tipo_de(p)))
	## Cada pieza con su veta (la misma madera, nunca dos iguales).
	malla.set_instance_shader_parameter("semilla", float((casilla * 37 + p * 11) % 97) / 97.0)
	## Si la pantalla se abre despues de procesar el arbol, el primer dibujo ya debe tener
	## cada pieza en su casilla. De lo contrario las mallas nacen apiladas en el centro.
	_colocar(nodo, malla)
	_raiz.add_child(malla)
	## En una transicion iniciada desde un Tween ya paso la actualizacion de transformaciones.
	malla.force_update_transform()
	_mallas[nodo] = malla
	nodo.tree_exiting.connect(_soltar_malla.bind(nodo))
	return nodo


func _soltar_malla(nodo: Node2D) -> void:
	if not _mallas.has(nodo):
		return
	var malla: MeshInstance3D = _mallas[nodo]
	_mallas.erase(nodo)
	if is_instance_valid(malla):
		malla.queue_free()


func poner(nueva: Posicion, ultima: int = 0) -> void:
	for clave: Variant in _mallas:
		var malla: MeshInstance3D = _mallas[clave]
		if is_instance_valid(malla):
			malla.visible = false
			malla.queue_free()
	_mallas.clear()
	## Como en 2D: los restos de una captura (trozos, humo, destello) son de la posicion anterior y se van con ella.
	## Sin esto, al volver atras en la revision quedaban trozos sobre la pieza que acababa de reaparecer.
	if _efectos3d != null:
		for resto: Node in _efectos3d.get_children():
			## (Los del precalentado se quedan: estan bajo la mesa preparando los sombreadores y se van solos.)
			if not resto.has_meta("precalentado"):
				resto.queue_free()
	super.poner(nueva, ultima)
	_rotular()


## Cuantas piezas 3D hay ahora (para las pruebas y la medida).
func piezas_3d() -> int:
	return _mallas.size()


## La pieza 3D del apoderado de esa casilla (o null).
func malla_en(casilla: int) -> MeshInstance3D:
	var nodo: Variant = _nodos.get(casilla)
	if nodo == null or not _mallas.has(nodo):
		return null
	return _mallas[nodo]


## Hacia donde miran las piezas de un color: las blancas hacia la fila 8.
func _rumbo(color: int) -> float:
	return (PI * 0.5 if color == 0 else -PI * 0.5) + (PI if orientacion == 1 else 0.0)


func _sincronizar(delta: float = 0.0) -> void:
	var elegida: Variant = _nodos.get(_seleccion) if _seleccion >= 0 else null
	var amenazado: Variant = _nodos.get(_casilla_jaque) if _casilla_jaque >= 0 else null
	var usadas: int = 0
	for clave: Variant in _mallas:
		if not is_instance_valid(clave):
			continue
		var nodo: Node2D = clave
		var malla: MeshInstance3D = _mallas[clave]
		## El caballo gira de a poco hacia donde mira (cambia al moverse de lado).
		var objetivo: float = giro_de_pieza(Posicion.tipo_de(int(nodo.get_meta("pieza"))), Posicion.color_de(int(nodo.get_meta("pieza"))),
			orientacion, float(nodo.get_meta("mira", 1.0)))
		var actual: float = float(malla.get_meta("giro", objetivo))
		malla.set_meta("giro", lerp_angle(actual, objetivo, 1.0 - exp(-delta * 9.0)) if delta > 0.0 else objetivo)
		_colocar(nodo, malla)
		var brillo: float = 1.0 if (nodo == elegida or nodo == _arrastrada) else 0.0
		if float(malla.get_meta("brillo", -1.0)) != brillo:
			malla.set_meta("brillo", brillo)
			malla.set_instance_shader_parameter("brillo", brillo)
		## El rey en jaque late en rojo (lento, como un pulso), sin tapar la pieza.
		var jaque: float = (0.55 + 0.45 * sin(_pulso_jaque * 5.0)) if nodo == amenazado else 0.0
		if absf(float(malla.get_meta("jaque", 0.0)) - jaque) > 0.01:
			malla.set_meta("jaque", jaque)
			malla.set_instance_shader_parameter("jaque", jaque)
		usadas = _sombra_de_contacto(nodo, usadas)
	for i: int in range(usadas, _sombras.size()):
		_sombras[i].visible = false


## Hacia donde gira cada pieza sobre si misma. Las piezas miran al rival; el alfil pone su corte hacia la camara y
## el caballo mira de lado ("mira" +1 a la derecha, -1 a la izquierda), un poco vuelto hacia la camara: asi se ve su
## perfil, que es lo que lo distingue. La cruz del rey queda de frente a la camara con cualquier color.
static func giro_de_pieza(tipo: int, color: int, orientacion_tablero: int, mira: float) -> float:
	match tipo:
		Posicion.ALFIL:
			return -PI * 0.5
		Posicion.CABALLO:
			return -0.42 if mira > 0.0 else PI + 0.42
	return (PI * 0.5 if color == 0 else -PI * 0.5) + (PI if orientacion_tablero == 1 else 0.0)


## Copia al 3D lo que Tablero hizo con el apoderado: posicion, alto en el aire, inclinacion hacia donde va, aplaste al
## asentarse, giro de la promocion y, si es el rey vencido, la caida.
func _colocar(nodo: Node2D, malla: MeshInstance3D) -> void:
	var p: int = int(nodo.get_meta("pieza"))
	var alto: float = float(nodo.get_meta("alto", 0.0))
	if nodo.z_index >= 60:
		alto = maxf(alto, 0.35)
	var aplaste: Vector2 = nodo.get_meta("aplaste", Vector2.ONE)
	aplaste = Vector2(maxf(aplaste.x, 0.001), maxf(aplaste.y, 0.001))
	var giro: float = float(malla.get_meta("giro", giro_de_pieza(Posicion.tipo_de(p), Posicion.color_de(p), orientacion,
		float(nodo.get_meta("mira", 1.0))))) + float(nodo.get_meta("giro", 0.0))
	var forma: Transform3D = Transform3D(Basis(Vector3.UP, giro).scaled(Vector3(aplaste.x, aplaste.y, aplaste.x)), Vector3.ZERO)
	var inclinacion: float = float(nodo.get_meta("inclinacion", 0.0))
	if absf(inclinacion) > 0.0001:
		var rumbo: Vector2 = nodo.get_meta("rumbo", Vector2.RIGHT)
		var eje: Vector3 = Vector3(rumbo.y, 0.0, -rumbo.x)
		if eje.length_squared() > 0.0001:
			forma = Transform3D(Basis(eje.normalized(), inclinacion), Vector3.ZERO) * forma
	if nodo.has_meta("caida"):
		var angulo: float = float(nodo.get_meta("caida")) * (PI * 0.5 - 0.1) * float(nodo.get_meta("caida_tope", 1.0))
		var hacia: Vector3 = nodo.get_meta("caida_hacia", Vector3.RIGHT)
		var pivote: Vector3 = hacia * Piezas3D.radio(Posicion.tipo_de(p)) * 0.95
		var eje_caida: Vector3 = Vector3.UP.cross(hacia).normalized()
		forma = Transform3D(Basis(), pivote) * Transform3D(Basis(eje_caida, angulo), Vector3.ZERO) \
			* Transform3D(Basis(), -pivote) * forma
	var donde: Vector3 = _mundo_de(nodo.position) + Vector3(0.0, alto, 0.0)
	malla.transform = Transform3D(forma.basis, forma.origin + donde)


## Una sombra suave bajo cada pieza que va por el aire: crece y se aclara cuanto mas sube (la de la lampara se aleja y
## se desdibuja; esta dice donde va a caer). Devuelve cuantas sombras se han usado.
func _sombra_de_contacto(nodo: Node2D, usadas: int) -> int:
	var alto: float = float(nodo.get_meta("alto", 0.0))
	if alto < 0.03 or _raiz == null:
		return usadas
	if usadas >= _sombras.size():
		var sombra: Decal = Decal.new()
		sombra.texture_albedo = _textura_sombra()
		sombra.modulate = Color(0, 0, 0, 1)
		sombra.upper_fade = 0.3
		sombra.lower_fade = 0.3
		sombra.cull_mask = 1
		_raiz.add_child(sombra)
		_sombras.append(sombra)
	var decal: Decal = _sombras[usadas]
	var tipo: int = Posicion.tipo_de(int(nodo.get_meta("pieza")))
	var ancho: float = Piezas3D.radio(tipo) * 2.2 * (1.0 + alto * 0.55)
	decal.size = Vector3(ancho, 0.6, ancho)
	decal.position = _mundo_de(nodo.position) + Vector3(0.0, 0.1, 0.0)
	decal.albedo_mix = clampf(0.6 - alto * 0.22, 0.18, 0.6)
	decal.visible = true
	return usadas + 1


static func _textura_sombra() -> GradientTexture2D:
	if _sombra_suave == null:
		var degradado: Gradient = Gradient.new()
		degradado.set_color(0, Color(0, 0, 0, 0.85))
		degradado.add_point(0.45, Color(0, 0, 0, 0.45))
		degradado.set_color(degradado.get_point_count() - 1, Color(0, 0, 0, 0))
		_sombra_suave = GradientTexture2D.new()
		_sombra_suave.gradient = degradado
		_sombra_suave.fill = GradientTexture2D.FILL_RADIAL
		_sombra_suave.fill_from = Vector2(0.5, 0.5)
		_sombra_suave.fill_to = Vector2(1.0, 0.5)
		_sombra_suave.width = 64
		_sombra_suave.height = 64
	return _sombra_suave


## Los rotulos del borde siguen la orientacion; con el ajuste de coordenadas apagado no se ven.
func _rotular() -> void:
	if _rotulos.is_empty():
		return
	var ver: bool = bool(Ajustes.leer("coordenadas"))
	for i: int in 8:
		var columna: int = i if orientacion == 0 else 7 - i
		var fila: int = 7 - i if orientacion == 0 else i
		_rotulos[i].text = char(97 + columna)
		_rotulos[8 + i].text = char(49 + fila)
		_rotulos[i].visible = ver
		_rotulos[8 + i].visible = ver


func girar(nueva: int) -> void:
	if nueva == orientacion:
		return
	orientacion = nueva
	for casilla: Variant in _nodos:
		(_nodos[casilla] as Node2D).position = _centro(int(casilla))
	_rotular()
	queue_redraw()
	var duracion: float = _duracion(0.6)
	if duracion <= 0.0 or _raiz == null:
		return
	# Las piezas ya estan en su sitio girado: el tablero entero empieza media vuelta atras y gira hasta su lugar.
	_raiz.rotation.y = PI
	var giro: Tween = create_tween()
	giro.tween_property(_raiz, "rotation:y", 0.0, duracion).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


# --- Animar ---------------------------------------------------------------------------------------------------------

func animar(j: int) -> void:
	var hacia: int = Posicion.hacia_de(j)
	var captura: bool = (posicion.pieza(hacia) != 0 and not Posicion.es_enroque(j)) or Posicion.marca_de(j) == Posicion.AL_PASO
	var despues: Posicion = posicion.copia()
	despues.hacer(j)
	var jaque: bool = despues.en_jaque(despues.turno)
	if captura or jaque or Posicion.promocion_de(j) != 0:
		_acercar(_mundo_de(_centro(_hacia_visible(j))), 0.88 if captura else 0.92)
	await super.animar(j)


func _romper(nodo: Node2D) -> void:
	var p: int = int(nodo.get_meta("pieza"))
	var malla: MeshInstance3D = _mallas.get(nodo)
	_mallas.erase(nodo)
	var donde: Vector3 = malla.position if malla != null else _mundo_de(nodo.position)
	if malla != null:
		malla.queue_free()
	nodo.queue_free()
	if bool(Ajustes.leer("sobrio")) or _duracion(1.0) <= 0.0:
		return
	_quebrar(p, Vector3(donde.x, 0.0, donde.z))


## La pieza capturada se parte en trozos con fisica (rebotan en el tablero y se apagan) y suelta su alma: una
## voluta palida que sube, con algo de humo y un destello frio. Cuantos trozos y particulas, segun la calidad.
## «quieto»: solo para preparar los sombreadores (bajo la mesa, sin fisica ni vuelo).
func _quebrar(p: int, donde: Vector3, quieto: bool = false) -> void:
	var nivel: int = Calidad3D.nivel()
	var tipo: int = Posicion.tipo_de(p)
	var alto: float = Piezas3D.alto(tipo)
	var radio: float = Piezas3D.radio(tipo)
	var pintura: Material = Piezas3D.material(_clase, Posicion.color_de(p))
	var grupo: Node3D = Node3D.new()
	grupo.name = "quiebre"
	_efectos3d.add_child(grupo)
	var desvanecer: Tween = create_tween().set_parallel(true)
	## Los trozos salen sobre todo hacia donde iba la pieza que golpea (el golpe los empuja).
	var empuje: Vector3 = Vector3(_rumbo_golpe.x, 0.0, _rumbo_golpe.y)
	if _rebote == null:
		_rebote = PhysicsMaterial.new()
		_rebote.bounce = 0.25
		_rebote.friction = 0.9
	for i: int in Calidad3D.FRAGMENTOS[nivel]:
		var trozo: RigidBody3D = RigidBody3D.new()
		trozo.collision_layer = CAPA_TROZOS
		trozo.collision_mask = CAPA_MUNDO
		trozo.mass = 0.05
		trozo.gravity_scale = 1.6
		trozo.physics_material_override = _rebote
		trozo.angular_damp = 1.5
		## Astillas: cunas y lajas de tamanos distintos (unas pocas grandes y muchas chicas), no cubos iguales.
		var grande: bool = i % 5 == 0
		var medida: Vector3 = Vector3(_azar.randf_range(0.05, 0.11), _azar.randf_range(0.06, 0.16), _azar.randf_range(0.03, 0.08)) \
			* (0.8 + alto * 0.2) * (1.45 if grande else 1.0)
		var choque: CollisionShape3D = CollisionShape3D.new()
		var caja_choque: BoxShape3D = BoxShape3D.new()
		caja_choque.size = medida
		choque.shape = caja_choque
		trozo.add_child(choque)
		var vista: MeshInstance3D = MeshInstance3D.new()
		if _caja_trozo == null:
			_caja_trozo = BoxMesh.new()
			_cuna_trozo = PrismMesh.new()
			_cuna_trozo.left_to_right = 0.3
		vista.mesh = _cuna_trozo if i % 3 != 0 else _caja_trozo
		vista.scale = medida
		vista.material_override = pintura
		vista.set_instance_shader_parameter("fieltro", 0.0)
		trozo.add_child(vista)
		var angulo: float = _azar.randf() * TAU
		var hacia_fuera: Vector3 = Vector3(cos(angulo), 0.0, sin(angulo))
		trozo.position = donde + hacia_fuera * _azar.randf() * radio * 0.7 + Vector3(0.0, 0.05 + _azar.randf() * alto * 0.9, 0.0)
		trozo.rotation = Vector3(_azar.randf() * TAU, _azar.randf() * TAU, _azar.randf() * TAU)
		trozo.linear_velocity = (hacia_fuera * _azar.randf_range(0.8, 2.2) + empuje * _azar.randf_range(0.6, 1.8)) \
			+ Vector3(0.0, _azar.randf_range(1.4, 3.0), 0.0)
		trozo.angular_velocity = Vector3(_azar.randf_range(-12, 12), _azar.randf_range(-12, 12), _azar.randf_range(-12, 12))
		if quieto:
			## El suelo fisico es un plano sin fin a ras del tablero: un trozo que naciera debajo saldria disparado hacia
			## arriba y asomaria sobre el centro del tablero.
			trozo.freeze = true
			trozo.collision_layer = 0
			trozo.collision_mask = 0
		grupo.add_child(trozo)
		desvanecer.tween_property(vista, "scale", medida * 0.01, 0.45).set_delay(0.75 + _azar.randf() * 0.35) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var cuanto: float = Calidad3D.PARTICULAS[nivel]
	if cuanto > 0.0:
		var alma: GPUParticles3D = _particulas("alma", int(40 * cuanto), 1.5, Color(0.85, 0.93, 1.0, 0.9), Color(0.5, 0.65, 1.0, 0.0),
			0.22, 0.9, 0.6, true)
		alma.position = donde + Vector3(0.0, alto * 0.5, 0.0)
		grupo.add_child(alma)
		alma.emitting = true
		var humo: GPUParticles3D = _particulas("humo", int(14 * cuanto), 1.2, Color(0.16, 0.13, 0.12, 0.55), Color(0.1, 0.09, 0.09, 0.0),
			0.5, 0.45, 0.15, false)
		humo.position = donde + Vector3(0.0, 0.25, 0.0)
		grupo.add_child(humo)
		humo.emitting = true
		var destello: OmniLight3D = OmniLight3D.new()
		destello.light_color = Color(0.7, 0.85, 1.0)
		destello.light_energy = 3.0
		destello.omni_range = 3.2
		destello.position = donde + Vector3(0.0, 0.7, 0.0)
		grupo.add_child(destello)
		desvanecer.tween_property(destello, "light_energy", 0.0, 0.5)
	_fijar(grupo)
	_borrar_en(grupo, 2.2)


## Lo que se crea desde un Tween o una llamada diferida ya se perdio la actualizacion de transformaciones de este
## cuadro: sin esto los trozos y las particulas se dibujaban un cuadro en el centro del tablero (un bloque y un punto
## blanco al abrir la revision 3D, por el precalentado).
static func _fijar(raiz: Node3D) -> void:
	raiz.force_update_transform()
	for hijo: Node in raiz.find_children("*", "Node3D", true, false):
		(hijo as Node3D).force_update_transform()


## Un chorro de particulas de una sola vez: subida, tamano del sprite y si suma luz (alma) o la tapa (humo).
func _particulas(clase: String, cantidad: int, vida: float, color_inicio: Color, color_fin: Color, tamano: float, subida: float,
		empuje: float, suma_luz: bool) -> GPUParticles3D:
	var chorro: GPUParticles3D = GPUParticles3D.new()
	chorro.amount = maxi(1, cantidad)
	chorro.lifetime = vida
	chorro.one_shot = true
	chorro.explosiveness = 0.7
	chorro.emitting = false
	chorro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _procesos.has(clase):
		chorro.process_material = _procesos[clase]
		chorro.draw_pass_1 = _cuadros[clase]
		return chorro
	var proceso: ParticleProcessMaterial = ParticleProcessMaterial.new()
	proceso.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proceso.emission_sphere_radius = 0.2
	proceso.direction = Vector3.UP
	proceso.spread = 35.0
	proceso.initial_velocity_min = subida * 0.5
	proceso.initial_velocity_max = subida
	proceso.gravity = Vector3(0.0, empuje, 0.0)
	proceso.damping_min = 0.4
	proceso.damping_max = 0.9
	proceso.scale_min = 0.6
	proceso.scale_max = 1.3
	var curva: Curve = Curve.new()
	curva.add_point(Vector2(0.0, 0.35))
	curva.add_point(Vector2(0.3, 1.0))
	curva.add_point(Vector2(1.0, 0.0))
	var escala: CurveTexture = CurveTexture.new()
	escala.curve = curva
	proceso.scale_curve = escala
	var degradado: Gradient = Gradient.new()
	degradado.set_color(0, color_inicio)
	degradado.set_color(1, color_fin)
	var rampa: GradientTexture1D = GradientTexture1D.new()
	rampa.gradient = degradado
	proceso.color_ramp = rampa
	chorro.process_material = proceso
	var cuadro: QuadMesh = QuadMesh.new()
	cuadro.size = Vector2(tamano, tamano)
	var pintura: StandardMaterial3D = StandardMaterial3D.new()
	pintura.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pintura.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pintura.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if suma_luz else BaseMaterial3D.BLEND_MODE_MIX
	pintura.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pintura.vertex_color_use_as_albedo = true
	pintura.albedo_texture = _textura_suave()
	pintura.disable_receive_shadows = true
	cuadro.material = pintura
	chorro.draw_pass_1 = cuadro
	_procesos[clase] = proceso
	_cuadros[clase] = cuadro
	return chorro


static func _textura_suave() -> GradientTexture2D:
	if _suave == null:
		var degradado: Gradient = Gradient.new()
		degradado.set_color(0, Color(1, 1, 1, 1))
		degradado.set_color(1, Color(1, 1, 1, 0))
		_suave = GradientTexture2D.new()
		_suave.gradient = degradado
		_suave.fill = GradientTexture2D.FILL_RADIAL
		_suave.fill_from = Vector2(0.5, 0.5)
		_suave.fill_to = Vector2(1.0, 0.5)
		_suave.width = 64
		_suave.height = 64
	return _suave


func _borrar_en(nodo: Node, segundos: float) -> void:
	await _esperar(segundos)
	if is_instance_valid(nodo):
		nodo.queue_free()


## Promocion: chispas doradas que suben de la casilla.
## «bajo»: cuanto se hunde (el precalentado lo pone bajo la mesa desde que nace, no despues).
func _destello(centro: Vector2, bajo: float = 0.0) -> void:
	if bool(Ajustes.leer("sobrio")) or _duracion(1.0) <= 0.0:
		return
	var cuanto: float = maxf(0.5, Calidad3D.PARTICULAS[Calidad3D.nivel()])
	var chispas: GPUParticles3D = _particulas("chispas", int(36 * cuanto), 0.9, Color(Estilo.ORO.lightened(0.4), 1.0),
		Color(Estilo.ORO, 0.0), 0.12, 2.2, -1.5, true)
	chispas.position = _mundo_de(centro) + Vector3(0.0, 0.4 - bajo, 0.0)
	_efectos3d.add_child(chispas)
	_fijar(chispas)
	chispas.emitting = true
	_borrar_en(chispas, 1.4)
	## Un fogonazo dorado que ilumina el tablero alrededor mientras la pieza nueva aparece.
	var fogonazo: OmniLight3D = OmniLight3D.new()
	fogonazo.light_color = Estilo.ORO.lightened(0.35)
	fogonazo.light_energy = 0.0
	fogonazo.omni_range = 3.0
	fogonazo.shadow_enabled = false
	fogonazo.position = _mundo_de(centro) + Vector3(0.0, 0.9 - bajo, 0.0)
	_efectos3d.add_child(fogonazo)
	_fijar(fogonazo)
	var luz: Tween = create_tween()
	luz.tween_property(fogonazo, "light_energy", 4.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	luz.tween_property(fogonazo, "light_energy", 0.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	luz.tween_callback(fogonazo.queue_free)


func _temblar(fuerza: float) -> void:
	if not _camara_viva() or _duracion(1.0) <= 0.0:
		return
	var a: float = 0.035 * fuerza
	var sacudida: Tween = create_tween()
	for i: int in 4:
		var punto: Vector3 = Vector3(_azar.randf_range(-a, a), _azar.randf_range(-a, a) * 0.6, _azar.randf_range(-a, a))
		sacudida.tween_property(self, "_sacudida", punto * (1.0 - i * 0.22), 0.03)
	sacudida.tween_property(self, "_sacudida", Vector3.ZERO, 0.05)


## El rey vencido cae sobre el tablero, hacia una casilla libre (de lado si se puede: asi se ve caer), sin atravesar a
## nadie: si no hay sitio para tumbarse del todo, se queda recostado. En el mate, camara lenta y la camara se le acerca.
func caer_rey(color: int, camara_lenta: bool) -> void:
	var nodo: Node2D = _nodos.get(posicion.reyes[color])
	if nodo == null:
		return
	_casilla_jaque = -1
	queue_redraw()
	_cayendo = true
	# En 3D la camara lenta es parte de lo que hace la camara: con «La camara acompana» apagado tampoco hay.
	var lento: bool = camara_lenta and _camara_viva()
	if lento:
		Engine.time_scale = 0.3
		_acercar(_mundo_de(nodo.position), 0.84, 1.2)
	var caida_elegida: Array = _hacia_donde_caer(posicion.reyes[color])
	nodo.set_meta("caida_hacia", caida_elegida[0])
	nodo.set_meta("caida_tope", caida_elegida[1])
	if _duracion(1.0) <= 0.0:
		nodo.set_meta("caida", 1.0)
	else:
		nodo.set_meta("caida", 0.0)
		var ref: WeakRef = weakref(nodo)
		var caida: Tween = create_tween()
		caida.tween_method(func(valor: float) -> void:
			var rey: Node2D = ref.get_ref() as Node2D
			if rey != null:
				rey.set_meta("caida", Tablero.caida_en(valor)), 0.0, 1.0, 0.7)
		await caida.finished
		if ref.get_ref() != null and float(nodo.get_meta("caida_tope", 1.0)) >= 0.99:
			_sonar("mover", Posicion.REY)
	await _recuperar_tiempo()
	_cayendo = false


## Hacia donde cae el rey de esa casilla: [rumbo en el mundo, cuanto se tumba (1 del todo)]. Mira las ocho vecinas y la
## de mas alla (el rey mide casi dos casillas tumbado); prefiere caer de lado, despues hacia la camara.
func _hacia_donde_caer(casilla: int) -> Array:
	var t: float = lado / 8.0
	var centro: Vector2 = _centro(casilla)
	## De lado se ve mejor; hacia la camara, lo ultimo (se veria sobre todo la base con su fieltro).
	## (La camara siempre mira desde abajo de la imagen 2D, este girado o no el tablero.)
	var lejos: int = -1
	var preferencia: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, lejos), Vector2i(-1, lejos),
		Vector2i(0, lejos), Vector2i(1, -lejos), Vector2i(-1, -lejos), Vector2i(0, -lejos)]
	var mejor: Array = [Vector3.RIGHT, 0.25]
	for paso: Vector2i in preferencia:
		var una: int = _casilla_en(centro + Vector2(paso) * t)
		if una < 0 or posicion.pieza(una) != 0:
			continue
		var rumbo: Vector3 = Vector3(paso.x, 0.0, paso.y).normalized()
		var dos: int = _casilla_en(centro + Vector2(paso) * t * 2.0)
		if dos >= 0 and posicion.pieza(dos) == 0:
			return [rumbo, 1.0]
		if float(mejor[1]) < 0.66:
			mejor = [rumbo, 0.66]
	return mejor


## Las primeras veces que se dibuja algo (trozos, particulas, destello) Godot prepara sus sombreadores y eso da un
## tiron. Se hace una vez al abrir, bajo la mesa, donde no se ve.
func _precalentar() -> void:
	if not is_inside_tree() or _efectos3d == null:
		return
	## Todo nace ya bajo la mesa. Antes las chispas nacian en el centro y se bajaban despues: el primer chorro salia
	## desde el centro y en la grabacion de la revision 3D se veian un bloque y un punto blanco sobre el tablero.
	_quebrar(Posicion.PEON, Vector3(0.0, -6.0, 0.0), true)
	_destello(Vector2(lado * 0.5, lado * 0.5), 6.0)
	for chorro: Node in _efectos3d.get_children():
		chorro.set_meta("precalentado", true)


# --- Lo que se marca en las casillas (en vez de dibujarlo en 2D) ----------------------------------------------------

func _celda(casilla: int) -> Vector2i:
	var t: float = lado / 8.0
	var punto: Vector2 = _centro(casilla) / t
	return Vector2i(clampi(int(punto.x), 0, 7), clampi(int(punto.y), 0, 7))


## Tablero pide redibujar cada vez que cambia algo que se marca: aqui eso rellena la capa de marcas 3D.
func _draw() -> void:
	actualizar_marcas()


func actualizar_marcas() -> void:
	if _img_relleno == null:
		return
	_img_relleno.fill(Color(0, 0, 0, 0))
	_img_anillo.fill(Color(0, 0, 0, 0))
	_img_forma.fill(Color(0, 0, 0, 0))
	if not _promocion.is_empty():
		_img_relleno.fill(Color(0, 0, 0, 0.5))
		for casilla: int in _casillas_promocion():
			_img_relleno.set_pixelv(_celda(casilla), Color(Estilo.PANEL_CLARO, 0.85))
	if _ultima != 0:
		for casilla: int in [Posicion.desde_de(_ultima), _hacia_visible(_ultima)]:
			_img_relleno.set_pixelv(_celda(casilla), Color(Estilo.ORO, 0.34))
	if _seleccion >= 0:
		_img_relleno.set_pixelv(_celda(_seleccion), Color(Estilo.VERDE, 0.45))
	if _casilla_jaque >= 0:
		_forma(_casilla_jaque, 3)
	for casilla: Variant in marcas:
		_img_anillo.set_pixelv(_celda(int(casilla)), marcas[casilla])
	if solo_tipo > 0 and _puede_mover() and _seleccion < 0:
		for casilla: int in 64:
			var pieza_aqui: int = posicion.pieza(casilla)
			if pieza_aqui != 0 and Posicion.color_de(pieza_aqui) == posicion.turno and Posicion.tipo_de(pieza_aqui) == solo_tipo:
				_img_anillo.set_pixelv(_celda(casilla), Color(Estilo.ORO, 0.85))
	if _cursor >= 0 and con_teclas and _zona != null and _zona.has_focus():
		var celda: Vector2i = _celda(_cursor)
		var antes: Color = _img_relleno.get_pixelv(celda)
		_img_relleno.set_pixelv(celda, antes.blend(Color(Estilo.ORO, 0.2)))
		_forma(_cursor, 2)
	if bool(Ajustes.leer("destinos")):
		for casilla: Variant in _destinos:
			_forma(int(casilla), 1 if posicion.pieza(int(casilla)) != 0 else 0)
	_tex_relleno.update(_img_relleno)
	_tex_anillo.update(_img_anillo)
	_tex_forma.update(_img_forma)


## Enciende un canal de la textura de formas: 0 punto de destino, 1 aro de captura, 2 marco del cursor, 3 jaque.
func _forma(casilla: int, canal: int) -> void:
	var celda: Vector2i = _celda(casilla)
	var actual: Color = _img_forma.get_pixelv(celda)
	actual[canal] = 1.0
	_img_forma.set_pixelv(celda, actual)


## Lo que se ve en una casilla de la capa de marcas (para las pruebas): [relleno, anillo, formas].
func marcas_de(casilla: int) -> Array[Color]:
	var celda: Vector2i = _celda(casilla)
	return [_img_relleno.get_pixelv(celda), _img_anillo.get_pixelv(celda), _img_forma.get_pixelv(celda)]


# --- Entrada --------------------------------------------------------------------------------------------------------

## El raton llega en coordenadas de pantalla: se traduce a la cuadricula y sigue por el camino de siempre (Tablero).
## La rueda acerca y aleja; con la rueda apretada se gira la camara (doble clic con ella la deja como estaba).
func _al_entrar(evento: InputEvent) -> void:
	if evento is InputEventMouseButton:
		var boton: InputEventMouseButton = evento
		if boton.button_index == MOUSE_BUTTON_MIDDLE:
			_orbitando = boton.pressed
			if boton.pressed and boton.double_click:
				_giro_objetivo = 0.0
				_altura_objetivo = INCLINACION
				_zoom = 1.0
			_zona.accept_event()
			return
		if boton.button_index == MOUSE_BUTTON_WHEEL_UP or boton.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if boton.pressed:
				# Acercar llega hasta donde todo el tablero sigue a la vista (1); alejar, un poco mas.
				_zoom = clampf(_zoom * (0.94 if boton.button_index == MOUSE_BUTTON_WHEEL_UP else 1.06), 1.0, 1.3)
			_zona.accept_event()
			return
		var copia: InputEventMouseButton = boton.duplicate()
		if boton.button_index == MOUSE_BUTTON_LEFT and boton.pressed:
			copia.position = cuadricula_de_pantalla(boton.position, true)
			_apretado_en = boton.position
			_apretado_cuadricula = copia.position
		elif boton.button_index == MOUSE_BUTTON_LEFT and boton.position.distance_to(_apretado_en) < 6.0:
			copia.position = _apretado_cuadricula
		else:
			copia.position = cuadricula_de_pantalla(boton.position, true, _arrastrada)
		super._al_entrar(copia)
	elif evento is InputEventMouseMotion:
		var movimiento: InputEventMouseMotion = evento
		if _orbitando and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
			_giro_objetivo = clampf((_giro if is_inf(_giro_objetivo) else _giro_objetivo) - movimiento.relative.x * 0.25, -45.0, 45.0)
			_altura_objetivo = clampf((_altura if is_inf(_altura_objetivo) else _altura_objetivo) + movimiento.relative.y * 0.2, 30.0, 82.0)
			_zona.accept_event()
			return
		_orbitando = false
		var arrastre: InputEventMouseMotion = movimiento.duplicate()
		arrastre.position = cuadricula_de_pantalla(movimiento.position, false)
		super._al_entrar(arrastre)
	else:
		super._al_entrar(evento)
