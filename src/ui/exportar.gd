class_name Exportar
extends RefCounted
## Sacar cosas del programa a archivos que el jugador pueda compartir: la imagen de la tarjeta y el GIF del momento.
## Van a Imagenes/OCTAVA. En las pruebas y en las capturas automaticas (carpeta de datos aislada) nunca se toca
## la carpeta real del jugador: todo queda dentro de la carpeta de datos de la prueba.

## Si no esta vacia, se exporta ahi (lo usan las capturas automaticas).
static var carpeta_forzada: String = ""


static func carpeta() -> String:
	if not carpeta_forzada.is_empty():
		return carpeta_forzada
	var propia: String = ProjectSettings.globalize_path("user://exportado")
	if "/logs/appdata/" in OS.get_user_data_dir().replace("\\", "/"):
		return propia
	var imagenes: String = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	return imagenes.path_join("OCTAVA") if not imagenes.is_empty() else propia


## Sin pantalla (pruebas en modo sin ventana) no hay nada que fotografiar.
static func puede_dibujar() -> bool:
	return DisplayServer.get_name() != "headless"


## Escribe el archivo en la carpeta de exportados. Devuelve la ruta, o "" si el disco no dejo.
static func guardar(datos: PackedByteArray, nombre: String) -> String:
	if datos.is_empty() or nombre.is_empty():
		return ""
	var destino: String = carpeta()
	DirAccess.make_dir_recursive_absolute(destino)
	var ruta: String = destino.path_join(nombre)
	var archivo: FileAccess = FileAccess.open(ruta, FileAccess.WRITE)
	if archivo == null:
		return ""
	archivo.store_buffer(datos)
	archivo.close()
	return ruta


## Dibuja la tarjeta fuera de la pantalla, a su tamano real, y devuelve la imagen (null si no se pudo).
## "anfitrion": un nodo que este en el arbol; la vista temporal cuelga de el y se borra al terminar.
static func foto_de_tarjeta(anfitrion: Node, tarjeta: Dictionary) -> Image:
	if not puede_dibujar() or anfitrion == null or not anfitrion.is_inside_tree():
		return null
	var arbol: SceneTree = anfitrion.get_tree()
	var vista: SubViewport = SubViewport.new()
	vista.size = Vector2i(TarjetaVista.TAMANO)
	vista.transparent_bg = false
	vista.msaa_2d = Viewport.MSAA_4X
	vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var fondo: ColorRect = ColorRect.new()
	fondo.color = Estilo.FONDO
	fondo.size = TarjetaVista.TAMANO
	vista.add_child(fondo)
	var dibujo: TarjetaVista = TarjetaVista.new()
	dibujo.mostrar(tarjeta)
	vista.add_child(dibujo)
	anfitrion.add_child(vista)
	for _cuadro: int in 3:
		await arbol.process_frame
	await RenderingServer.frame_post_draw
	# Si mientras tanto cerraron la pantalla, la vista ya no existe.
	if not is_instance_valid(vista):
		return null
	var imagen: Image = vista.get_texture().get_image()
	vista.queue_free()
	return imagen
