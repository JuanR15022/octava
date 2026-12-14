class_name Claves
extends RefCounted
## Las claves de los servicios (voz, redactor) se leen de las variables de entorno del usuario EN EL MOMENTO de usarlas.
## Nunca se guardan en el repo, en los ajustes ni en los registros: solo viven en la memoria del programa.
## En pruebas y capturas (carpeta de datos aislada) no se lee ninguna: asi una prueba no puede gastar creditos.

## Solo para pruebas: nombre -> valor de mentira.
static var forzadas: Dictionary = {}
static var _memoria: Dictionary = {}
## La prueba de humo del programa exportado entra a una partida de verdad: la enciende para no leer ninguna clave.
static var sin_servicios: bool = false


## Verdadero cuando el programa corre con la carpeta de datos de pruebas (tools/check.sh, tools/capturas.sh).
static func aislado() -> bool:
	if sin_servicios:
		return true
	return "/logs/appdata/" in OS.get_user_data_dir().replace("\\", "/") and not OS.has_environment("OCTAVA_SERVICIOS_REALES")


static func leer(nombre: String) -> String:
	if forzadas.has(nombre):
		return str(forzadas[nombre])
	if aislado():
		return ""
	if _memoria.has(nombre):
		return str(_memoria[nombre])
	var valor: String = OS.get_environment(nombre).strip_edges()
	if valor.is_empty() and OS.get_name() == "Windows":
		valor = _del_registro(nombre)
	_memoria[nombre] = valor
	return valor


static func hay(nombre: String) -> bool:
	return not leer(nombre).is_empty()


## Una variable de usuario creada con el programa ya abierto (o heredada de un lanzador viejo) no llega por el
## entorno: se mira donde Windows la guarda.
static func _del_registro(nombre: String) -> String:
	var salida: Array = []
	if OS.execute("reg", PackedStringArray(["query", "HKCU\\Environment", "/v", nombre]), salida, false) != 0 or salida.is_empty():
		return ""
	for linea: String in str(salida[0]).split("\n"):
		var lugar: int = linea.find("REG_")
		if lugar < 0 or not nombre in linea:
			continue
		var resto: String = linea.substr(lugar)
		var corte: int = resto.find(" ")
		if corte > 0:
			return resto.substr(corte).strip_edges()
	return ""
