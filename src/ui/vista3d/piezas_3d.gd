class_name Piezas3D
extends RefCounted
## Las piezas de la vista 3D. Dos juegos (ajuste "piezas_3d"):
## - "clasico": el juego Staunton esculpido de Poly Haven (CC0, arte/piezas3d/, ver su LICENCIAS.md). Su caballo es un
##   modelo con volumen de verdad (hocico, quijada, orejas, crin), cosa que una silueta inflada por codigo no daba: de
##   frente se veia como una lamina. De el solo se toma la forma y su relieve fino; la madera, el marmol, el metal y la
##   laca siguen siendo los nuestros.
## - "torneado": las piezas hechas por codigo (perfiles al torno para peon, torre, alfil, dama y rey), con el caballo
##   del juego clasico, que es el unico caballo.
## Las mallas y los materiales se hacen una sola vez y los comparten todos los tableros.
## Color de vertice: r = madera normal, g = zona de la ranura del alfil torneado.

const JUEGOS_3D: Array[String] = ["clasico", "torneado"]
const RUTA_MODELO: String = "res://arte/piezas3d/%s.res"
const NOMBRES: Array[String] = ["", "peon", "caballo", "alfil", "torre", "dama", "rey"]
## Lados de cada perfil torneado. 48 se ve redondo de cerca sin costar casi nada (32 piezas, pocos miles de triangulos).
const LADOS: int = 48
## Alturas en las que se mide el radio de cada pieza para saber si un clic la toca.
const PASOS_RADIO: int = 64
## Margen del raton alrededor de la pieza (las normales suaves la hacen ver algo mas gruesa).
const MARGEN_RATON: float = 0.015
## Alto y radio de la peana de cada pieza torneada (indice = tipo de Posicion: 1 peon ... 6 rey), en casillas. Las del
## juego clasico se miden de su malla. Desde fuera se piden con alto() y radio(), que saben que juego esta puesto.
const ALTO: Array[float] = [0.0, 0.84, 1.25, 1.25, 1.25, 1.46, 1.66]
const RADIO: Array[float] = [0.0, 0.30, 0.33, 0.33, 0.32, 0.35, 0.36]
## Lo mas alto que puede ser una pieza en cualquiera de los juegos: para saltos y encuadres que no dependan del juego.
const ALTO_MAXIMO: float = 1.66
## Un angulo de perfil mas cerrado que este es una arista (bisel nitido); los mas abiertos se suavizan.
const ARISTA_GRADOS: float = 38.0
const COLOR_MADERA: Color = Color(1, 0, 0, 1)
const COLOR_RANURA: Color = Color(1, 1, 0, 1)

## Materiales por clase de tablero: madera de boj y ebano, marmol, metal (peltre y bronce) y laca.
## patron: 0 madera, 1 marmol, 2 metal, 3 laca. El boj es satinado (poco barniz): mucho barniz lo hace ver de plastico.
const JUEGOS: Dictionary = {
	"madera": [
		{"base": Color(0.85, 0.71, 0.51), "veta": Color(0.63, 0.46, 0.28), "patron": 0.0, "rugosidad": 0.46, "metal": 0.0, "barniz": 0.28},
		{"base": Color(0.06, 0.04, 0.032), "veta": Color(0.16, 0.1, 0.065), "patron": 0.0, "rugosidad": 0.3, "metal": 0.0, "barniz": 0.55},
	],
	"marmol": [
		{"base": Color(0.88, 0.87, 0.84), "veta": Color(0.5, 0.51, 0.55), "patron": 1.0, "rugosidad": 0.2, "metal": 0.0, "barniz": 0.7},
		{"base": Color(0.075, 0.075, 0.085), "veta": Color(0.42, 0.4, 0.38), "patron": 1.0, "rugosidad": 0.18, "metal": 0.0, "barniz": 0.7},
	],
	"pizarra": [
		{"base": Color(0.76, 0.76, 0.78), "veta": Color(0.58, 0.58, 0.6), "patron": 2.0, "rugosidad": 0.34, "metal": 1.0, "barniz": 0.0},
		{"base": Color(0.4, 0.27, 0.14), "veta": Color(0.22, 0.14, 0.07), "patron": 2.0, "rugosidad": 0.38, "metal": 1.0, "barniz": 0.0},
	],
	"pintado": [
		{"base": Color(0.92, 0.88, 0.79), "veta": Color(0.84, 0.79, 0.69), "patron": 3.0, "rugosidad": 0.28, "metal": 0.0, "barniz": 0.85},
		{"base": Color(0.055, 0.05, 0.055), "veta": Color(0.12, 0.1, 0.1), "patron": 3.0, "rugosidad": 0.26, "metal": 0.0, "barniz": 0.85},
	],
}

