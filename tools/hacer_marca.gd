extends SceneTree
## Saca del icono vectorial la imagen de arranque (la que Godot muestra mientras carga) y el icono .ico que lleva
## el ejecutable de Windows (7 tamanos, de 256 a 16, cada uno dibujado desde el vector para que no salga borroso).
## Uso: godot --headless --path . -s tools/hacer_marca.gd

const TAMANOS: Array[int] = [256, 128, 64, 48, 32, 24, 16]


func _initialize() -> void:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes("res://arte/marca/icono.svg")
	var imagen: Image = Image.new()
	if imagen.load_svg_from_buffer(bytes, 1.0) != OK:
		print("No se pudo leer el icono")
		quit(1)
		return
	imagen.save_png("res://arte/marca/arranque.png")
	print("Hecho: arte/marca/arranque.png ", imagen.get_width(), "x", imagen.get_height())
	if not _hacer_ico(bytes, imagen.get_width()):
		print("No se pudo escribir el .ico")
		quit(1)
		return
	quit(0)


## Formato ICO: cabecera, una ficha de 16 bytes por tamano y los dibujos. El de 256 va como PNG (asi lo pide Windows);
## los demas como mapa de bits de 32 bits, que es lo que leen todos los programas.
func _hacer_ico(bytes: PackedByteArray, ancho_base: int) -> bool:
	var dibujos: Array[PackedByteArray] = []
	for lado: int in TAMANOS:
		var imagen: Image = Image.new()
		if imagen.load_svg_from_buffer(bytes, float(lado) / float(ancho_base)) != OK:
			return false
		imagen.convert(Image.FORMAT_RGBA8)
		if imagen.get_width() != lado or imagen.get_height() != lado:
			imagen.resize(lado, lado, Image.INTERPOLATE_LANCZOS)
		dibujos.append(imagen.save_png_to_buffer() if lado == 256 else _mapa_de_bits(imagen))
	var ico: StreamPeerBuffer = StreamPeerBuffer.new()
	ico.put_u16(0)
	ico.put_u16(1)
	ico.put_u16(TAMANOS.size())
	var desde: int = 6 + 16 * TAMANOS.size()
	for i: int in TAMANOS.size():
		ico.put_u8(TAMANOS[i] % 256)
		ico.put_u8(TAMANOS[i] % 256)
		ico.put_u8(0)
		ico.put_u8(0)
		ico.put_u16(1)
		ico.put_u16(32)
		ico.put_u32(dibujos[i].size())
		ico.put_u32(desde)
		desde += dibujos[i].size()
	for dibujo: PackedByteArray in dibujos:
		ico.put_data(dibujo)
	var archivo: FileAccess = FileAccess.open("res://arte/marca/icono.ico", FileAccess.WRITE)
	if archivo == null:
		return false
	archivo.store_buffer(ico.data_array)
	archivo.close()
	print("Hecho: arte/marca/icono.ico ", ico.data_array.size(), " bytes, tamanos ", TAMANOS)
	return true


## Un dibujo del .ico sin comprimir: filas de abajo arriba en azul-verde-rojo-alfa y, detras, la mascara vacia.
func _mapa_de_bits(imagen: Image) -> PackedByteArray:
	var lado: int = imagen.get_width()
	var salida: StreamPeerBuffer = StreamPeerBuffer.new()
	salida.put_u32(40)
	salida.put_32(lado)
	salida.put_32(lado * 2)
	salida.put_u16(1)
	salida.put_u16(32)
	for _i: int in 6:
		salida.put_u32(0)
	var datos: PackedByteArray = imagen.get_data()
	for y: int in range(lado - 1, -1, -1):
		for x: int in lado:
			var i: int = (y * lado + x) * 4
			salida.put_u8(datos[i + 2])
			salida.put_u8(datos[i + 1])
			salida.put_u8(datos[i])
			salida.put_u8(datos[i + 3])
	var mascara: PackedByteArray = PackedByteArray()
	mascara.resize(ceili(lado / 32.0) * 4 * lado)
	salida.put_data(mascara)
	return salida.data_array
