extends SceneTree
## Convierte la base de aperturas de lichess (CC0) en la tabla que usa OCTAVA: cada linea con sus jugadas en UCI y la
## huella de la posicion final, para reconocer la apertura aunque se llegue por otro orden de jugadas.
## Uso: python tools/bajar_datos.py aperturas  y luego  godot --headless --path . -s tools/hacer_aperturas.gd


func _initialize() -> void:
	var salida: PackedStringArray = PackedStringArray()
	var malas: int = 0
	for letra: String in ["a", "b", "c", "d", "e"]:
		var archivo: FileAccess = FileAccess.open("res://logs/datos/aperturas/%s.tsv" % letra, FileAccess.READ)
		if archivo == null:
			print("Falta logs/datos/aperturas/%s.tsv: corre antes tools/bajar_datos.py aperturas" % letra)
			quit(1)
			return
		archivo.get_line()
		while not archivo.eof_reached():
			var campos: PackedStringArray = archivo.get_line().split("\t")
			if campos.size() < 3:
				continue
			var p: Posicion = Posicion.inicial()
			var ucis: PackedStringArray = PackedStringArray()
			var bien: bool = true
			for ficha: String in campos[2].split(" ", false):
				if ficha.ends_with("."):
					continue
				var j: int = Notacion.de_san(p, ficha)
				if j == Posicion.JUGADA_NULA:
					bien = false
					break
				ucis.append(Notacion.uci(p, j))
				p.hacer(j)
			if not bien:
				malas += 1
				continue
			salida.append("\t".join(PackedStringArray([campos[0], campos[1], " ".join(ucis), Aperturas.huella(p)])))
	DirAccess.make_dir_recursive_absolute("res://datos")
	var destino: FileAccess = FileAccess.open("res://datos/aperturas.tsv", FileAccess.WRITE)
	destino.store_string("\n".join(salida) + "\n")
	destino.close()
	print("Aperturas: ", salida.size(), " lineas; sin leer: ", malas)
	quit(0 if malas == 0 else 1)