static var _mallas: Dictionary = {}
static var _radios: Dictionary = {}
static var _materiales: Dictionary = {}
static var _sombreador: Shader
## Medidas de cada malla de modelo (alto, radio de la peana, alcance y su tabla para el raton), por tipo.
static var _medidas: Dictionary = {}


## El juego de piezas 3D elegido en Ajustes.
static func juego() -> String:
	var elegido: String = str(Ajustes.leer("piezas_3d"))
	return elegido if elegido in JUEGOS_3D else JUEGOS_3D[0]


## Verdadero si esa pieza es un modelo esculpido (todas en el juego clasico; el caballo, siempre).
static func es_modelo(tipo: int) -> bool:
	return tipo == Posicion.CABALLO or juego() == "clasico"


## Alto de la pieza (lo usan el raton, la camara, los saltos y las pruebas).
static func alto(tipo: int) -> float:
	if tipo <= 0 or tipo >= ALTO.size():
		return 0.0
	return float(_medidas_de(tipo)["alto"]) if es_modelo(tipo) else ALTO[tipo]


## Radio de la peana.
static func radio(tipo: int) -> float:
	if tipo <= 0 or tipo >= RADIO.size():
		return 0.0
	return float(_medidas_de(tipo)["radio"]) if es_modelo(tipo) else RADIO[tipo]


## Lo mas lejos del eje que llega la pieza (el hocico del caballo sobresale de su peana).
static func alcance(tipo: int) -> float:
	if tipo <= 0 or tipo >= RADIO.size():
		return 0.0
	return float(_medidas_de(tipo)["alcance"]) if es_modelo(tipo) else RADIO[tipo]


## 1 si la malla trae el relieve fino del modelo (ojos, ollares, crin, molduras) en su mapa; 0 en las torneadas.
static func relieve(tipo: int) -> float:
	return 1.0 if es_modelo(tipo) else 0.0


## La malla de ese tipo de pieza (1 a 6), con la base en y = 0 y mirando hacia +X (lo que importa en el caballo).
static func malla(tipo: int) -> ArrayMesh:
	var clave: String = ("m%d" if es_modelo(tipo) else "t%d") % tipo
	if _mallas.has(clave):
		return _mallas[clave]
	var resultado: ArrayMesh = _modelo(tipo) if es_modelo(tipo) else _torneada(tipo)
	_mallas[clave] = resultado
	return resultado


static func _modelo(tipo: int) -> ArrayMesh:
	return load(RUTA_MODELO % NOMBRES[tipo]) as ArrayMesh


static func _torneada(tipo: int) -> ArrayMesh:
	var resultado: ArrayMesh = ArrayMesh.new()
	match tipo:
		Posicion.PEON:
			_tornear(resultado, _perfil_peon())
		Posicion.TORRE:
			_tornear(resultado, _perfil_torre())
			## Cuatro almenas: trozos del mismo anillo (no cajas), con su canto un poco redondeado.
			var obra: SurfaceTool = _obra()
			for i: int in 4:
				var centro: float = TAU * (i + 0.5) / 4.0
				_almena(obra, 0.178, 0.262, 0.965, ALTO[Posicion.TORRE], centro - 0.52, centro + 0.52)
			obra.commit(resultado)
		Posicion.ALFIL:
			_tornear(resultado, _perfil_alfil(), Vector2(0.77, 1.16))
		Posicion.DAMA:
			_tornear(resultado, _perfil_dama())
			## La corona: ocho puntas con su bolita, alrededor del borde (desde arriba, un anillo de perlas).
			var obra_corona: SurfaceTool = _obra()
			for i: int in 8:
				var angulo: float = TAU * i / 8.0
				var donde: Vector3 = Vector3(cos(angulo) * 0.212, 1.255, sin(angulo) * 0.212)
				var hacia: Basis = Basis(Vector3(-sin(angulo), 0.0, cos(angulo)), -0.32)
				_agregar_torno(obra_corona, _perfil_punta(), Transform3D(hacia, donde), 12)
			obra_corona.commit(resultado)
		_:
			_tornear(resultado, _perfil_rey())
			## La cruz: plana de cara a +Z de la pieza (una vez girada la pieza mira a la camara), con el canto redondo.
			var obra_cruz: SurfaceTool = _obra()
			_inflar(obra_cruz, _silueta_cruz(), func(_p: Vector2) -> float: return 0.042, 0.03, 0.012,
				Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), COLOR_MADERA)
			obra_cruz.generate_normals()
			obra_cruz.commit(resultado)
	return resultado


