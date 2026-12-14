extends RefCounted
## El codificador de GIF propio: lo que se escribe se vuelve a leer aqui con un lector hecho aparte y debe dar
## los mismos cuadros.


## Lector minimo de GIF para la prueba: devuelve {"ancho", "alto", "cuadros": [imagenes RGB8], "duraciones", "repite"}.
func _leer(datos: PackedByteArray) -> Dictionary:
	if datos.size() < 13 or datos.slice(0, 6).get_string_from_ascii() != "GIF89a":
		return {}
	var ancho: int = datos[6] | (datos[7] << 8)
	var alto: int = datos[8] | (datos[9] << 8)
	if datos[10] != 0xF7:
		return {}
	var paleta: PackedByteArray = datos.slice(13, 13 + 768)
	var i: int = 13 + 768
	var lienzo: PackedByteArray = PackedByteArray()
	lienzo.resize(ancho * alto * 3)
	var cuadros: Array[Image] = []
	var duraciones: PackedInt32Array = PackedInt32Array()
	var repite: bool = false
	var duracion: int = 0
	while i < datos.size():
		var marca: int = datos[i]
		if marca == 0x3B:
			return {"ancho": ancho, "alto": alto, "cuadros": cuadros, "duraciones": duraciones, "repite": repite}
		if marca == 0x21:
			if datos[i + 1] == 0xF9:
				duracion = datos[i + 4] | (datos[i + 5] << 8)
			elif datos[i + 1] == 0xFF:
				repite = true
			i += 2
			while datos[i] != 0:
				i += datos[i] + 1
			i += 1
		elif marca == 0x2C:
			var x0: int = datos[i + 1] | (datos[i + 2] << 8)
			var y0: int = datos[i + 3] | (datos[i + 4] << 8)
			var w: int = datos[i + 5] | (datos[i + 6] << 8)
			var h: int = datos[i + 7] | (datos[i + 8] << 8)
			var minimo: int = datos[i + 10]
			i += 11
			var flujo: PackedByteArray = PackedByteArray()
			while datos[i] != 0:
				flujo.append_array(datos.slice(i + 1, i + 1 + datos[i]))
				i += datos[i] + 1
			i += 1
			var indices: PackedByteArray = _descomprimir(flujo, minimo)
			if indices.size() != w * h or x0 + w > ancho or y0 + h > alto:
				return {}
			for n: int in indices.size():
				var destino: int = ((y0 + n / w) * ancho + x0 + n % w) * 3
				for canal: int in 3:
					lienzo[destino + canal] = paleta[indices[n] * 3 + canal]
			cuadros.append(Image.create_from_data(ancho, alto, false, Image.FORMAT_RGB8, lienzo))
			duraciones.append(duracion)
		else:
			return {}
	return {}


func _descomprimir(flujo: PackedByteArray, minimo: int) -> PackedByteArray:
	var limpiar: int = 1 << minimo
	var fin: int = limpiar + 1
	var salida: PackedByteArray = PackedByteArray()
	var tabla: Array[PackedByteArray] = []
	var bits: int = minimo + 1
	var acumulado: int = 0
	var cuantos: int = 0
	var previo: int = -1
	var posicion: int = 0
	while true:
		while cuantos < bits:
			if posicion >= flujo.size():
				return salida
			acumulado |= flujo[posicion] << cuantos
			cuantos += 8
			posicion += 1
		var codigo: int = acumulado & ((1 << bits) - 1)
		acumulado >>= bits
		cuantos -= bits
		if codigo == limpiar:
			tabla.clear()
			for n: int in limpiar + 2:
				tabla.append(PackedByteArray([n & 0xFF]))
			bits = minimo + 1
			previo = -1
			continue
		if codigo == fin:
			return salida
		var entrada: PackedByteArray
		if codigo < tabla.size():
			entrada = tabla[codigo]
		elif codigo == tabla.size() and previo >= 0:
			entrada = tabla[previo].duplicate()
			entrada.append(tabla[previo][0])
		else:
			return PackedByteArray()
		salida.append_array(entrada)
		if previo >= 0 and tabla.size() < 4096:
			var nueva: PackedByteArray = tabla[previo].duplicate()
			nueva.append(entrada[0])
			tabla.append(nueva)
			if tabla.size() == (1 << bits) and bits < 12:
				bits += 1
		previo = codigo
	return salida


