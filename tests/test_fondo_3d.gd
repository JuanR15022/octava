extends RefCounted
## Ambiente de la vista 3D (0.7.2): en vez de negro, un cuarto (estudio con mesa de madera, sala de piedra con velas),
## elegible en Ajustes junto a «Sin fondo»; con polvo en la luz salvo en calidad baja y en modo sobrio; y el fondo del
## programa que lo acompana. Tambien la nitidez: escala 1, antialias de imagen y texturas con mipmaps.


func _tablero(arbol: SceneTree) -> Tablero3D:
	var tablero: Tablero3D = Tablero3D.new()
	tablero.posicion = Posicion.inicial()
	tablero.lado = 480.0
	arbol.root.add_child(tablero)
	return tablero


func _restaurar() -> void:
	for clave: String in ["fondo_3d", "calidad_3d", "sobrio", "vista_3d"]:
		Ajustes.poner(clave, Ajustes.DEFECTO[clave])


func test_cada_ambiente_pone_su_cuarto_y_sin_fondo_vuelve_al_negro(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol)
	var motivo: String = ""
	Ajustes.poner("calidad_3d", 2)
	for ambiente: String in ["estudio", "sala", "ninguno", "estudio"]:
		Ajustes.poner("fondo_3d", ambiente)
		tablero.aplicar_ajustes()
		var entorno: Environment = tablero._entorno
		var mesa: Material = tablero._mesa.material_override
		if ambiente == "ninguno":
			if entorno.background_mode != Environment.BG_COLOR or entorno.sky != null or tablero._ambiente3d.objetos() != 0:
				motivo = "«Sin fondo» debe dejar el fondo liso de antes, sin objetos"
			elif (mesa as StandardMaterial3D).albedo_texture != null:
				motivo = "«Sin fondo» debe dejar la mesa oscura y lisa de antes"
		else:
			if entorno.background_mode != Environment.BG_SKY or entorno.sky == null:
				motivo = "el ambiente %s debe poner su cuarto de fondo" % ambiente
			elif mesa == null or (mesa as StandardMaterial3D).albedo_texture == null:
				motivo = "el ambiente %s debe vestir la mesa (madera o piedra)" % ambiente
			elif tablero._ambiente3d.objetos() == 0:
				motivo = "el ambiente %s no puso nada sobre la mesa" % ambiente
			elif (ambiente == "sala") != (tablero._ambiente3d.velas() > 0):
				motivo = "las velas son de la sala de piedra y solo de ella (%s)" % ambiente
		if not motivo.is_empty():
			break
	_restaurar()
	tablero.queue_free()
	return motivo


func test_polvo_segun_calidad_y_modo_sobrio(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol)
	var motivo: String = ""
	Ajustes.poner("fondo_3d", "sala")
	var motas: Array[int] = []
	for nivel: int in 4:
		Ajustes.poner("calidad_3d", nivel)
		tablero.aplicar_ajustes()
		var polvo: GPUParticles3D = tablero._ambiente3d.get_node_or_null("motas") as GPUParticles3D
		motas.append(polvo.amount if polvo != null else 0)
	if motas[0] != 0 or motas[1] <= 0 or motas[3] < motas[1]:
		motivo = "polvo en la luz: nada en baja, poco en media y no menos en ultra (%s)" % [motas]
	if motivo.is_empty() and not tablero._ambiente3d.is_processing():
		motivo = "las llamas de las velas deben temblar"
	Ajustes.poner("sobrio", true)
	tablero.aplicar_ajustes()
	if motivo.is_empty() and (tablero._ambiente3d.get_node_or_null("motas") != null or tablero._ambiente3d.is_processing()):
		motivo = "en modo sobrio no hay polvo ni llamas que tiemblen"
	if motivo.is_empty() and (tablero._ambiente3d.velas() == 0 or tablero._ambiente3d.objetos() == 0):
		motivo = "en modo sobrio las velas siguen en la mesa (quietas)"
	_restaurar()
	tablero.queue_free()
	return motivo


func test_ajuste_desconocido_es_el_primer_ambiente(_arbol: SceneTree) -> String:
	Ajustes.poner("fondo_3d", "playa")
	var cual: String = Fondo3D.elegido()
	_restaurar()
	if cual != Fondo3D.AMBIENTES[0]:
		return "un ambiente que no existe debe caer en el primero, no en %s" % cual
	if Fondo3D.AMBIENTES.size() < 3 or not "ninguno" in Fondo3D.AMBIENTES:
		return "debe haber al menos dos ambientes y «Sin fondo»"
	for ambiente: String in Fondo3D.AMBIENTES:
		if tr("FONDO_3D_" + ambiente.to_upper()) == "FONDO_3D_" + ambiente.to_upper():
			return "falta el texto del ambiente %s" % ambiente
	return ""


func test_el_fondo_del_programa_acompana_solo_en_3d_con_ambiente(_arbol: SceneTree) -> String:
	var motivo: String = ""
	Ajustes.poner("vista_3d", false)
	Ajustes.poner("fondo_3d", "estudio")
	if not Fondo3D.telon().is_empty():
		motivo = "con el tablero en 2D el fondo del programa es el de siempre"
	Ajustes.poner("vista_3d", true)
	var telon: Dictionary = Fondo3D.telon()
	if motivo.is_empty() and (not telon.get("mesa") is Texture2D or float(telon.get("mezcla", 0.0)) <= 0.0):
		motivo = "en 3D con ambiente, el fondo del programa lleva la mesa del ambiente"
	Ajustes.poner("fondo_3d", "ninguno")
	if motivo.is_empty() and not Fondo3D.telon().is_empty():
		motivo = "con «Sin fondo» el fondo del programa es el de siempre"
	_restaurar()
	return motivo