## El material de un color (0 blancas, 1 negras) para la clase de tablero ("madera", "marmol", "pizarra", "pintado").
static func material(clase: String, color: int) -> ShaderMaterial:
	var clave: String = "%s_%d" % [clase, color]
	if _materiales.has(clave):
		return _materiales[clave]
	if _sombreador == null:
		_sombreador = load("res://src/ui/vista3d/pieza_3d.gdshader")
	var datos: Dictionary = (JUEGOS.get(clase, JUEGOS["madera"]) as Array)[color]
	var nuevo: ShaderMaterial = ShaderMaterial.new()
	nuevo.shader = _sombreador
	for nombre: String in ["base", "veta"]:
		var tinte: Color = datos[nombre]
		nuevo.set_shader_parameter("color_" + nombre, tinte)
	for nombre: String in ["patron", "rugosidad", "metal", "barniz"]:
		nuevo.set_shader_parameter(nombre, float(datos[nombre]))
	nuevo.set_shader_parameter("oscura", float(color))
	nuevo.set_shader_parameter("mapa_relieve", load("res://arte/piezas3d/relieve.jpg"))
	nuevo.set_shader_parameter("mapa_ao", load("res://arte/piezas3d/ao.jpg"))
	_materiales[clave] = nuevo
	return nuevo


# --- Perfiles (radio, alto) de abajo hacia arriba -------------------------------------------------------------------

## La peana comun: fieltro debajo, canto recto, un bisel, una cavidad y un cordon antes del fuste.
static func _peana(radio: float) -> PackedVector2Array:
	var p: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(radio * 0.965, 0), Vector2(radio * 0.965, 0.011),
		Vector2(radio, 0.016), Vector2(radio, 0.052), Vector2(radio * 0.985, 0.064), Vector2(radio * 0.95, 0.07)])
	p.append_array(_arco(Vector2(radio * 0.95, 0.088), radio * 0.05, 0.018, -90.0, -180.0, 5))
	p.append_array([Vector2(radio * 0.9, 0.096), Vector2(radio * 0.88, 0.1)])
	p.append_array(_arco(Vector2(radio * 0.84, 0.113), 0.035, 0.016, -50.0, 90.0, 7))
	return p


static func _arco(centro: Vector2, radio_x: float, radio_y: float, desde_grados: float, hasta_grados: float, pasos: int) -> PackedVector2Array:
	var puntos: PackedVector2Array = []
	for i: int in pasos + 1:
		var angulo: float = deg_to_rad(lerpf(desde_grados, hasta_grados, float(i) / pasos))
		puntos.append(Vector2(maxf(0.0, centro.x + cos(angulo) * radio_x), centro.y + sin(angulo) * radio_y))
	return puntos


## Curva suave (Catmull-Rom) que pasa por los puntos dados: fustes y copas sin quiebres.
static func _curva(puntos: Array[Vector2], pasos: int = 5) -> PackedVector2Array:
	var salida: PackedVector2Array = []
	for i: int in puntos.size() - 1:
		var p0: Vector2 = puntos[maxi(0, i - 1)]
		var p1: Vector2 = puntos[i]
		var p2: Vector2 = puntos[i + 1]
		var p3: Vector2 = puntos[mini(puntos.size() - 1, i + 2)]
		for k: int in pasos:
			var t: float = float(k) / pasos
			salida.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	salida.append(puntos.back())
	return salida


## Un cordon (anillo redondo) de radio r a la altura y.
static func _cordon(x: float, y: float, r_x: float, r_y: float) -> PackedVector2Array:
	return _arco(Vector2(x - r_x, y), r_x, r_y, -90.0, 90.0, 8)


static func _perfil_peon() -> PackedVector2Array:
	var p: PackedVector2Array = _peana(0.3)
	p.append_array(_curva([Vector2(0.215, 0.135), Vector2(0.165, 0.2), Vector2(0.125, 0.3), Vector2(0.104, 0.41)]))
	p.append_array(_cordon(0.178, 0.452, 0.07, 0.026))
	p.append_array([Vector2(0.11, 0.48), Vector2(0.095, 0.492)])
	p.append_array(_arco(Vector2(0, 0.628), 0.158, 0.158, -60.0, 90.0, 18))
	return p


static func _perfil_torre() -> PackedVector2Array:
	var p: PackedVector2Array = _peana(0.33)
	p.append_array(_curva([Vector2(0.245, 0.135), Vector2(0.215, 0.24), Vector2(0.195, 0.4), Vector2(0.19, 0.56), Vector2(0.2, 0.65)]))
	p.append_array(_cordon(0.252, 0.685, 0.05, 0.022))
	p.append_array([Vector2(0.21, 0.71), Vector2(0.205, 0.73)])
	p.append_array(_curva([Vector2(0.205, 0.735), Vector2(0.215, 0.8), Vector2(0.245, 0.865), Vector2(0.262, 0.9)], 4))
	p.append_array([Vector2(0.262, 0.965), Vector2(0.178, 0.965), Vector2(0.178, 0.93), Vector2(0, 0.93)])
	return p


