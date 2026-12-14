extends SceneTree
## Corre todos los tests/test_*.gd. Cada metodo test_* recibe el arbol y devuelve "" si pasa o el motivo si falla.

const LENTO_MS: int = 5000


func _initialize() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var carpeta: String = OS.get_user_data_dir().replace("\\", "/")
	if not "/logs/appdata/" in carpeta and not OS.has_environment("OCTAVA_PRUEBAS_SIN_AISLAR"):
		print("PRUEBAS ABORTADAS: la carpeta de datos es la real del jugador (", carpeta, "). Usa bash tools/check.sh.")
		quit(2)
		return
	var total: int = 0
	var fallas: int = 0
	var solo: PackedStringArray = []
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--solo="):
			solo = argumento.get_slice("=", 1).split(",")
	for archivo: String in DirAccess.get_files_at("res://tests"):
		if not archivo.begins_with("test_") or not archivo.ends_with(".gd"):
			continue
		if not solo.is_empty() and not archivo.get_basename() in solo:
			continue
		var guion: GDScript = load("res://tests/" + archivo) as GDScript
		if guion == null or not guion.can_instantiate():
			total += 1
			fallas += 1
			print("FALLA ", archivo, " (carga)")
			continue
		var prueba: RefCounted = guion.new()
		var inicio: int = Time.get_ticks_msec()
		for metodo: Dictionary in guion.get_script_method_list():
			var nombre: String = metodo["name"]
			if not nombre.begins_with("test_"):
				continue
			total += 1
			var inicio_metodo: int = Time.get_ticks_msec()
			var resultado: Variant = await prueba.call(nombre, self)
			var tardanza: int = Time.get_ticks_msec() - inicio_metodo
			if tardanza >= LENTO_MS:
				print("Lento ", archivo, " / ", nombre, ": ", tardanza, " ms")
			if resultado is String and (resultado as String).is_empty():
				print("PASA ", archivo, " / ", nombre)
			else:
				fallas += 1
				print("FALLA ", archivo, " / ", nombre, ": ", resultado)
		print("Tiempo ", archivo, ": ", Time.get_ticks_msec() - inicio, " ms")
	print("Pruebas: ", total - mini(total, fallas), "/", total, " | fallos: ", fallas)
	quit(0 if total > 0 and fallas == 0 else 1)
