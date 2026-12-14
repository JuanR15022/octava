class_name Guardado
extends RefCounted
## Leer y escribir archivos JSON del jugador sin perder nada: se escribe en un archivo temporal y luego se
## cambia el nombre, asi un corte de luz a media escritura no deja el archivo roto.

const EN_CURSO: String = "user://en_curso.json"


static func leer_json(ruta: String, defecto: Variant) -> Variant:
	if not FileAccess.file_exists(ruta):
		return defecto
	var texto: String = FileAccess.get_file_as_string(ruta)
	if texto.is_empty():
		return defecto
	var analizador: JSON = JSON.new()
	if analizador.parse(texto) != OK:
		# Un archivo danado no puede tumbar el programa: se guarda aparte y se empieza de cero.
		# Se aparta (no se copia): asi el danado no vuelve a leerse en cada arranque. Si ni eso deja el disco,
		# se sigue igual con el valor por defecto y la proxima escritura lo reemplaza.
		borrar(ruta + ".roto")
		if DirAccess.rename_absolute(ruta, ruta + ".roto") != OK:
			push_warning("No se pudo apartar el archivo danado: " + ruta)
		return defecto
	return analizador.data


static func escribir_json(ruta: String, datos: Variant) -> bool:
	var temporal: String = ruta + ".tmp"
	var texto: String = JSON.stringify(datos, "  ")
	var archivo: FileAccess = FileAccess.open(temporal, FileAccess.WRITE)
	if archivo == null:
		return false
	archivo.store_string(texto)
	var bien: bool = archivo.get_error() == OK
	archivo.close()
	# Con el disco lleno se puede "escribir" a medias sin que nadie proteste: solo se da por guardado si lo que
	# quedo en el archivo es exactamente lo que se queria guardar. Si no, el archivo bueno de antes sigue intacto.
	if not bien or FileAccess.get_file_as_string(temporal) != texto:
		DirAccess.remove_absolute(temporal)
		return false
	return DirAccess.rename_absolute(temporal, ruta) == OK


static func borrar(ruta: String) -> void:
	if FileAccess.file_exists(ruta):
		DirAccess.remove_absolute(ruta)


static func hay_partida_en_curso() -> bool:
	return FileAccess.file_exists(EN_CURSO)