static func _perfil_alfil() -> PackedVector2Array:
	var p: PackedVector2Array = _peana(0.32)
	p.append_array(_curva([Vector2(0.23, 0.135), Vector2(0.17, 0.24), Vector2(0.128, 0.42), Vector2(0.108, 0.6), Vector2(0.11, 0.68)]))
	p.append_array(_cordon(0.196, 0.715, 0.06, 0.022))
	p.append_array([Vector2(0.13, 0.74), Vector2(0.12, 0.76)])
	p.append_array(_cordon(0.15, 0.772, 0.03, 0.012))
	p.append_array(_curva([Vector2(0.12, 0.785), Vector2(0.158, 0.84), Vector2(0.172, 0.92), Vector2(0.155, 1.0),
		Vector2(0.11, 1.07), Vector2(0.055, 1.12), Vector2(0.03, 1.14)], 5))
	p.append_array(_arco(Vector2(0, 1.198), 0.048, 0.05, -80.0, 90.0, 10))
	return p


static func _perfil_dama() -> PackedVector2Array:
	var p: PackedVector2Array = _peana(0.35)
	p.append_array(_curva([Vector2(0.255, 0.135), Vector2(0.19, 0.25), Vector2(0.14, 0.48), Vector2(0.122, 0.7), Vector2(0.125, 0.86)]))
	p.append_array(_cordon(0.215, 0.895, 0.07, 0.024))
	p.append_array([Vector2(0.14, 0.925), Vector2(0.13, 0.94)])
	p.append_array(_cordon(0.17, 0.952, 0.035, 0.012))
	p.append_array(_curva([Vector2(0.135, 0.966), Vector2(0.15, 1.04), Vector2(0.19, 1.13), Vector2(0.232, 1.215), Vector2(0.245, 1.245)], 5))
	p.append_array([Vector2(0.24, 1.262), Vector2(0.17, 1.268)])
	p.append_array(_curva([Vector2(0.16, 1.27), Vector2(0.13, 1.3), Vector2(0.08, 1.33), Vector2(0.04, 1.345)], 3))
	p.append_array(_arco(Vector2(0, 1.4), 0.056, 0.058, -75.0, 90.0, 10))
	return p


static func _perfil_rey() -> PackedVector2Array:
	var p: PackedVector2Array = _peana(0.36)
	p.append_array(_curva([Vector2(0.265, 0.135), Vector2(0.2, 0.26), Vector2(0.15, 0.52), Vector2(0.132, 0.78), Vector2(0.135, 0.93)]))
	p.append_array(_cordon(0.235, 0.965, 0.075, 0.025))
	p.append_array([Vector2(0.15, 0.996), Vector2(0.14, 1.01)])
	p.append_array(_cordon(0.18, 1.022, 0.035, 0.012))
	p.append_array(_curva([Vector2(0.145, 1.036), Vector2(0.16, 1.1), Vector2(0.2, 1.18), Vector2(0.232, 1.25)], 5))
	p.append_array([Vector2(0.236, 1.275), Vector2(0.215, 1.29)])
	p.append_array(_curva([Vector2(0.2, 1.292), Vector2(0.16, 1.33), Vector2(0.1, 1.36), Vector2(0.06, 1.372)], 3))
	p.append_array([Vector2(0.045, 1.38), Vector2(0.045, 1.4), Vector2(0.075, 1.405), Vector2(0.075, 1.425), Vector2(0, 1.425)])
	return p


## Una punta de la corona de la dama: cono corto con su bolita.
static func _perfil_punta() -> PackedVector2Array:
	var p: PackedVector2Array = PackedVector2Array([Vector2(0, -0.02), Vector2(0.03, -0.02), Vector2(0.018, 0.05), Vector2(0.012, 0.062)])
	p.append_array(_arco(Vector2(0, 0.085), 0.026, 0.026, -65.0, 90.0, 6))
	return p


## La cruz del rey (en su plano, centrada en x = 0), con los brazos un poco abiertos en la punta (cruz patada).
static func _silueta_cruz() -> PackedVector2Array:
	var base: float = 1.415
	return PackedVector2Array([Vector2(-0.032, base), Vector2(0.032, base), Vector2(0.03, base + 0.11), Vector2(0.095, base + 0.1),
		Vector2(0.105, base + 0.13), Vector2(0.105, base + 0.16), Vector2(0.095, base + 0.19), Vector2(0.03, base + 0.18),
		Vector2(0.042, base + 0.245), Vector2(0.0, base + 0.25), Vector2(-0.042, base + 0.245), Vector2(-0.03, base + 0.18),
		Vector2(-0.095, base + 0.19), Vector2(-0.105, base + 0.16), Vector2(-0.105, base + 0.13), Vector2(-0.095, base + 0.1),
		Vector2(-0.03, base + 0.11)])


# --- Para el raton -------------------------------------------------------------------------------------------------

