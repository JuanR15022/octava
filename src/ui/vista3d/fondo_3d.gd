class_name Fondo3D
extends Node3D
## Lo que rodea al tablero 3D (ajuste "fondo_3d"): antes el tablero flotaba en negro. Ahora esta sobre una mesa, en un
## cuarto que se adivina:
## - "estudio": mesa de nogal, la luz y los reflejos de un cuarto con chimenea, unos libros y una taza al fondo.
## - "sala": losas de piedra, la penumbra de una bodega de castillo y velas encendidas que tiemblan.
## - "ninguno": el negro de siempre.
## Todo queda detras y a los lados del tablero, quieto, en penumbra y desenfocado: acompana, no distrae. Nada de aqui
## mira la partida (ni la evaluacion ni el reloj): es decorado.
## La mesa (texturas) y el cuarto (HDRI) son recursos CC0 de Poly Haven: arte/fondos/LICENCIAS.md.

const AMBIENTES: Array[String] = ["estudio", "sala", "ninguno"]
const RUTA: String = "res://arte/fondos/%s_%s"
## Lo que cambia de un ambiente a otro. "tinte" oscurece la mesa (la lampara es la que manda); "telon" y "telon_luz"
## son los tonos del fondo 2D del programa alrededor de la imagen 3D (la mesa sigue, borrosa).
const DATOS: Dictionary = {
	"estudio": {"tinte": Color(0.5, 0.46, 0.44), "repetir": 9.0, "barniz": 0.35, "cielo": 1.3, "luz_cuarto": 0.6, "giro": 200.0,
		"relleno": Color(0.8, 0.74, 0.72), "del_cielo": 0.5,
		"telon": Color(0.1, 0.05, 0.03), "telon_luz": Color(0.22, 0.1, 0.05), "telon_mesa": 0.6},
	"sala": {"tinte": Color(0.55, 0.55, 0.57), "repetir": 7.0, "barniz": 0.0, "cielo": 1.6, "luz_cuarto": 1.1, "giro": 90.0,
		"relleno": Color(0.5, 0.58, 0.8), "del_cielo": 0.3,
		"telon": Color(0.06, 0.055, 0.05), "telon_luz": Color(0.135, 0.1, 0.082), "telon_mesa": 0.65},
}
## El negro de siempre (los valores con que Tablero3D crea su entorno).
const NEGRO_FONDO: Color = Color(0.02, 0.015, 0.012)
const NEGRO_LUZ: Color = Color(0.6, 0.47, 0.38)
const NEGRO_ENERGIA: float = 0.2
const NEGRO_MESA: Color = Color(0.07, 0.045, 0.032)
const LUZ_VELA: Color = Color(1.0, 0.62, 0.28)

static var _cielos: Dictionary = {}
static var _mesas: Dictionary = {}
static var _mesa_negra: StandardMaterial3D
static var _mallas: Dictionary = {}
static var _mota: QuadMesh
static var _proceso_motas: ParticleProcessMaterial

## Donde esta en la ventana (en pixeles) la ultima imagen 3D que se dibujo, y en que cuadro: con eso el fondo del
## programa centra su luz en el tablero. Lo anota Tablero3D; lo lee Principal.
static var foco: Rect2 = Rect2()
static var foco_cuadro: int = -1
## La imagen 3D de ese tablero: el fondo del programa prolonga su borde (ver fondo.gdshader). La anota Tablero3D.
static var imagen: Texture2D = null

var _puesto: String = ""
## [luz, llama, energia de base, desfase] de cada vela.
var _velas: Array = []
var _reloj: float = 0.0


## El ambiente elegido en Ajustes (uno que no existe es el primero).
static func elegido() -> String:
	var cual: String = str(Ajustes.leer("fondo_3d"))
	return cual if cual in AMBIENTES else AMBIENTES[0]


## Con que se pinta el fondo 2D del programa cuando el tablero es 3D y hay ambiente: {"fondo", "luz", "mesa" (textura),
## "mezcla"}. Vacio si no toca (vista 2D o sin fondo): entonces el programa usa su penumbra de siempre.
static func telon() -> Dictionary:
	var cual: String = elegido()
	if not bool(Ajustes.leer("vista_3d")) or not DATOS.has(cual):
		return {}
	var datos: Dictionary = DATOS[cual]
	return {"fondo": datos["telon"], "luz": datos["telon_luz"], "mesa": load(RUTA % [cual, "mesa_color.jpg"]), "mezcla": datos["telon_mesa"]}


