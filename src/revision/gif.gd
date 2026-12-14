class_name Gif
extends RefCounted
## Codificador propio de GIF animado (GIF89a, compresion LZW), escrito desde la especificacion publica del formato:
## sin bibliotecas ni codigo de terceros. Una sola paleta de 256 colores para toda la animacion, sacada de unos
## cuadros de muestra, y de cada cuadro solo se guarda el rectangulo que cambio respecto al anterior.
## Uso: empezar(ancho, alto, muestras) -> agregar(imagen, centesimas) por cada cuadro -> cerrar().

const COLORES: int = 256
## Cuantos puntos se miran, como mucho, para elegir la paleta.
const MUESTRAS: int = 60000

var ancho: int = 0
var alto: int = 0
var cuadros: int = 0
## 256 colores seguidos: rojo, verde y azul de cada uno.
var paleta: PackedByteArray = PackedByteArray()
var _cache: PackedInt32Array = PackedInt32Array()
var _salida: PackedByteArray = PackedByteArray()
var _rgb_previo: PackedByteArray = PackedByteArray()
var _indices: PackedByteArray = PackedByteArray()
# Estado del empaquetado de codigos LZW (bits sueltos que aun no llenan un byte).
var _flujo: PackedByteArray = PackedByteArray()
var _acumulado: int = 0
var _bits_acumulados: int = 0


## Todo de una vez: una lista de imagenes del mismo tamano y cuanto dura cada cuadro. Vacio si algo no cuadra.
static func codificar(imagenes: Array[Image], centesimas: int) -> PackedByteArray:
	if imagenes.is_empty():
		return PackedByteArray()
	var gif: Gif = Gif.new()
	var muestras: Array[Image] = [imagenes[0], imagenes[imagenes.size() / 2], imagenes[imagenes.size() - 1]]
	if not gif.empezar(imagenes[0].get_width(), imagenes[0].get_height(), muestras):
		return PackedByteArray()
	for imagen: Image in imagenes:
		if not gif.agregar(imagen, centesimas):
			return PackedByteArray()
	return gif.cerrar()


## Prepara la paleta con unos cuadros de muestra y escribe la cabecera.
func empezar(ancho_px: int, alto_px: int, muestras: Array[Image]) -> bool:
	if ancho_px < 1 or alto_px < 1 or ancho_px > 65535 or alto_px > 65535 or muestras.is_empty():
		return false
	ancho = ancho_px
	alto = alto_px
	cuadros = 0
	_elegir_paleta(muestras)
	_cache = PackedInt32Array()
	_cache.resize(32768)
	_cache.fill(-1)
	_rgb_previo = PackedByteArray()
	_indices = PackedByteArray()
	_indices.resize(ancho * alto)
	_salida = "GIF89a".to_ascii_buffer()
	_palabra(ancho)
	_palabra(alto)
	# Paleta global de 256 colores, 8 bits por canal; color de fondo 0; sin proporcion de punto.
	_salida.append_array(PackedByteArray([0xF7, 0, 0]))
	_salida.append_array(paleta)
	# Extension de aplicacion: repetir sin fin.
	_salida.append_array(PackedByteArray([0x21, 0xFF, 0x0B]))
	_salida.append_array("NETSCAPE2.0".to_ascii_buffer())
	_salida.append_array(PackedByteArray([0x03, 0x01, 0, 0, 0]))
	return true