## Radio de la pieza en planta a cierta altura sobre su base (0 fuera de ella). Con esto un clic solo toca una pieza
## donde de verdad se ve la pieza: un cilindro del ancho de la peana tapaba el aire junto al cuello y casillas visibles.
static func radio_a(tipo: int, altura: float) -> float:
	if tipo <= 0 or tipo >= ALTO.size() or altura < 0.0 or altura > alto(tipo):
		return 0.0
	if es_modelo(tipo):
		var franjas: PackedFloat32Array = _medidas_de(tipo)["tabla"]
		return franjas[clampi(int(altura / alto(tipo) * PASOS_RADIO), 0, PASOS_RADIO - 1) * 4 + 3] + MARGEN_RATON
	var clave: String = "t%d" % tipo
	if not _radios.has(clave):
		_radios[clave] = _tabla_de_radios(tipo)
	var tabla: PackedFloat32Array = _radios[clave]
	var i: int = clampi(int(altura / ALTO[tipo] * PASOS_RADIO), 0, PASOS_RADIO - 1)
	return maxf(tabla[i], tabla[i + 1])


## Si un punto (en el espacio de la propia pieza, con la base en y = 0) cae dentro de ella. El caballo no es redondo
## en planta (su cabeza mira a un lado y sobresale): a cada altura se mira contra el ovalo que envuelve su malla ahi.
static func contiene(tipo: int, punto: Vector3) -> bool:
	if tipo == Posicion.CABALLO:
		if punto.y < 0.0 or punto.y > alto(tipo):
			return false
		var franjas: PackedFloat32Array = _medidas_de(tipo)["tabla"]
		var i: int = clampi(int(punto.y / alto(tipo) * PASOS_RADIO), 0, PASOS_RADIO - 1) * 4
		var medio: float = (franjas[i] + franjas[i + 1]) * 0.5
		var semi_x: float = (franjas[i + 1] - franjas[i]) * 0.5 + MARGEN_RATON
		var semi_z: float = franjas[i + 2] + MARGEN_RATON
		return pow((punto.x - medio) / semi_x, 2.0) + pow(punto.z / semi_z, 2.0) <= 1.0
	var ancho: float = radio_a(tipo, punto.y)
	return ancho > 0.0 and Vector2(punto.x, punto.z).length() <= ancho


## Las medidas de una malla de modelo, sacadas de sus triangulos: alto, radio de la peana, alcance y, por franjas de
## altura (PASOS_RADIO), [x minima, x maxima, |z| maxima, radio maximo]. Una franja sin triangulos toma la de debajo.
static func _medidas_de(tipo: int) -> Dictionary:
	if _medidas.has(tipo):
		return _medidas[tipo]
	var modelo: ArrayMesh = malla(tipo) if es_modelo(tipo) else _modelo(tipo)
	var tope: float = modelo.get_aabb().end.y
	var tabla: PackedFloat32Array = []
	tabla.resize(PASOS_RADIO * 4)
	var llenas: PackedByteArray = []
	llenas.resize(PASOS_RADIO)
	for s: int in modelo.get_surface_count():
		var datos: Array = modelo.surface_get_arrays(s)
		var vertices: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = datos[Mesh.ARRAY_INDEX]
		for k: int in range(0, indices.size(), 3):
			for lado: int in 3:
				var a: Vector3 = vertices[indices[k + lado]]
				var b: Vector3 = vertices[indices[k + (lado + 1) % 3]]
				## Varios puntos por arista: una arista larga (el fuste de la torre) cruza varias franjas.
				var trozos: int = 1 + int(absf(b.y - a.y) / tope * PASOS_RADIO * 2.0)
				for paso: int in trozos + 1:
					var p: Vector3 = a.lerp(b, float(paso) / trozos)
					var i: int = clampi(int(p.y / tope * PASOS_RADIO), 0, PASOS_RADIO - 1)
					if llenas[i] == 0:
						llenas[i] = 1
						tabla[i * 4] = p.x
						tabla[i * 4 + 1] = p.x
					tabla[i * 4] = minf(tabla[i * 4], p.x)
					tabla[i * 4 + 1] = maxf(tabla[i * 4 + 1], p.x)
					tabla[i * 4 + 2] = maxf(tabla[i * 4 + 2], absf(p.z))
					tabla[i * 4 + 3] = maxf(tabla[i * 4 + 3], Vector2(p.x, p.z).length())
	var peana: float = 0.0
	var lejos: float = 0.0
	for i: int in PASOS_RADIO:
		if llenas[i] == 0 and i > 0:
			for k: int in 4:
				tabla[i * 4 + k] = tabla[(i - 1) * 4 + k]
		if (i + 0.5) / PASOS_RADIO * tope < 0.2:
			peana = maxf(peana, tabla[i * 4 + 3])
		lejos = maxf(lejos, tabla[i * 4 + 3])
	_medidas[tipo] = {"alto": tope, "radio": peana, "alcance": lejos, "tabla": tabla}
	return _medidas[tipo]