## Le dice al sombreador del fondo 2D donde esta la imagen 3D (en la pantalla de ese tamano) para centrar ahi su luz.
static func enfocar(pintura: ShaderMaterial, imagen: Rect2, pantalla: Vector2) -> void:
	if imagen.size.y < 8.0 or pantalla.x < 1.0 or pantalla.y < 1.0:
		return
	pintura.set_shader_parameter("centro", imagen.get_center() / pantalla)
	pintura.set_shader_parameter("radio", imagen.size.y * 0.5 / pantalla.y)
	pintura.set_shader_parameter("caja", Vector4(imagen.position.x / pantalla.x, imagen.position.y / pantalla.y,
		imagen.size.x / pantalla.x, imagen.size.y / pantalla.y))


## Le da al sombreador del fondo 2D la imagen 3D cuyo borde prolonga; null la quita (sin tablero 3D a la vista).
static func prolongar(pintura: ShaderMaterial, textura: Texture2D) -> void:
	pintura.set_shader_parameter("imagen", textura)
	pintura.set_shader_parameter("con_imagen", 1.0 if textura != null else 0.0)


## Pone el ambiente elegido: el cielo del cuarto en el entorno, la madera o la piedra en la mesa y sus objetos. Se puede
## llamar cuantas veces haga falta: solo rehace algo si cambio el ambiente, la calidad o el modo sobrio.
func aplicar(entorno: Environment, mesa: MeshInstance3D, nivel: int) -> void:
	var cual: String = elegido()
	var vivo: bool = Polvo.hace_falta()
	var clave: String = "%s_%d_%s" % [cual, nivel, vivo]
	if clave == _puesto:
		return
	_puesto = clave
	for hijo: Node in get_children():
		remove_child(hijo)
		hijo.queue_free()
	_velas.clear()
	if not DATOS.has(cual):
		entorno.background_mode = Environment.BG_COLOR
		entorno.background_color = NEGRO_FONDO
		entorno.sky = null
		entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		entorno.ambient_light_color = NEGRO_LUZ
		entorno.ambient_light_energy = NEGRO_ENERGIA
		entorno.reflected_light_source = Environment.REFLECTION_SOURCE_BG
		if _mesa_negra == null:
			_mesa_negra = StandardMaterial3D.new()
			_mesa_negra.albedo_color = NEGRO_MESA
			_mesa_negra.roughness = 0.75
		mesa.material_override = _mesa_negra
		return
	var datos: Dictionary = DATOS[cual]
	entorno.background_mode = Environment.BG_SKY
	entorno.sky = _cielo(cual)
	entorno.sky_rotation = Vector3(0.0, deg_to_rad(float(datos["giro"])), 0.0)
	entorno.background_energy_multiplier = float(datos["cielo"])
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	## Parte de la luz del cuarto viene de su cielo y parte es un tono fijo ("relleno"): frio en la sala de piedra,
	## para que la piedra sea gris y no del color de la lampara.
	entorno.ambient_light_color = datos["relleno"]
	entorno.ambient_light_sky_contribution = float(datos["del_cielo"])
	entorno.ambient_light_energy = float(datos["luz_cuarto"])
	entorno.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	mesa.material_override = _mesa(cual)
	if cual == "estudio":
		_poner_estudio()
	else:
		_poner_sala(vivo)
	## Polvo en la luz de la lampara: muy poco y muy lento. No en calidad baja ni en modo sobrio.
	if nivel >= 1 and vivo:
		add_child(_motas(40 if nivel == 1 else 70))
	set_process(vivo and not _velas.is_empty())


## Cuantas velas hay encendidas y cuantos objetos tiene el ambiente (para las pruebas).
func velas() -> int:
	return _velas.size()


func objetos() -> int:
	return get_child_count()


