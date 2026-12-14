extends RefCounted
## Momentos clave: las jugadas donde mas cambio la probabilidad de ganar, sacadas solo del informe.


func _informe(cambios: Array) -> Dictionary:
	var jugadas: Array = []
	for cambio: float in cambios:
		jugadas.append({"ganar_antes": 50.0, "ganar_despues": 50.0 - cambio})
	return {"jugadas": jugadas}


func test_se_eligen_las_de_mayor_cambio_en_orden(_arbol: SceneTree) -> String:
	var momentos: PackedInt32Array = Momentos.de_informe(_informe([1.0, 30.0, 11.9, 12.0, 45.0, 0.0, 20.0]))
	if momentos != PackedInt32Array([1, 3, 4, 6]):
		return "cuentan las de 12 puntos o mas, en el orden de la partida: %s" % str(momentos)
	momentos = Momentos.de_informe(_informe([1.0, 30.0, 11.9, 12.0, 45.0, 0.0, 20.0]), 2)
	if momentos != PackedInt32Array([1, 4]):
		return "con tope quedan las de mayor cambio: %s" % str(momentos)
	if not Momentos.de_informe({}).is_empty() or not Momentos.de_informe(_informe([2.0, 3.0])).is_empty():
		return "una partida tranquila o sin informe no tiene momentos clave"
	return ""


func test_siguiente_da_la_vuelta(_arbol: SceneTree) -> String:
	var momentos: PackedInt32Array = PackedInt32Array([2, 5, 9])
	if Momentos.siguiente(momentos, -1) != 2 or Momentos.siguiente(momentos, 2) != 5 or Momentos.siguiente(momentos, 7) != 9:
		return "salta al momento que sigue"
	if Momentos.siguiente(momentos, 9) != 2 or Momentos.siguiente(PackedInt32Array(), 3) != -1:
		return "tras el ultimo vuelve al primero, y sin momentos da -1"
	return ""
