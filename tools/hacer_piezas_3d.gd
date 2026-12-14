extends SceneTree
## Saca del juego de ajedrez CC0 de Poly Haven (arte/piezas3d/fuente/, ver LICENCIAS.md alli) la malla de cada pieza y
## la deja lista para la vista 3D: a la escala de Piezas3D (casillas), con la base en y = 0, mirando a +X, con color de
## vertice de madera y tangentes (para su mapa de relieve). Solo geometria: los materiales siguen siendo los nuestros.
## Deja tambien las dos texturas que usa el sombreador de las piezas: relieve.jpg (el mapa de normales del modelo, tal
## cual) y ao.jpg (la sombra de los huecos: el canal rojo de su mapa "arm").
## Uso: godot --headless --path . -s tools/hacer_piezas_3d.gd
## Se corre una vez (o si cambia la fuente); el resultado (arte/piezas3d/*.res y *.jpg) va en el repositorio.

const FUENTE: String = "res://arte/piezas3d/fuente/chess_set_1k.gltf"
const DESTINO: String = "res://arte/piezas3d/"
## nodo del glTF -> [archivo, alto que debe tener en casillas]
const CARPETA_FUENTE: String = "res://arte/piezas3d/fuente/"
## Alto del caballo en casillas; todo el juego va a esa misma escala, asi conserva sus proporciones.
const ALTO_CABALLO: float = 1.25
const NODO_CABALLO: String = "piece_knight_white_01"
## nodo del glTF -> archivo
const PIEZAS: Dictionary = {
	"piece_pawn_white_01": "peon",
	"piece_knight_white_01": "caballo",
	"piece_bishop_white_01": "alfil",
	"piece_rook_white_01": "torre",
	"piece_queen_white": "dama",
	"piece_king_white": "rey",
}


func _initialize() -> void:
	var documento: GLTFDocument = GLTFDocument.new()
	var estado: GLTFState = GLTFState.new()
	estado.handle_binary_image = GLTFState.HANDLE_BINARY_DISCARD_TEXTURES
	var error: Error = documento.append_from_file(ProjectSettings.globalize_path(FUENTE), estado)
	if error != OK:
		printerr("PIEZAS3D FALLA: no se pudo leer ", FUENTE, " (", error_string(error), ")")
		quit(1)
		return
	var escena: Node = documento.generate_scene(estado)
	var caballo: Mesh = _malla_de(escena.find_child(NODO_CABALLO, true, false))
	if caballo == null:
		printerr("PIEZAS3D FALLA: no esta ", NODO_CABALLO)
		quit(1)
		return
	var escala: float = ALTO_CABALLO / caballo.get_aabb().end.y
	for nombre: String in PIEZAS:
		var nodo: Node = escena.find_child(nombre, true, false)
		var malla: Mesh = _malla_de(nodo)
		if malla == null:
			printerr("PIEZAS3D FALLA: no esta ", nombre)
			quit(1)
			return
		var salida: ArrayMesh = _convertir(malla, escala)
		var ruta: String = DESTINO + str(PIEZAS[nombre]) + ".res"
		error = ResourceSaver.save(salida, ruta, ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			printerr("PIEZAS3D FALLA: no se pudo guardar ", ruta)
			quit(1)
			return
		var caja: AABB = salida.get_aabb()
		print("Pieza 3D: %s  triangulos %d  caja %s .. %s" % [ruta, _triangulos(salida), caja.position, caja.end])
	escena.free()
	if not _texturas():
		quit(1)
		return
	print("PIEZAS3D OK")
	quit(0)


func _texturas() -> bool:
	var relieve: PackedByteArray = FileAccess.get_file_as_bytes(CARPETA_FUENTE + "chess_set_pieces_white_nor_gl_1k.jpg")
	## (Primero se comprueba el original: abrir el destino para escribir ya lo vacia.)
	var copia: FileAccess = null if relieve.is_empty() else FileAccess.open(DESTINO + "relieve.jpg", FileAccess.WRITE)
	if copia == null:
		printerr("PIEZAS3D FALLA: no se pudo copiar el mapa de relieve")
		return false
	copia.store_buffer(relieve)
	copia.close()
	var arm: Image = Image.load_from_file(ProjectSettings.globalize_path(CARPETA_FUENTE + "chess_set_pieces_white_arm_1k.jpg"))
	if arm == null:
		printerr("PIEZAS3D FALLA: no se pudo leer el mapa arm")
		return false
	var ao: Image = Image.create(arm.get_width(), arm.get_height(), false, Image.FORMAT_RGB8)
	for y: int in arm.get_height():
		for x: int in arm.get_width():
			var hueco: float = arm.get_pixel(x, y).r
			ao.set_pixel(x, y, Color(hueco, hueco, hueco))
	if ao.save_jpg(ProjectSettings.globalize_path(DESTINO + "ao.jpg"), 0.88) != OK:
		printerr("PIEZAS3D FALLA: no se pudo guardar ao.jpg")
		return false
	print("Texturas: relieve.jpg y ao.jpg")
	return true


func _malla_de(nodo: Node) -> Mesh:
	if nodo is MeshInstance3D:
		return (nodo as MeshInstance3D).mesh
	if nodo is ImporterMeshInstance3D:
		return (nodo as ImporterMeshInstance3D).mesh.get_mesh()
	return null


func _triangulos(malla: ArrayMesh) -> int:
	var total: int = 0
	for s: int in malla.get_surface_count():
		total += (malla.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return total


## El modelo mira a +Z; nuestras piezas, a +X. Un giro de un cuarto de vuelta y la escala.
func _convertir(malla: Mesh, escala: float) -> ArrayMesh:
	var giro: Basis = Basis(Vector3.UP, PI * 0.5)
	var salida: ArrayMesh = ArrayMesh.new()
	## Las superficies de una pieza (el alfil trae su ranura aparte) se juntan en una: un solo material, un solo dibujo.
	var obra: SurfaceTool = SurfaceTool.new()
	obra.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base: int = 0
	var suelo: float = INF
	for s: int in malla.get_surface_count():
		for v: Vector3 in malla.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			suelo = minf(suelo, v.y)
	for s: int in malla.get_surface_count():
		var datos: Array = malla.surface_get_arrays(s)
		var vertices: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
		var normales: PackedVector3Array = datos[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = datos[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = datos[Mesh.ARRAY_INDEX]
		for i: int in vertices.size():
			## El color de vertice de "madera normal" de Piezas3D (no se nombra la clase: este guion corre antes que los autoloads).
			obra.set_color(Color(1, 0, 0, 1))
			obra.set_normal(giro * normales[i])
			obra.set_uv(uvs[i])
			obra.add_vertex(giro * ((vertices[i] - Vector3(0, suelo, 0)) * escala))
		for i: int in indices:
			obra.add_index(base + i)
		base += vertices.size()
	obra.generate_tangents()
	obra.commit(salida)
	return salida