func _process(delta: float) -> void:
	## Las llamas tiemblan: dos vaivenes que nunca coinciden, distintos en cada vela.
	_reloj += delta
	for vela: Array in _velas:
		var luz: OmniLight3D = vela[0]
		var llama: MeshInstance3D = vela[1]
		var fase: float = float(vela[3])
		var temblor: float = 0.86 + 0.09 * sin(_reloj * 7.3 + fase) + 0.05 * sin(_reloj * 17.1 + fase * 2.7)
		luz.light_energy = float(vela[2]) * temblor
		llama.scale = Vector3(1.0, 0.92 + 0.16 * temblor, 1.0)


## Arma el cielo y la mesa de un ambiente sin ponerlos (Precarga3D: asi el primer tablero 3D no lo hace en su cuadro).
static func preparar(cual: String) -> void:
	if DATOS.has(cual):
		_cielo(cual)
		_mesa(cual)


static func _cielo(cual: String) -> Sky:
	if not _cielos.has(cual):
		var panorama: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
		panorama.panorama = load(RUTA % [cual, "cielo.exr"])
		panorama.filter = true
		var cielo: Sky = Sky.new()
		cielo.sky_material = panorama
		## Borroso de origen: no hace falta mas resolucion para sus reflejos.
		cielo.radiance_size = Sky.RADIANCE_SIZE_64
		cielo.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		_cielos[cual] = cielo
	return _cielos[cual]


static func _mesa(cual: String) -> StandardMaterial3D:
	if not _mesas.has(cual):
		var datos: Dictionary = DATOS[cual]
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_texture = load(RUTA % [cual, "mesa_color.jpg"])
		material.albedo_color = datos["tinte"]
		material.normal_enabled = true
		material.normal_texture = load(RUTA % [cual, "mesa_relieve.jpg"])
		material.roughness_texture = load(RUTA % [cual, "mesa_rugosidad.jpg"])
		material.roughness = 1.0
		material.uv1_scale = Vector3.ONE * float(datos["repetir"])
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if float(datos["barniz"]) > 0.0:
			material.clearcoat_enabled = true
			material.clearcoat = float(datos["barniz"])
			material.clearcoat_roughness = 0.4
		_mesas[cual] = material
	return _mesas[cual]


static func _liso(color: Color, rugosidad: float, metal: float = 0.0, barniz: float = 0.0) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rugosidad
	material.metallic = metal
	if barniz > 0.0:
		material.clearcoat_enabled = true
		material.clearcoat = barniz
	return material


## Una malla torneada (perfil girado), hecha una vez.
static func _torneada(nombre: String, perfil: PackedVector2Array, lados: int = 32) -> ArrayMesh:
	if not _mallas.has(nombre):
		var obra: SurfaceTool = Piezas3D._obra()
		Piezas3D._agregar_torno(obra, perfil, Transform3D.IDENTITY, lados)
		var malla: ArrayMesh = ArrayMesh.new()
		obra.commit(malla)
		_mallas[nombre] = malla
	return _mallas[nombre]


func _pieza(malla: Mesh, material: Material, donde: Vector3, padre: Node3D = self) -> MeshInstance3D:
	var nodo: MeshInstance3D = MeshInstance3D.new()
	nodo.mesh = malla
	nodo.material_override = material
	nodo.position = donde
	padre.add_child(nodo)
	return nodo


# --- Estudio: libros y una taza al fondo de la mesa -----------------------------------------------------------------