static func _tabla_de_radios(tipo: int) -> PackedFloat32Array:
	var perfil: PackedVector2Array
	## Lo que no sale del torno: [desde, hasta, ancho].
	var extras: Array = []
	match tipo:
		Posicion.PEON:
			perfil = _perfil_peon()
		Posicion.TORRE:
			perfil = _perfil_torre()
			extras = [[0.9, ALTO[tipo], 0.262]]
		Posicion.ALFIL:
			perfil = _perfil_alfil()
		Posicion.DAMA:
			perfil = _perfil_dama()
			extras = [[1.22, 1.36, 0.25]]
		_:
			perfil = _perfil_rey()
			extras = [[1.41, ALTO[tipo], 0.11]]
	var tabla: PackedFloat32Array = []
	for k: int in PASOS_RADIO + 1:
		var altura: float = ALTO[tipo] * k / PASOS_RADIO
		var ancho: float = 0.0
		for i: int in perfil.size() - 1:
			var a: Vector2 = perfil[i]
			var b: Vector2 = perfil[i + 1]
			if altura < minf(a.y, b.y) or altura > maxf(a.y, b.y):
				continue
			if is_equal_approx(a.y, b.y):
				ancho = maxf(ancho, maxf(a.x, b.x))
			else:
				ancho = maxf(ancho, lerpf(a.x, b.x, (altura - a.y) / (b.y - a.y)))
		for extra: Array in extras:
			if altura >= float(extra[0]) and altura <= float(extra[1]):
				ancho = maxf(ancho, float(extra[2]))
		## Un poco de margen para el borde (las normales suaves hacen ver la pieza algo mas gruesa).
		tabla.append(ancho + MARGEN_RATON if ancho > 0.0 else 0.0)
	return tabla


# --- Construccion ---------------------------------------------------------------------------------------------------

static func _obra() -> SurfaceTool:
	var obra: SurfaceTool = SurfaceTool.new()
	obra.begin(Mesh.PRIMITIVE_TRIANGLES)
	return obra


## Normales del perfil: en las curvas, el promedio de los dos tramos (suave); en una arista (angulo cerrado), cada
## tramo con la suya, asi el bisel de la peana y el borde de la corona se ven nitidos y no derretidos.
static func _normales_de(perfil: PackedVector2Array) -> Array:
	var tramos: Array[Vector2] = []
	for i: int in perfil.size() - 1:
		var tangente: Vector2 = perfil[i + 1] - perfil[i]
		tramos.append(Vector2(tangente.y, -tangente.x).normalized() if tangente.length() > 1e-6 else Vector2.RIGHT)
	## [normal al final del tramo anterior, normal al principio del siguiente] para cada punto.
	var salida: Array = []
	for i: int in perfil.size():
		var antes: Vector2 = tramos[maxi(0, i - 1)]
		var despues: Vector2 = tramos[mini(tramos.size() - 1, i)]
		if rad_to_deg(antes.angle_to(despues)) > ARISTA_GRADOS or rad_to_deg(antes.angle_to(despues)) < -ARISTA_GRADOS:
			salida.append([antes, despues])
		else:
			var media: Vector2 = (antes + despues).normalized()
			salida.append([media, media])
	return salida


## Gira el perfil alrededor del eje Y. ranura (desde, hasta): alturas donde el color de vertice marca la mitra del
## alfil (el sombreador pinta ahi su corte).
static func _tornear(destino: ArrayMesh, perfil: PackedVector2Array, ranura: Vector2 = Vector2(-1, -1)) -> void:
	var obra: SurfaceTool = _obra()
	_agregar_torno(obra, perfil, Transform3D.IDENTITY, LADOS, ranura)
	obra.commit(destino)


static func _agregar_torno(obra: SurfaceTool, perfil: PackedVector2Array, donde: Transform3D, lados: int,
		ranura: Vector2 = Vector2(-1, -1)) -> void:
	var normales: Array = _normales_de(perfil)
	for i: int in perfil.size() - 1:
		if perfil[i].distance_to(perfil[i + 1]) < 1e-6:
			continue
		var n0: Vector2 = normales[i][1]
		var n1: Vector2 = normales[i + 1][0]
		for lado: int in lados:
			var a0: float = TAU * lado / lados
			var a1: float = TAU * (lado + 1) / lados
			var esquinas: Array[Vector3] = [_girar(perfil[i], a0), _girar(perfil[i], a1), _girar(perfil[i + 1], a1), _girar(perfil[i + 1], a0)]
			var rumbos: Array[Vector3] = [_girar_normal(n0, a0), _girar_normal(n0, a1), _girar_normal(n1, a1), _girar_normal(n1, a0)]
			var tinte: Color = COLOR_MADERA
			var medio: float = (perfil[i].y + perfil[i + 1].y) * 0.5
			if medio >= ranura.x and medio <= ranura.y:
				tinte = COLOR_RANURA
			for k: int in 4:
				esquinas[k] = donde * esquinas[k]
				rumbos[k] = (donde.basis * rumbos[k]).normalized()
			_triangulo(obra, esquinas[0], esquinas[1], esquinas[2], rumbos[0], rumbos[1], rumbos[2], tinte)
			_triangulo(obra, esquinas[0], esquinas[2], esquinas[3], rumbos[0], rumbos[2], rumbos[3], tinte)


