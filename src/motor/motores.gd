class_name Motores
extends RefCounted
## Donde estan los motores de ajedrez (programas aparte, cada uno con su licencia en motores/<motor>/LICENCIA.md).
## En el proyecto viven en motores/<motor>/bin; en el programa ya exportado, en esa misma carpeta junto al ejecutable.

const NIVELES_MAIA: Array[int] = [1100, 1200, 1300, 1400, 1500, 1600, 1700, 1800, 1900]


static func ruta(relativa: String) -> String:
	if not OS.has_feature("editor"):
		var junto: String = OS.get_executable_path().get_base_dir().path_join("motores").path_join(relativa)
		if FileAccess.file_exists(junto):
			return junto
	return ProjectSettings.globalize_path("res://motores/" + relativa)


static func stockfish() -> String:
	return ruta("stockfish/bin/stockfish.exe")


static func lc0() -> String:
	return ruta("lc0/bin/lc0.exe")


## La red de Maia mas cercana a ese nivel.
static func red_maia(elo: int) -> String:
	var mejor: int = NIVELES_MAIA[0]
	for nivel: int in NIVELES_MAIA:
		if absi(nivel - elo) < absi(mejor - elo):
			mejor = nivel
	return ruta("lc0/bin/maia/maia-%d.pb.gz" % mejor)


## Si se puede jugar contra Maia (estan Lc0 y sus redes).
static func hay_maia() -> bool:
	return FileAccess.file_exists(lc0()) and FileAccess.file_exists(red_maia(1500))