func _poner_estudio() -> void:
	var piso: float = -Tablero3D.GROSOR
	var pila: Node3D = Node3D.new()
	pila.name = "libros"
	pila.position = Vector3(-4.3, piso, -7.3)
	pila.rotation.y = 0.22
	add_child(pila)
	var alto: float = 0.0
	var tapas: Array[Color] = [Color(0.34, 0.07, 0.05), Color(0.06, 0.2, 0.13), Color(0.09, 0.1, 0.28)]
	var medidas: Array[Vector3] = [Vector3(3.6, 0.55, 2.6), Vector3(3.2, 0.42, 2.3), Vector3(2.7, 0.36, 2.0)]
	for i: int in 3:
		var libro: Node3D = Node3D.new()
		libro.position = Vector3(0.12 * i, alto, 0.05 * i)
		libro.rotation.y = [0.0, -0.14, 0.2][i]
		pila.add_child(libro)
		var medida: Vector3 = medidas[i]
		## Tapas de cuero (arriba, abajo y el lomo) y, entre ellas, las hojas: un bloque claro algo metido que se ve por
		## los otros tres cantos.
		var cuero: StandardMaterial3D = _liso(tapas[i], 0.5, 0.0, 0.2)
		for cara: float in [0.04, medida.y - 0.04]:
			var tapa: BoxMesh = BoxMesh.new()
			tapa.size = Vector3(medida.x, 0.08, medida.z)
			_pieza(tapa, cuero, Vector3(0.0, cara, 0.0), libro)
		var lomo: BoxMesh = BoxMesh.new()
		lomo.size = Vector3(0.1, medida.y, medida.z)
		_pieza(lomo, cuero, Vector3(-medida.x * 0.5 + 0.05, medida.y * 0.5, 0.0), libro)
		var hojas: BoxMesh = BoxMesh.new()
		hojas.size = Vector3(medida.x - 0.2, medida.y - 0.16, medida.z - 0.14)
		_pieza(hojas, _liso(Color(0.7, 0.64, 0.52), 0.95), Vector3(0.03, medida.y * 0.5, 0.0), libro)
		alto += medida.y
	# La taza con su plato: porcelana, con el cafe dentro.
	var taza: Node3D = Node3D.new()
	taza.name = "taza"
	taza.position = Vector3(4.9, piso, -6.9)
	add_child(taza)
	var porcelana: StandardMaterial3D = _liso(Color(0.86, 0.84, 0.78), 0.22, 0.0, 0.6)
	var plato: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(0.55, 0), Vector2(0.95, 0.1), Vector2(1.0, 0.13),
		Vector2(0.96, 0.15), Vector2(0.55, 0.06), Vector2(0, 0.06)])
	_pieza(_torneada("plato", plato), porcelana, Vector3.ZERO, taza)
	var cuenco: PackedVector2Array = PackedVector2Array([Vector2(0, 0.06), Vector2(0.34, 0.06), Vector2(0.4, 0.1)])
	cuenco.append_array(Piezas3D._curva([Vector2(0.44, 0.16), Vector2(0.6, 0.45), Vector2(0.66, 0.8), Vector2(0.67, 0.92)], 4))
	cuenco.append_array([Vector2(0.64, 0.93), Vector2(0.61, 0.9), Vector2(0.58, 0.72), Vector2(0, 0.72)])
	_pieza(_torneada("taza", cuenco), porcelana, Vector3.ZERO, taza)
	var cafe: PackedVector2Array = PackedVector2Array([Vector2(0, 0.74), Vector2(0.585, 0.74), Vector2(0.585, 0.745), Vector2(0, 0.745)])
	_pieza(_torneada("cafe", cafe), _liso(Color(0.05, 0.028, 0.015), 0.08), Vector3.ZERO, taza)


# --- Sala: velas ----------------------------------------------------------------------------------------------------

func _poner_sala(vivo: bool) -> void:
	var piso: float = -Tablero3D.GROSOR
	## [sitio, alto de la vela]: dos al fondo, a los lados del tablero, y una mas baja y lejos.
	var sitios: Array = [[Vector3(-5.0, piso, -6.6), 1.5], [Vector3(5.2, piso, -6.2), 1.1], [Vector3(-7.4, piso, -3.4), 0.8]]
	for i: int in sitios.size():
		_vela(sitios[i][0], float(sitios[i][1]), i * 2.1 + 0.7, vivo)


