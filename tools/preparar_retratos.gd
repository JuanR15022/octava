extends SceneTree
## Pasa las ilustraciones recien generadas de los rivales (arte/rivales/crudo/<id>/<expresion>.png, del tamano que
## vengan) a las que usa el juego (arte/rivales/<id>/<expresion>.png, cuadradas de 384 px). Recorta al cuadrado
## del centro si no lo son. Dice cuales faltan.
## Uso: godot --headless --path . -s tools/preparar_retratos.gd      (despues: bash tools/check.sh, que las importa)

const LADO: int = 384
const EXPRESIONES: Array[String] = ["neutral", "pensando", "contento", "molesto", "sorprendido"]


func _init() -> void:
	var hechas: int = 0
	var faltan: PackedStringArray = PackedStringArray()
	for rival: Dictionary in Rivales.LISTA:
		var id: String = str(rival["id"])
		for expresion: String in EXPRESIONES:
			var origen: String = "res://arte/rivales/crudo/%s/%s.png" % [id, expresion]
			if not FileAccess.file_exists(origen):
				faltan.append("%s/%s" % [id, expresion])
				continue
			var imagen: Image = Image.load_from_file(ProjectSettings.globalize_path(origen))
			if imagen == null or imagen.is_empty():
				faltan.append("%s/%s (no se pudo leer)" % [id, expresion])
				continue
			var lado: int = mini(imagen.get_width(), imagen.get_height())
			@warning_ignore("integer_division")
			var recorte: Image = imagen.get_region(Rect2i((imagen.get_width() - lado) / 2, (imagen.get_height() - lado) / 2, lado, lado))
			recorte.convert(Image.FORMAT_RGB8)
			recorte.resize(LADO, LADO, Image.INTERPOLATE_LANCZOS)
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://arte/rivales/%s" % id))
			if recorte.save_png(ProjectSettings.globalize_path("res://arte/rivales/%s/%s.png" % [id, expresion])) == OK:
				hechas += 1
	print("Retratos preparados: %d de %d" % [hechas, Rivales.LISTA.size() * EXPRESIONES.size()])
	if not faltan.is_empty():
		print("Faltan: " + ", ".join(faltan))
	quit(0)
