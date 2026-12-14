extends SceneTree
## Sin argumentos solo calcula el inventario. --generar usa el saldo y el perfil habituales de OCTAVA.
## Reanuda por archivo. El audio que ya esté en la caché se incorpora sin solicitarlo otra vez.

var _frases: Dictionary = {}
var _voz: Node
var _estilo: GDScript
var _id_entrenador: String = ""


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	await process_frame
	_voz = root.get_node("Voz")
	_estilo = load("res://src/ui/estilo.gd") as GDScript
	var catalogo: GDScript = load("res://src/voz/voces.gd") as GDScript
	_id_entrenador = str(catalogo.call("id_para", "entrenador", "", false))
	var argumentos: PackedStringArray = OS.get_cmdline_user_args()
	var generar: bool = "--generar" in argumentos
	var idiomas: Array = ["es"] if "--solo-es" in argumentos else ["es", "en"]
	var i_aparte: int = argumentos.find("--presupuesto-aparte")
	if i_aparte >= 0 and i_aparte + 1 < argumentos.size():
		# Tanda autorizada por Juan: lleva su propia cuenta y su propio tope, sin tocar la del juego.
		var aparte := PresupuestoPregenerar.new()
		aparte.ruta = "user://voz_gasto_pregenerar.json"
		aparte.tope_total = int(argumentos[i_aparte + 1])
		aparte.cargar()
		_voz.presupuesto = aparte
	if generar and (Claves.aislado() or "/logs/" in OS.get_user_data_dir().replace("\\", "/")):
		print("La generación requiere el perfil habitual para compartir su presupuesto.")
		quit(2)
		return
	var idioma_previo: String = TranslationServer.get_locale()
	for idioma: String in idiomas:
		TranslationServer.set_locale(idioma)
		# La configuración solo se consulta. Las dos notaciones deben producir el mismo texto hablado.
		_reunir()
	TranslationServer.set_locale(idioma_previo)
	if _frases.is_empty():
		print("El inventario de enseñanza está vacío.")
		quit(2)
		return
	var hoy: String = PresupuestoVoz.hoy()
	var gasto_anterior: int = _voz.presupuesto.gastado_mes(hoy)
	var unidades: int = 0
	var pendientes: int = 0
	var por_pedir: int = 0
	for destino: String in _frases:
		var entrada: Dictionary = _frases[destino]
		if FileAccess.file_exists(destino):
			continue
		pendientes += 1
		if not FileAccess.file_exists(str(entrada["cache"])):
			por_pedir += PresupuestoVoz.costo(str(entrada["hablado"]), _voz.MODELO)
		if generar:
			if await _incorporar(destino, entrada, hoy):
				unidades += 1
	TranslationServer.set_locale(idioma_previo)
	print(JSON.stringify({"modelo": _voz.MODELO, "archivos": _frases.size(),
		"faltaban_al_inicio": pendientes, "creditos_pendientes_al_inicio": por_pedir,
		"archivos_incorporados": unidades, "faltan": pendientes - unidades,
		"creditos_reservados": _voz.presupuesto.gastado_mes(hoy) - gasto_anterior}))
	quit(1 if generar and unidades < pendientes else 0)


func _incorporar(destino: String, entrada: Dictionary, hoy: String) -> bool:
	var cache: String = entrada["cache"]
	if not FileAccess.file_exists(cache):
		var costo: int = PresupuestoVoz.costo(str(entrada["hablado"]), _voz.MODELO)
		if not _voz.presupuesto.puede(costo, hoy) or not _voz.servicio_disponible():
			return false
		TranslationServer.set_locale(str(entrada["idioma"]))
		if not _voz.decir(str(entrada["texto"]), "entrenador", "", true):
			return false
		var limite: int = Time.get_ticks_msec() + 25000
		while not _voz._en_curso.is_empty() and Time.get_ticks_msec() < limite:
			await process_frame
		if not FileAccess.file_exists(cache):
			return false
	var audio: AudioStreamMP3 = AudioStreamMP3.load_from_file(cache)
	if audio == null or audio.get_length() <= 0.0:
		return false
	var bytes: PackedByteArray = audio.data
	DirAccess.make_dir_recursive_absolute(_voz.CARPETA_ESTUDIO)
	var archivo: FileAccess = FileAccess.open(destino + ".tmp", FileAccess.WRITE)
	if archivo == null:
		return false
	archivo.store_buffer(bytes)
	var escrito: bool = archivo.get_error() == OK and archivo.get_position() == bytes.size()
	archivo.close()
	return escrito and DirAccess.rename_absolute(destino + ".tmp", destino) == OK


func _reunir() -> void:
	for apertura: Dictionary in AperturasIdeas.LISTA:
		var plan: String = AperturasIdeas.plan(apertura)
		var idea: String = AperturasIdeas.texto_idea(apertura)
		_agregar(idea if plan.is_empty() else idea + "\n" + plan)
		var p: Posicion = Posicion.inicial()
		var principal: PackedStringArray = AperturasIdeas.linea_guiada(apertura).split(" ", false)
		_apertura(p, principal, str(apertura["clave"]))
		var rama: Array = AperturasIdeas.alternativa(apertura)
		if not rama.is_empty():
			var origen: Posicion = Lecciones.posicion_de({"linea": " ".join(principal.slice(0, int(rama[0])))})
			_apertura(origen, str(rama[1]).split(" ", false))
	for leccion: Dictionary in Lecciones.LISTA:
		var pasos: Array = leccion["pasos"]
		for i: int in pasos.size():
			_agregar(Lecciones.texto_paso(leccion, i))
			if Lecciones.DEMOSTRACIONES.has(Lecciones.clave_paso(leccion, i)):
				_agregar(Lecciones.explicacion(leccion, i, false))
				_agregar(Lecciones.explicacion(leccion, i, true))
	for final: Dictionary in Finales.LISTA:
		for texto: String in Finales.pasos(final):
			_agregar(texto)


func _apertura(p: Posicion, linea: PackedStringArray, clave: String = "") -> void:
	for i: int in linea.size():
		var j: int = Notacion.de_san(p, linea[i])
		var q: Posicion = p.copia()
		q.hacer(j)
		var ucis: PackedStringArray = []
		for san: String in linea.slice(i + 1, i + 3):
			var siguiente: int = Notacion.de_san(q, san)
			ucis.append(Notacion.uci(q, siguiente))
			q.hacer(siguiente)
		_agregar(AperturasIdeas.explicar_paso(p, j, ucis, str(_estilo.call("letras")), clave, i))
		p.hacer(j)


func _agregar(texto: String) -> void:
	var hablado: String = _voz.texto_para_voz(texto)
	if hablado.is_empty():
		return
	var cache: String = _voz.ruta_cache(hablado, _id_entrenador)
	var destino: String = _voz.CARPETA_ESTUDIO.path_join(cache.get_file())
	_frases[destino] = {"cache": cache, "texto": texto, "hablado": hablado,
		"idioma": TranslationServer.get_locale()}


## Cuenta aparte para una tanda de pregeneracion autorizada: un solo tope total, sin el tope diario del juego.
class PresupuestoPregenerar extends PresupuestoVoz:
	var tope_total: int = 0

	func puede(creditos: int, fecha: String) -> bool:
		_al_dia(fecha)
		if _sin_guardar:
			_sin_guardar = not guardar()
		if _sin_guardar:
			return false
		return creditos >= 0 and _gastado_mes + creditos <= tope_total
