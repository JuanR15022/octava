class_name Precarga3D
extends RefCounted
## Lo que el primer tablero 3D leeria del disco en el mismo cuadro en que se crea la pantalla (texturas de las piezas y
## de la mesa, el cielo del cuarto, los modelos de las piezas): se lee antes, en otro hilo, mientras se ve la entrada.
## Medido (0.8.1, headless): crear el primer tablero 3D en frio tardaba 130-175 ms, casi todo lecturas de disco (la mesa
## ~53 ms, relieve y oclusion de las piezas ~42 ms, los modelos ~90 ms); ya leidas, ~10 ms. Despues de las lecturas,
## las mallas y los materiales compartidos se arman en el hilo principal, uno por cuadro, para no dar un tiron.
## Solo con la vista 3D puesta. Principal la empieza al abrir y le da un paso por cuadro hasta que termina.

static var _configuracion: PackedStringArray = []
static var _pendientes: PackedStringArray = []
## Lo leido se guarda aqui: si nadie lo tuviera, Godot lo soltaria y se volveria a leer del disco.
static var _guardados: Dictionary[String, Resource] = {}
static var _pasos: Array[Callable] = []


## Lo que se lee en otro hilo con los ajustes de ahora (juego de piezas 3D y ambiente).
static func rutas() -> PackedStringArray:
	var lista: PackedStringArray = ["res://arte/piezas3d/relieve.jpg", "res://arte/piezas3d/ao.jpg"]
	for tipo: int in range(1, 7):
		if Piezas3D.es_modelo(tipo):
			lista.append(Piezas3D.RUTA_MODELO % Piezas3D.NOMBRES[tipo])
	var cual: String = Fondo3D.elegido()
	if Fondo3D.DATOS.has(cual):
		for parte: String in ["cielo.exr", "mesa_color.jpg", "mesa_relieve.jpg", "mesa_rugosidad.jpg"]:
			lista.append(Fondo3D.RUTA % [cual, parte])
	return lista


## Pide las lecturas para la configuracion actual. Si cambia un ajuste, reaprovecha lo ya leido o solicitado.
static func empezar() -> void:
	if not bool(Ajustes.leer("vista_3d")):
		return
	var tema: Dictionary = Estilo.TABLEROS.get(str(Ajustes.leer("tablero")), Estilo.TABLEROS["nogal"])
	var clase: String = str(tema["material"])
	var cual: String = Fondo3D.elegido()
	var configuracion: PackedStringArray = [Piezas3D.juego(), cual, clase]
	if configuracion == _configuracion:
		return
	_configuracion = configuracion
	## Las lecturas pendientes se recogen siempre. Solo se reemplaza el armado de la configuracion anterior.
	_pasos.clear()
	for ruta: String in rutas():
		if _guardados.has(ruta) or ruta in _pendientes:
			continue
		if ResourceLoader.has_cached(ruta):
			_guardados[ruta] = load(ruta)
		elif ResourceLoader.load_threaded_request(ruta) == OK:
			_pendientes.append(ruta)
	for tipo: int in range(1, 7):
		_pasos.append(func() -> void: Piezas3D.malla(tipo))
		_pasos.append(func() -> void: Piezas3D.alto(tipo))
	for color: int in 2:
		_pasos.append(func() -> void: Piezas3D.material(clase, color))
	if Fondo3D.DATOS.has(cual):
		_pasos.append(func() -> void: Fondo3D.preparar(cual))


## Un paso: recoge las lecturas que ya acabaron y, cuando estan todas, arma una cosa. Verdadero si ya no queda nada.
static func paso() -> bool:
	for i: int in range(_pendientes.size() - 1, -1, -1):
		var estado: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_pendientes[i])
		if estado == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		if estado == ResourceLoader.THREAD_LOAD_LOADED:
			_guardados[_pendientes[i]] = ResourceLoader.load_threaded_get(_pendientes[i])
		_pendientes.remove_at(i)
	if not _pendientes.is_empty():
		return false
	if not _pasos.is_empty():
		(_pasos.pop_front() as Callable).call()
	return _pasos.is_empty()


static func terminada() -> bool:
	return _pendientes.is_empty() and _pasos.is_empty()


## Para las pruebas: vuelve a dejarla sin empezar (lo ya leido sigue guardado).
static func reiniciar() -> void:
	_configuracion.clear()