## Anade un cuadro que dura "centesimas" de segundo. Falso si la imagen no es del tamano del GIF.
func agregar(imagen: Image, centesimas: int) -> bool:
	if imagen == null or imagen.get_width() != ancho or imagen.get_height() != alto or _salida.is_empty():
		return false
	var copia: Image = imagen
	if imagen.get_format() != Image.FORMAT_RGB8:
		copia = imagen.duplicate()
		copia.convert(Image.FORMAT_RGB8)
	var rgb: PackedByteArray = copia.get_data()
	var zona: Rect2i = Rect2i(0, 0, ancho, alto) if cuadros == 0 else _zona_cambiada(rgb)
	# Si nada cambio, igual hace falta un cuadro para que el tiempo pase: un solo punto, el de la esquina.
	if zona.size.x <= 0 or zona.size.y <= 0:
		zona = Rect2i(0, 0, 1, 1)
	var trozo: PackedByteArray = _cuantizar(rgb, zona)
	_rgb_previo = rgb
	# Control grafico: dejar el cuadro puesto (lo siguiente se pinta encima), con su duracion.
	_salida.append_array(PackedByteArray([0x21, 0xF9, 0x04, 0x04]))
	_palabra(clampi(centesimas, 2, 65535))
	_salida.append_array(PackedByteArray([0, 0]))
	# Descriptor de imagen: donde va el rectangulo y su tamano; sin paleta propia ni entrelazado.
	_salida.append(0x2C)
	_palabra(zona.position.x)
	_palabra(zona.position.y)
	_palabra(zona.size.x)
	_palabra(zona.size.y)
	_salida.append(0)
	_salida.append(8)
	var comprimido: PackedByteArray = _lzw(trozo)
	var desde: int = 0
	while desde < comprimido.size():
		var largo: int = mini(255, comprimido.size() - desde)
		_salida.append(largo)
		_salida.append_array(comprimido.slice(desde, desde + largo))
		desde += largo
	_salida.append(0)
	cuadros += 1
	return true


## Cierra el archivo y lo devuelve. Despues de esto hay que empezar() de nuevo para otro GIF.
func cerrar() -> PackedByteArray:
	if _salida.is_empty():
		return PackedByteArray()
	_salida.append(0x3B)
	var listo: PackedByteArray = _salida
	_salida = PackedByteArray()
	return listo


## El color de la paleta mas parecido a ese (cada canal de 0 a 255).
func indice_de(rojo: int, verde: int, azul: int) -> int:
	var clave: int = ((rojo >> 3) << 10) | ((verde >> 3) << 5) | (azul >> 3)
	var hallado: int = _cache[clave]
	if hallado < 0:
		hallado = _mas_cercano(clave)
		_cache[clave] = hallado
	return hallado


func _palabra(valor: int) -> void:
	_salida.append(valor & 0xFF)
	_salida.append((valor >> 8) & 0xFF)


# --- Paleta ---------------------------------------------------------------------------------------------------------

## De 5 bits (0 a 31) a 8 bits (0 a 255), repartiendo bien los extremos.
static func _ocho(cinco: int) -> int:
	return (cinco << 3) | (cinco >> 2)