func _vela(donde: Vector3, alto: float, fase: float, vivo: bool) -> void:
	var vela: Node3D = Node3D.new()
	vela.name = "vela"
	vela.position = donde
	add_child(vela)
	var bandeja: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(0.62, 0), Vector2(0.8, 0.06), Vector2(0.84, 0.14),
		Vector2(0.8, 0.16), Vector2(0.6, 0.07), Vector2(0, 0.07)])
	_pieza(_torneada("bandeja", bandeja), _liso(Color(0.55, 0.4, 0.2), 0.35, 1.0), Vector3.ZERO, vela)
	var cera: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(0.4, 0), Vector2(0.4, 0.94), Vector2(0.37, 0.99), Vector2(0.3, 1.0),
		Vector2(0.12, 0.95), Vector2(0, 0.94)])
	var cuerpo: MeshInstance3D = _pieza(_torneada("cera", cera), _cera(), Vector3(0.0, 0.07, 0.0), vela)
	cuerpo.scale = Vector3(1.0, alto, 1.0)
	var gota: PackedVector2Array = PackedVector2Array([Vector2(0, 0)])
	gota.append_array(Piezas3D._curva([Vector2(0.05, 0.01), Vector2(0.1, 0.1), Vector2(0.075, 0.24), Vector2(0.02, 0.38), Vector2(0.0, 0.42)], 4))
	var llama: MeshInstance3D = _pieza(_torneada("llama", gota, 12), _fuego(), Vector3(0.0, 0.07 + alto * 0.95 + 0.06, 0.0), vela)
	llama.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var luz: OmniLight3D = OmniLight3D.new()
	luz.light_color = LUZ_VELA
	luz.light_energy = 2.4
	luz.omni_range = 7.0
	luz.omni_attenuation = 1.4
	luz.light_specular = 0.6
	## Sin sombra propia: son tres luces chicas, y la sombra que importa es la de la lampara.
	luz.shadow_enabled = false
	luz.position = llama.position + Vector3(0.0, 0.25, 0.0)
	vela.add_child(luz)
	_velas.append([luz, llama, luz.light_energy, fase])
	if not vivo:
		luz.light_energy *= 0.9


static func _cera() -> StandardMaterial3D:
	if not _mesas.has("cera"):
		var cera: StandardMaterial3D = _liso(Color(0.86, 0.8, 0.66), 0.55)
		## La cera deja pasar algo de luz: no queda negra del lado que no mira a la lampara.
		cera.emission_enabled = true
		cera.emission = Color(0.9, 0.5, 0.2)
		cera.emission_energy_multiplier = 0.08
		_mesas["cera"] = cera
	return _mesas["cera"]


static func _fuego() -> StandardMaterial3D:
	if not _mesas.has("fuego"):
		var fuego: StandardMaterial3D = StandardMaterial3D.new()
		fuego.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fuego.albedo_color = Color(1.0, 0.78, 0.4)
		fuego.emission_enabled = true
		fuego.emission = Color(1.0, 0.7, 0.3)
		fuego.emission_energy_multiplier = 3.0
		_mesas["fuego"] = fuego
	return _mesas["fuego"]


# --- Polvo en la luz ------------------------------------------------------------------------------------------------

func _motas(cuantas: int) -> GPUParticles3D:
	var motas: GPUParticles3D = GPUParticles3D.new()
	motas.name = "motas"
	motas.amount = cuantas
	motas.lifetime = 12.0
	motas.preprocess = 12.0
	motas.randomness = 1.0
	motas.position = Vector3(0.0, 2.6, 0.0)
	motas.visibility_aabb = AABB(Vector3(-8, -4, -8), Vector3(16, 8, 16))
	motas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _proceso_motas == null:
		_proceso_motas = ParticleProcessMaterial.new()
		_proceso_motas.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		_proceso_motas.emission_box_extents = Vector3(5.5, 2.2, 5.5)
		_proceso_motas.direction = Vector3(0.3, 1.0, 0.1)
		_proceso_motas.spread = 180.0
		_proceso_motas.gravity = Vector3.ZERO
		_proceso_motas.initial_velocity_min = 0.03
		_proceso_motas.initial_velocity_max = 0.14
		_proceso_motas.scale_min = 0.5
		_proceso_motas.scale_max = 1.4
		var rampa: Gradient = Gradient.new()
		rampa.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
		rampa.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
		var textura_rampa: GradientTexture1D = GradientTexture1D.new()
		textura_rampa.gradient = rampa
		_proceso_motas.color_ramp = textura_rampa
		_mota = QuadMesh.new()
		_mota.size = Vector2(0.035, 0.035)
		var brillo: StandardMaterial3D = StandardMaterial3D.new()
		brillo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		brillo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		brillo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		brillo.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		brillo.vertex_color_use_as_albedo = true
		brillo.albedo_color = Color(1.0, 0.86, 0.62, 0.5)
		brillo.albedo_texture = Tablero3D._textura_suave()
		_mota.material = brillo
	motas.process_material = _proceso_motas
	motas.draw_pass_1 = _mota
	return motas