static func _girar(punto: Vector2, angulo: float) -> Vector3:
	return Vector3(cos(angulo) * punto.x, punto.y, sin(angulo) * punto.x)


static func _girar_normal(normal: Vector2, angulo: float) -> Vector3:
	return Vector3(cos(angulo) * normal.x, normal.y, sin(angulo) * normal.x).normalized()


## Un triangulo con la cara hacia sus normales. Godot toma como cara de delante la que se ve en sentido horario: si el
## orden llega al reves se cambia aqui, asi ningun perfil tiene que pensar en el sentido de giro.
static func _triangulo(obra: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		tinte: Color = COLOR_MADERA) -> void:
	var cara: Vector3 = (b - a).cross(c - a)
	if cara.length_squared() < 1e-14:
		return
	if cara.dot(na + nb + nc) > 0.0:
		var punto: Vector3 = b
		b = c
		c = punto
		var rumbo: Vector3 = nb
		nb = nc
		nc = rumbo
	for par: Array in [[a, na], [b, nb], [c, nc]]:
		obra.set_color(tinte)
		obra.set_normal(par[1])
		obra.set_uv(Vector2((par[0] as Vector3).x, (par[0] as Vector3).y))
		obra.add_vertex(par[0])


## Una almena: un trozo de anillo (de r_in a r_out, de y0 a y1, entre dos angulos), con caras planas y nitidas.
static func _almena(obra: SurfaceTool, r_in: float, r_out: float, y0: float, y1: float, a0: float, a1: float) -> void:
	var pasos: int = 8
	var bisel: float = 0.012
	for k: int in pasos:
		var t0: float = lerpf(a0, a1, float(k) / pasos)
		var t1: float = lerpf(a0, a1, float(k + 1) / pasos)
		var d0: Vector3 = Vector3(cos(t0), 0, sin(t0))
		var d1: Vector3 = Vector3(cos(t1), 0, sin(t1))
		# Cara de fuera, de dentro y de arriba (con un bisel entre la de fuera y la de arriba).
		_cuadro(obra, d0 * r_out + Vector3(0, y0, 0), d1 * r_out + Vector3(0, y0, 0), d1 * r_out + Vector3(0, y1 - bisel, 0),
			d0 * r_out + Vector3(0, y1 - bisel, 0), d0, d1)
		_cuadro(obra, d0 * (r_out - bisel) + Vector3(0, y1, 0), d1 * (r_out - bisel) + Vector3(0, y1, 0),
			d1 * r_out + Vector3(0, y1 - bisel, 0), d0 * r_out + Vector3(0, y1 - bisel, 0), (d0 + Vector3.UP).normalized(),
			(d1 + Vector3.UP).normalized())
		_cuadro(obra, d0 * r_in + Vector3(0, y0, 0), d1 * r_in + Vector3(0, y0, 0), d1 * r_in + Vector3(0, y1, 0),
			d0 * r_in + Vector3(0, y1, 0), -d0, -d1)
		_cuadro(obra, d0 * r_in + Vector3(0, y1, 0), d1 * r_in + Vector3(0, y1, 0), d1 * (r_out - bisel) + Vector3(0, y1, 0),
			d0 * (r_out - bisel) + Vector3(0, y1, 0), Vector3.UP, Vector3.UP)
	for lado: Array in [[a0, -1.0], [a1, 1.0]]:
		var d: Vector3 = Vector3(cos(lado[0]), 0, sin(lado[0]))
		var normal: Vector3 = Vector3(-sin(lado[0]), 0, cos(lado[0])) * float(lado[1])
		## La tapa sigue el mismo perfil que el anillo, bisel incluido: cinco puntos. Con cuatro conservaba la esquina que
		## el bisel le quita al anillo y la malla quedaba abierta en ese borde.
		var tapa: Array[Vector3] = [d * r_in + Vector3(0, y0, 0), d * r_out + Vector3(0, y0, 0),
			d * r_out + Vector3(0, y1 - bisel, 0), d * (r_out - bisel) + Vector3(0, y1, 0), d * r_in + Vector3(0, y1, 0)]
		for k: int in range(1, 4):
			_triangulo(obra, tapa[0], tapa[k], tapa[k + 1], normal, normal, normal)


static func _cuadro(obra: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n0: Vector3, n1: Vector3) -> void:
	_triangulo(obra, a, b, c, n0, n1, n1)
	_triangulo(obra, a, c, d, n0, n1, n0)


