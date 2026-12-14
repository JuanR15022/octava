extends SceneTree
## Ayuda para escribir src/aprender/aperturas_ideas.gd: dice que nombre da la tabla a cada linea de logs/datos/curadas.txt.


func _initialize() -> void:
	var archivo: FileAccess = FileAccess.open("res://logs/datos/curadas.txt", FileAccess.READ)
	while archivo != null and not archivo.eof_reached():
		var campos: PackedStringArray = archivo.get_line().split("\t")
		if campos.size() < 2:
			continue
		var partida: Partida = Partida.nueva()
		var bien: bool = true
		for san: String in campos[1].split(" "):
			if not partida.jugar_san(san):
				bien = false
		var apertura: Dictionary = Aperturas.de_partida(partida)
		print(campos[0], "\t", "OK" if bien else "ILEGAL", "\t", apertura.get("nombre", "?"), "\t", apertura.get("jugadas_de_libro", 0),
			"/", partida.jugadas.size())
	quit(0)
