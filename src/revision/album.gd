class_name Album
extends RefCounted
## El album: las tarjetas de las partidas revisadas, de la mas nueva a la mas vieja, en user://album.json.

const MAXIMO: int = 200

static var ruta: String = "user://album.json"


static func leer() -> Array[Dictionary]:
	var tarjetas: Array[Dictionary] = []
	var leido: Variant = Guardado.leer_json(ruta, [])
	if leido is Array:
		for tarjeta: Variant in leido:
			if tarjeta is Dictionary and not str((tarjeta as Dictionary).get("id", "")).is_empty():
				tarjetas.append(tarjeta)
	return tarjetas


## Guarda la tarjeta al principio del album. Si esa partida ya estaba, la reemplaza (no se duplica).
static func guardar(tarjeta: Dictionary) -> bool:
	var id: String = str(tarjeta.get("id", ""))
	if id.is_empty():
		return false
	var tarjetas: Array[Dictionary] = [tarjeta]
	for vieja: Dictionary in leer():
		if str(vieja.get("id", "")) != id and tarjetas.size() < MAXIMO:
			tarjetas.append(vieja)
	return Guardado.escribir_json(ruta, tarjetas)


static func borrar(id: String) -> bool:
	var tarjetas: Array[Dictionary] = []
	for vieja: Dictionary in leer():
		if str(vieja.get("id", "")) != id:
			tarjetas.append(vieja)
	return Guardado.escribir_json(ruta, tarjetas)