## Elige los 256 colores por "corte de la mediana": se parte una y otra vez la caja de colores mas larga por donde
## deja la mitad de los puntos a cada lado.
func _elegir_paleta(muestras: Array[Image]) -> void:
	var cuenta: Dictionary = {}
	for muestra: Image in muestras:
		var copia: Image = muestra
		if muestra.get_format() != Image.FORMAT_RGB8:
			copia = muestra.duplicate()
			copia.convert(Image.FORMAT_RGB8)
		var datos: PackedByteArray = copia.get_data()
		var puntos: int = datos.size() / 3
		var paso: int = maxi(1, puntos * muestras.size() / MUESTRAS)
		var i: int = 0
		while i < puntos:
			var clave: int = ((datos[i * 3] >> 3) << 10) | ((datos[i * 3 + 1] >> 3) << 5) | (datos[i * 3 + 2] >> 3)
			cuenta[clave] = int(cuenta.get(clave, 0)) + 1
			i += paso
	var cajas: Array[Dictionary] = [_caja(PackedInt32Array(cuenta.keys()), cuenta)]
	while cajas.size() < COLORES:
		var elegida: int = -1
		for n: int in cajas.size():
			if int(cajas[n]["rango"]) > 0 and (elegida < 0 or int(cajas[n]["rango"]) > int(cajas[elegida]["rango"]) \
					or (int(cajas[n]["rango"]) == int(cajas[elegida]["rango"]) and int(cajas[n]["puntos"]) > int(cajas[elegida]["puntos"]))):
				elegida = n
		if elegida < 0:
			break
		var caja: Dictionary = cajas[elegida]
		var desplazamiento: int = int(caja["canal"]) * 5
		var claves: Array = Array(caja["claves"] as PackedInt32Array)
		claves.sort_custom(func(a: int, b: int) -> bool:
			var ca: int = (a >> desplazamiento) & 31
			var cb: int = (b >> desplazamiento) & 31
			return ca < cb or (ca == cb and a < b))
		var mitad: int = int(caja["puntos"]) / 2
		var suma: int = 0
		var corte: int = 1
		for n: int in claves.size():
			suma += int(cuenta[claves[n]])
			if suma >= mitad:
				corte = clampi(n + 1, 1, claves.size() - 1)
				break
		cajas[elegida] = _caja(PackedInt32Array(claves.slice(0, corte)), cuenta)
		cajas.append(_caja(PackedInt32Array(claves.slice(corte)), cuenta))
	paleta = PackedByteArray()
	paleta.resize(COLORES * 3)
	paleta.fill(0)
	for n: int in cajas.size():
		var total: int = maxi(1, int(cajas[n]["puntos"]))
		var sumas: Array[int] = [0, 0, 0]
		for clave: int in (cajas[n]["claves"] as PackedInt32Array):
			var peso: int = int(cuenta[clave])
			sumas[0] += _ocho((clave >> 10) & 31) * peso
			sumas[1] += _ocho((clave >> 5) & 31) * peso
			sumas[2] += _ocho(clave & 31) * peso
		for canal: int in 3:
			paleta[n * 3 + canal] = clampi(roundi(float(sumas[canal]) / total), 0, 255)


## Una caja de colores con lo que hace falta para decidir si se parte: cuantos puntos tiene y su canal mas largo.
static func _caja(claves: PackedInt32Array, cuenta: Dictionary) -> Dictionary:
	var minimos: Array[int] = [31, 31, 31]
	var maximos: Array[int] = [0, 0, 0]
	var puntos: int = 0
	for clave: int in claves:
		puntos += int(cuenta[clave])
		for canal: int in 3:
			var valor: int = (clave >> (canal * 5)) & 31
			minimos[canal] = mini(minimos[canal], valor)
			maximos[canal] = maxi(maximos[canal], valor)
	var canal_largo: int = 0
	var rango: int = 0
	if claves.size() > 1:
		for canal: int in 3:
			# El verde (canal 1) se nota mas: en los empates se parte por el.
			var largo: int = maximos[canal] - minimos[canal]
			if largo > rango or (largo == rango and canal == 1):
				rango = largo
				canal_largo = canal
	return {"claves": claves, "puntos": puntos, "rango": rango, "canal": canal_largo}


func _mas_cercano(clave: int) -> int:
	var rojo: int = _ocho((clave >> 10) & 31)
	var verde: int = _ocho((clave >> 5) & 31)
	var azul: int = _ocho(clave & 31)
	var mejor: int = 0
	var menor: int = 1 << 30
	for n: int in COLORES:
		var dr: int = rojo - paleta[n * 3]
		var dv: int = verde - paleta[n * 3 + 1]
		var da: int = azul - paleta[n * 3 + 2]
		# El ojo distingue mejor el verde que el rojo, y el rojo que el azul.
		var distancia: int = dr * dr * 3 + dv * dv * 4 + da * da * 2
		if distancia < menor:
			menor = distancia
			mejor = n
	return mejor


# --- Cuadros --------------------------------------------------------------------------------------------------------