## Una forma plana (contorno en x, y) "inflada": cada punto de dentro sube y baja en z segun su distancia al borde,
## con el canto redondo (radio "redondeo") y el grosor que pida "grosor(punto)". Asi la cruz del rey no tiene caras
## planas ni cantos vivos. "paso" es la finura de la malla.
static func _inflar(obra: SurfaceTool, contorno: PackedVector2Array, grosor: Callable, redondeo: float, paso: float,
		donde: Transform3D, tinte: Color) -> void:
	var puntos: PackedVector2Array = []
	var bordes: int = 0
	# El borde, con puntos cada "paso".
	for i: int in contorno.size():
		var a: Vector2 = contorno[i]
		var b: Vector2 = contorno[(i + 1) % contorno.size()]
		var trozos: int = maxi(1, ceili(a.distance_to(b) / paso))
		for k: int in trozos:
			puntos.append(a.lerp(b, float(k) / trozos))
	bordes = puntos.size()
	# Dentro, una rejilla algo movida (asi Delaunay no hace triangulos largos y finos).
	var caja: Rect2 = Rect2(contorno[0], Vector2.ZERO)
	for punto: Vector2 in contorno:
		caja = caja.expand(punto)
	var fila: int = 0
	var y: float = caja.position.y + paso * 0.5
	while y < caja.end.y:
		var x: float = caja.position.x + paso * (0.5 + 0.5 * (fila % 2))
		while x < caja.end.x:
			var punto: Vector2 = Vector2(x, y)
			if Geometry2D.is_point_in_polygon(punto, contorno) and _distancia_al_borde(punto, contorno) > paso * 0.45:
				puntos.append(punto)
			x += paso
		y += paso * 0.866
		fila += 1
	var triangulos: PackedInt32Array = Geometry2D.triangulate_delaunay(puntos)
	## Altura de cada punto: el grosor pedido con el canto redondo. La distancia al borde deja pliegues donde cambia el
	## borde mas cercano (se verian como costillas): se alisa unas cuantas veces con los vecinos, sin tocar el borde.
	var forma: PackedFloat32Array = []
	for i: int in puntos.size():
		if i < bordes:
			forma.append(0.0)
			continue
		var d: float = _distancia_al_borde(puntos[i], contorno)
		var u: float = 1.0 - minf(d / redondeo, 1.0)
		forma.append(sqrt(maxf(0.0, 1.0 - u * u)))
	var vecinos: Array = []
	vecinos.resize(puntos.size())
	for i: int in puntos.size():
		vecinos[i] = PackedInt32Array()
	for k: int in range(0, triangulos.size(), 3):
		for par: Vector2i in [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 0)]:
			var a: int = triangulos[k + par.x]
			var b: int = triangulos[k + par.y]
			if not (vecinos[a] as PackedInt32Array).has(b):
				(vecinos[a] as PackedInt32Array).append(b)
				(vecinos[b] as PackedInt32Array).append(a)
	for _vuelta: int in 6:
		var nueva: PackedFloat32Array = forma.duplicate()
		for i: int in range(bordes, puntos.size()):
			var suma: float = 0.0
			for j: int in vecinos[i]:
				suma += forma[j]
			nueva[i] = lerpf(forma[i], suma / maxf(1.0, (vecinos[i] as PackedInt32Array).size()), 0.6)
		forma = nueva
	var alturas: PackedFloat32Array = []
	for i: int in puntos.size():
		alturas.append(float(grosor.call(puntos[i])) * forma[i])
	# Dos caras (z + y z -) que comparten el borde: indices propios para que generate_normals las suavice.
	var base_indice: int = 0
	for cara: float in [1.0, -1.0]:
		for i: int in puntos.size():
			obra.set_color(tinte)
			obra.set_uv(puntos[i])
			obra.add_vertex(donde * Vector3(puntos[i].x, puntos[i].y, alturas[i] * cara))
		for k: int in range(0, triangulos.size(), 3):
			var a: int = triangulos[k]
			var b: int = triangulos[k + 1]
			var c: int = triangulos[k + 2]
			var medio: Vector2 = (puntos[a] + puntos[b] + puntos[c]) / 3.0
			if not Geometry2D.is_point_in_polygon(medio, contorno):
				continue
			var giro: float = (puntos[b] - puntos[a]).cross(puntos[c] - puntos[a])
			# Cara de delante en sentido horario visto desde fuera (z + o z -).
			if (giro > 0.0) == (cara > 0.0):
				obra.add_index(base_indice + a)
				obra.add_index(base_indice + c)
				obra.add_index(base_indice + b)
			else:
				obra.add_index(base_indice + a)
				obra.add_index(base_indice + b)
				obra.add_index(base_indice + c)
		base_indice += puntos.size()


static func _distancia_al_borde(punto: Vector2, contorno: PackedVector2Array) -> float:
	var minima: float = INF
	for i: int in contorno.size():
		var cerca: Vector2 = Geometry2D.get_closest_point_to_segment(punto, contorno[i], contorno[(i + 1) % contorno.size()])
		minima = minf(minima, punto.distance_to(cerca))
	return minima