func test_la_luz_del_fondo_se_centra_en_el_tablero(_arbol: SceneTree) -> String:
	var pintura: ShaderMaterial = ShaderMaterial.new()
	pintura.shader = load("res://src/ui/fondo.gdshader")
	Fondo3D.enfocar(pintura, Rect2(800, 100, 600, 600), Vector2(1600, 900))
	var centro: Vector2 = pintura.get_shader_parameter("centro")
	if not centro.is_equal_approx(Vector2(1100.0 / 1600.0, 400.0 / 900.0)):
		return "el centro de la luz debe ser el de la imagen 3D, no %s" % centro
	if not is_equal_approx(float(pintura.get_shader_parameter("radio")), 300.0 / 900.0):
		return "el radio de la luz debe ser medio lado de la imagen 3D"
	Fondo3D.enfocar(pintura, Rect2(), Vector2(1600, 900))
	if not (pintura.get_shader_parameter("centro") as Vector2).is_equal_approx(centro):
		return "una imagen sin tamano no mueve la luz"
	return ""


func test_el_tablero_anota_donde_esta_su_imagen(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol)
	tablero.position = Vector2(120, 40)
	Fondo3D.foco = Rect2()
	await arbol.process_frame
	await arbol.process_frame
	var foco: Rect2 = Fondo3D.foco
	tablero.queue_free()
	if foco.size.y < 400.0 or not foco.has_point(Vector2(120 + 240, 40 + 240)):
		return "el tablero 3D debe anotar donde esta su imagen (%s)" % foco
	return ""


func test_nitidez_escala_entera_antialias_y_mipmaps(arbol: SceneTree) -> String:
	var tablero: Tablero3D = _tablero(arbol)
	var motivo: String = ""
	for nivel: int in 4:
		Ajustes.poner("calidad_3d", nivel)
		tablero.aplicar_ajustes()
		var vista: SubViewport = tablero._vista
		if not is_equal_approx(vista.scaling_3d_scale, 1.0):
			motivo = "la calidad %d dibuja el 3D a menos pixeles que la pantalla (se ve en bloques)" % nivel
		elif vista.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED:
			motivo = "la calidad %d no tiene antialias de imagen" % nivel
		elif nivel >= 1 and vista.msaa_3d == Viewport.MSAA_DISABLED:
			motivo = "desde calidad media los bordes de las piezas llevan MSAA"
		elif vista.anisotropic_filtering_level < Viewport.ANISOTROPY_4X:
			motivo = "la calidad %d no filtra las texturas vistas de canto" % nivel
		if not motivo.is_empty():
			break
	_restaurar()
	tablero.queue_free()
	if not motivo.is_empty():
		return motivo
	for ruta: String in ["res://arte/piezas3d/relieve.jpg", "res://arte/piezas3d/ao.jpg", "res://arte/fondos/estudio_mesa_color.jpg",
			"res://arte/fondos/sala_mesa_color.jpg", "res://arte/fondos/estudio_mesa_relieve.jpg", "res://arte/fondos/sala_mesa_relieve.jpg"]:
		var textura: Texture2D = load(ruta)
		if textura == null or not textura.get_image().has_mipmaps():
			return "la textura %s debe traer mipmaps (sin ellos chispea a lo lejos)" % ruta
	## Los cortes que el tablero pinta por sombreador (casillas, filete, marcas) se suavizan con el ancho del pixel.
	for ruta: String in ["res://src/ui/vista3d/tablero_3d.gdshader", "res://src/ui/vista3d/casillas_3d.gdshader"]:
		if not "fwidth" in (load(ruta) as Shader).code:
			return "el sombreador %s debe suavizar sus cortes (fwidth)" % ruta
	return ""


## 0.8.1: junto a la imagen 3D, el fondo del programa prolonga el color de su borde (en «Sala de piedra» el tono fijo no
## empataba y se adivinaba el corte). El tablero anota su copia reducida, el fondo sabe donde esta la imagen y, al irse el
## tablero, deja de prolongarla.
func test_el_fondo_prolonga_el_borde_de_la_imagen_3d(arbol: SceneTree) -> String:
	var pintura: ShaderMaterial = ShaderMaterial.new()
	pintura.shader = load("res://src/ui/fondo.gdshader")
	Fondo3D.enfocar(pintura, Rect2(800, 90, 600, 720), Vector2(1600, 900))
	var caja: Vector4 = pintura.get_shader_parameter("caja")
	if not caja.is_equal_approx(Vector4(0.5, 0.1, 0.375, 0.8)):
		return "el fondo debe saber donde esta la imagen 3D en la pantalla (%s)" % caja
	Fondo3D.imagen = null
	var tablero: Tablero3D = _tablero(arbol)
	await arbol.process_frame
	await arbol.process_frame
	var imagen: Texture2D = Fondo3D.imagen
	if imagen == null or imagen != tablero._reduccion.get_texture():
		tablero.queue_free()
		return "el tablero 3D debe anotar su imagen reducida para el fondo"
	if imagen.get_size().x > 128.0:
		tablero.queue_free()
		return "el fondo debe leer una copia pequena y promediada, no la imagen grande (dejaba rayas)"
	Fondo3D.prolongar(pintura, imagen)
	if float(pintura.get_shader_parameter("con_imagen")) != 1.0 or pintura.get_shader_parameter("imagen") != imagen:
		tablero.queue_free()
		return "el fondo debe recibir la imagen que prolonga"
	tablero.queue_free()
	await arbol.process_frame
	if Fondo3D.imagen != null:
		return "al irse el tablero, el fondo deja de prolongar su imagen"
	Fondo3D.prolongar(pintura, null)
	if float(pintura.get_shader_parameter("con_imagen")) != 0.0:
		return "sin imagen, el fondo es solo el del ambiente"
	return ""