## Un cuadro de pocos colores "redondos" (los que la paleta guarda sin perder nada) con un cuadrado en (x, y).
func _cuadro(x: int, y: int) -> Image:
	var imagen: Image = Image.create(64, 48, false, Image.FORMAT_RGB8)
	for fila: int in 48:
		for columna: int in 64:
			imagen.set_pixel(columna, fila, Color8(132, 66, 33) if (columna / 8 + fila / 8) % 2 == 0 else Color8(255, 222, 173))
	imagen.fill_rect(Rect2i(x, y, 10, 10), Color8(0, 0, 0))
	imagen.fill_rect(Rect2i(x + 2, y + 2, 6, 6), Color8(255, 255, 255))
	return imagen


func test_lo_escrito_se_lee_igual(_arbol: SceneTree) -> String:
	var originales: Array[Image] = [_cuadro(2, 2), _cuadro(20, 2), _cuadro(20, 2), _cuadro(40, 30), _cuadro(2, 36)]
	var datos: PackedByteArray = Gif.codificar(originales, 8)
	var leido: Dictionary = _leer(datos)
	if leido.is_empty():
		return "el archivo no se pudo leer de vuelta (%d bytes)" % datos.size()
	if int(leido["ancho"]) != 64 or int(leido["alto"]) != 48 or not bool(leido["repite"]):
		return "tamano o repeticion mal escritos"
	var cuadros: Array = leido["cuadros"]
	if cuadros.size() != 5 or (leido["duraciones"] as PackedInt32Array) != PackedInt32Array([8, 8, 8, 8, 8]):
		return "deben salir los 5 cuadros con su duracion: %d" % cuadros.size()
	for n: int in 5:
		if (cuadros[n] as Image).get_data() != originales[n].get_data():
			return "el cuadro %d no volvio igual" % n
	return ""


func test_solo_se_guarda_lo_que_cambia(_arbol: SceneTree) -> String:
	var gif: Gif = Gif.new()
	if not gif.empezar(64, 48, [_cuadro(2, 2)]):
		return "no empezo"
	gif.agregar(_cuadro(2, 2), 10)
	var uno: int = gif.cerrar().size()
	gif.empezar(64, 48, [_cuadro(2, 2)])
	gif.agregar(_cuadro(2, 2), 10)
	gif.agregar(_cuadro(2, 2), 10)
	gif.agregar(_cuadro(3, 2), 10)
	var tres: int = gif.cerrar().size()
	# Un cuadro repetido y uno que apenas se mueve deben costar mucho menos que otro cuadro entero.
	if tres - uno > 160:
		return "los cuadros que casi no cambian deben ocupar poco: %d bytes de mas" % (tres - uno)
	if gif.agregar(_cuadro(2, 2), 10):
		return "despues de cerrar no se puede agregar"
	gif.empezar(64, 48, [_cuadro(2, 2)])
	if gif.agregar(Image.create(10, 10, false, Image.FORMAT_RGB8), 10):
		return "una imagen de otro tamano se rechaza"
	return ""


func test_muchos_colores_y_tabla_llena(_arbol: SceneTree) -> String:
	# Un degradado con ruido fijo: muchos mas de 256 colores y datos que llenan la tabla LZW (4096 codigos).
	var imagen: Image = Image.create(160, 120, false, Image.FORMAT_RGB8)
	var semilla: int = 12345
	for fila: int in 120:
		for columna: int in 160:
			semilla = (semilla * 1103515245 + 12345) & 0x7FFFFFFF
			var ruido: int = (semilla >> 16) & 31
			imagen.set_pixel(columna, fila, Color8(mini(255, columna + ruido), mini(255, fila * 2 + ruido), (columna + fila) & 255))
	var datos: PackedByteArray = Gif.codificar([imagen], 5)
	var leido: Dictionary = _leer(datos)
	if leido.is_empty() or (leido["cuadros"] as Array).size() != 1:
		return "no se pudo leer el GIF de muchos colores"
	var vuelta: PackedByteArray = ((leido["cuadros"] as Array)[0] as Image).get_data()
	var original: PackedByteArray = imagen.get_data()
	var error: int = 0
	for i: int in original.size():
		error += absi(int(original[i]) - int(vuelta[i]))
	var medio: float = float(error) / original.size()
	if medio > 14.0:
		return "con 256 colores el error medio por canal debe ser chico: %.1f" % medio
	return ""
