extends SceneTree
## Prepara los ambientes del tablero 3D a partir de recursos CC0 de Poly Haven (arte/fondos/fuente/, ver LICENCIAS.md):
## - el cielo de cada ambiente: su HDRI de interior, achicado y desenfocado (256 x 128). Solo da la luz del cuarto, sus
##   reflejos en las piezas y el fondo borroso cuando la camara baja; nitido distraeria y pesaria 50 veces mas.
## - las texturas de la mesa (color, relieve y rugosidad), copiadas con su nombre de ambiente.
## Uso: godot --headless --path . -s tools/hacer_fondos.gd
## Se corre una vez (o si cambia la fuente); el resultado (arte/fondos/*.exr y *.jpg) va en el repositorio.

const FUENTE: String = "res://arte/fondos/fuente/"
const DESTINO: String = "res://arte/fondos/"
## ambiente -> [HDRI, textura de la mesa]
const AMBIENTES: Dictionary = {
	"estudio": ["fireplace_1k.hdr", "smoked_walnut_veneer"],
	"sala": ["castle_zavelstein_cellar_1k.hdr", "mixed_rock_tiles"],
}
## Una llama o una ventana valen cientos de veces mas que una pared: sin tope, al desenfocar lo tinen todo.
const TOPE_DE_LUZ: float = 6.0


func _initialize() -> void:
	for ambiente: String in AMBIENTES:
		var cielo: Image = Image.load_from_file(ProjectSettings.globalize_path(FUENTE + str(AMBIENTES[ambiente][0])))
		if cielo == null:
			printerr("FONDOS FALLA: no se pudo leer ", AMBIENTES[ambiente][0])
			quit(1)
			return
		cielo.convert(Image.FORMAT_RGBF)
		cielo.resize(256, 128, Image.INTERPOLATE_LANCZOS)
		for y: int in cielo.get_height():
			for x: int in cielo.get_width():
				var c: Color = cielo.get_pixel(x, y)
				cielo.set_pixel(x, y, Color(minf(c.r, TOPE_DE_LUZ), minf(c.g, TOPE_DE_LUZ), minf(c.b, TOPE_DE_LUZ)))
		## Desenfoque: achicar mucho y volver a agrandar con una curva suave.
		cielo.resize(64, 32, Image.INTERPOLATE_LANCZOS)
		cielo.resize(256, 128, Image.INTERPOLATE_CUBIC)
		if cielo.save_exr(ProjectSettings.globalize_path(DESTINO + ambiente + "_cielo.exr")) != OK:
			printerr("FONDOS FALLA: no se pudo guardar el cielo de ", ambiente)
			quit(1)
			return
		for mapa: String in ["color", "relieve", "rugosidad"]:
			var bytes: PackedByteArray = FileAccess.get_file_as_bytes(FUENTE + "%s_%s.jpg" % [AMBIENTES[ambiente][1], mapa])
			## (Primero se comprueba el original: abrir el destino para escribir ya lo vacia.)
			var copia: FileAccess = null if bytes.is_empty() else FileAccess.open(DESTINO + "%s_mesa_%s.jpg" % [ambiente, mapa], FileAccess.WRITE)
			if copia == null:
				printerr("FONDOS FALLA: no se pudo copiar ", mapa, " de ", ambiente)
				quit(1)
				return
			copia.store_buffer(bytes)
			copia.close()
		print("Fondo: ", ambiente)
	print("FONDOS OK")
	quit(0)