## El rectangulo mas chico que contiene todo lo que cambio respecto al cuadro anterior.
func _zona_cambiada(rgb: PackedByteArray) -> Rect2i:
	var fila: int = ancho * 3
	var arriba: int = -1
	var abajo: int = -1
	for y: int in alto:
		# Comparar la fila entera de una vez es mucho mas rapido que punto por punto.
		if rgb.slice(y * fila, (y + 1) * fila) != _rgb_previo.slice(y * fila, (y + 1) * fila):
			if arriba < 0:
				arriba = y
			abajo = y
	if arriba < 0:
		return Rect2i()
	var izquierda: int = ancho
	var derecha: int = -1
	for y: int in range(arriba, abajo + 1):
		var base: int = y * fila
		var x: int = 0
		while x < izquierda:
			var i: int = base + x * 3
			if rgb[i] != _rgb_previo[i] or rgb[i + 1] != _rgb_previo[i + 1] or rgb[i + 2] != _rgb_previo[i + 2]:
				izquierda = x
				break
			x += 1
		x = ancho - 1
		while x > derecha:
			var i: int = base + x * 3
			if rgb[i] != _rgb_previo[i] or rgb[i + 1] != _rgb_previo[i + 1] or rgb[i + 2] != _rgb_previo[i + 2]:
				derecha = x
				break
			x -= 1
	return Rect2i(izquierda, arriba, derecha - izquierda + 1, abajo - arriba + 1)


## Pasa a indices de la paleta los puntos de ese rectangulo y los devuelve fila por fila.
func _cuantizar(rgb: PackedByteArray, zona: Rect2i) -> PackedByteArray:
	var trozo: PackedByteArray = PackedByteArray()
	trozo.resize(zona.size.x * zona.size.y)
	var n: int = 0
	for y: int in range(zona.position.y, zona.position.y + zona.size.y):
		var i: int = (y * ancho + zona.position.x) * 3
		var destino: int = y * ancho + zona.position.x
		for _x: int in zona.size.x:
			var clave: int = ((rgb[i] >> 3) << 10) | ((rgb[i + 1] >> 3) << 5) | (rgb[i + 2] >> 3)
			var indice: int = _cache[clave]
			if indice < 0:
				indice = _mas_cercano(clave)
				_cache[clave] = indice
			trozo[n] = indice
			_indices[destino] = indice
			i += 3
			n += 1
			destino += 1
	return trozo


# --- LZW ------------------------------------------------------------------------------------------------------------

func _emitir(codigo: int, bits: int) -> void:
	_acumulado |= codigo << _bits_acumulados
	_bits_acumulados += bits
	while _bits_acumulados >= 8:
		_flujo.append(_acumulado & 0xFF)
		_acumulado >>= 8
		_bits_acumulados -= 8


## Compresion LZW de GIF con codigos de 9 a 12 bits. La tabla se vacia (codigo "limpiar") cuando se llena.
func _lzw(indices: PackedByteArray) -> PackedByteArray:
	var limpiar: int = 256
	var fin: int = 257
	var siguiente: int = 258
	var bits: int = 9
	var tabla: Dictionary = {}
	_flujo = PackedByteArray()
	_acumulado = 0
	_bits_acumulados = 0
	_emitir(limpiar, bits)
	if not indices.is_empty():
		var prefijo: int = indices[0]
		for i: int in range(1, indices.size()):
			var punto: int = indices[i]
			var clave: int = (prefijo << 8) | punto
			var hallado: int = tabla.get(clave, -1)
			if hallado >= 0:
				prefijo = hallado
				continue
			_emitir(prefijo, bits)
			if siguiente < 4096:
				tabla[clave] = siguiente
				siguiente += 1
				if siguiente > (1 << bits) and bits < 12:
					bits += 1
			else:
				_emitir(limpiar, bits)
				tabla.clear()
				siguiente = 258
				bits = 9
			prefijo = punto
		_emitir(prefijo, bits)
	_emitir(fin, bits)
	if _bits_acumulados > 0:
		_flujo.append(_acumulado & 0xFF)
	return _flujo
