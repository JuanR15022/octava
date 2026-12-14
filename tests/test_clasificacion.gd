extends RefCounted
## Glicko-2 y el nivel del jugador: el ejemplo del articulo de Glickman, las partidas de ubicacion, la duda que
## crece con el tiempo y el archivo propio.


func _aislar() -> String:
	var real: String = MiNivel.ruta
	Guardado.borrar("user://prueba_nivel.json")
	MiNivel.reiniciar("user://prueba_nivel.json")
	return real


func _restaurar(real: String) -> void:
	Guardado.borrar("user://prueba_nivel.json")
	MiNivel.reiniciar(real)


func test_glicko_ejemplo_del_articulo(_arbol: SceneTree) -> String:
	# Glickman, "Example of the Glicko-2 system": 1500 / 200 / 0,06 con tau = 0,5 contra tres rivales.
	var jugador: Dictionary = {"puntos": 1500.0, "desviacion": 200.0, "volatilidad": 0.06}
	var partidas: Array[Dictionary] = [
		{"puntos": 1400.0, "desviacion": 30.0, "resultado": 1.0},
		{"puntos": 1550.0, "desviacion": 100.0, "resultado": 0.0},
		{"puntos": 1700.0, "desviacion": 300.0, "resultado": 0.0},
	]
	var nuevo: Dictionary = Glicko.actualizar(jugador, partidas, 0.5)
	if absf(float(nuevo["puntos"]) - 1464.06) > 0.02:
		return "puntos: esperaba 1464,06 y salio %f" % float(nuevo["puntos"])
	if absf(float(nuevo["desviacion"]) - 151.52) > 0.02:
		return "desviacion: esperaba 151,52 y salio %f" % float(nuevo["desviacion"])
	if absf(float(nuevo["volatilidad"]) - 0.05999) > 0.00002:
		return "volatilidad: esperaba 0,05999 y salio %f" % float(nuevo["volatilidad"])
	if float(jugador["puntos"]) != 1500.0:
		return "actualizar no puede tocar el diccionario que recibe"
	return ""


func test_glicko_sentido_comun(_arbol: SceneTree) -> String:
	var yo: Dictionary = Glicko.nuevo(1500.0)
	var igual: Dictionary = {"puntos": 1500.0, "desviacion": 60.0}
	if absf(Glicko.esperado(yo, igual) - 0.5) > 0.001:
		return "contra uno igual se espera la mitad"
	if Glicko.esperado(yo, {"puntos": 1700.0, "desviacion": 60.0}) > 0.3:
		return "contra uno 200 puntos mas fuerte se espera bastante menos de la mitad"
	var gano: Array[Dictionary] = [{"puntos": 1500.0, "desviacion": 60.0, "resultado": 1.0}]
	var perdio: Array[Dictionary] = [{"puntos": 1500.0, "desviacion": 60.0, "resultado": 0.0}]
	var arriba: Dictionary = Glicko.actualizar(yo, gano)
	var abajo: Dictionary = Glicko.actualizar(yo, perdio)
	if float(arriba["puntos"]) <= 1500.0 or float(abajo["puntos"]) >= 1500.0:
		return "ganar sube y perder baja"
	if float(arriba["desviacion"]) >= float(yo["desviacion"]):
		return "jugar reduce la duda"
	# Con el numero ya asentado, la misma victoria mueve mucho menos.
	var asentado: Dictionary = {"puntos": 1500.0, "desviacion": 60.0, "volatilidad": 0.06}
	if float(Glicko.actualizar(asentado, gano)["puntos"]) - 1500.0 >= float(arriba["puntos"]) - 1500.0:
		return "con poca duda el numero se mueve menos"
	var viejo: Dictionary = Glicko.envejecer(asentado, 365.0)
	if float(viejo["desviacion"]) <= 60.0 or float(viejo["desviacion"]) > Glicko.DESVIACION_INICIAL:
		return "un ano sin jugar aumenta la duda (sin pasar del tope)"
	if float(Glicko.envejecer(asentado, 0.0)["desviacion"]) != 60.0:
		return "el mismo dia la duda no cambia"
	var sin_partidas: Array[Dictionary] = []
	if float(Glicko.actualizar(asentado, sin_partidas)["puntos"]) != 1500.0:
		return "un periodo sin partidas no cambia los puntos"
	return ""


func test_ritmos(_arbol: SceneTree) -> String:
	var casos: Dictionary = {"1+0": "bala", "2+1": "bala", "3+2": "relampago", "5+3": "relampago", "10+0": "rapida", "15+10": "rapida",
		"30+0": "clasica", "sin": "clasica"}
	for control: String in casos:
		if MiNivel.ritmo_de(control) != str(casos[control]):
			return "%s deberia ser %s y es %s" % [control, casos[control], MiNivel.ritmo_de(control)]
		if TranslationServer.translate("RITMO_" + MiNivel.ritmo_de(control).to_upper()) == "RITMO_" + MiNivel.ritmo_de(control).to_upper():
			return "falta el nombre del ritmo " + MiNivel.ritmo_de(control)
	return ""


func test_ubicacion_y_nivel(_arbol: SceneTree) -> String:
	var real: String = _aislar()
	var real_progreso: String = Progreso.ruta
	Progreso.reiniciar("user://prueba_nivel_progreso.json")
	var motivo: String = ""
	var hoy: int = 20000
	if not MiNivel.en_ubicacion("rapida") or not MiNivel.provisional("rapida", hoy):
		motivo = "quien no ha jugado esta en ubicacion y su nivel es provisional"
	elif absf(float(MiNivel.nivel("rapida", hoy)["puntos"]) - 1000.0) > 0.1:
		motivo = "sin puzzles ni partidas se empieza en 1000"
	var antes: float = float(MiNivel.nivel("rapida", hoy)["puntos"])
	for i: int in MiNivel.UBICACION:
		var cambio: Dictionary = MiNivel.anotar("rapida", "lucia", 1100.0, Rivales.DESVIACION, 1.0, hoy)
		if motivo.is_empty() and int(cambio["despues"]) <= int(cambio["antes"]):
			motivo = "ganar una partida de ubicacion sube el nivel"
	var despues: Dictionary = MiNivel.nivel("rapida", hoy)
	if motivo.is_empty():
		if MiNivel.en_ubicacion("rapida") or MiNivel.partidas("rapida") != MiNivel.UBICACION:
			motivo = "tras cinco partidas se acaba la ubicacion"
		elif float(despues["puntos"]) < antes + 150.0:
			motivo = "cinco victorias seguidas en la ubicacion suben mucho: %f" % float(despues["puntos"])
		elif float(despues["desviacion"]) >= Glicko.DESVIACION_INICIAL - 100.0:
			motivo = "tras la ubicacion la duda es bastante menor"
		elif MiNivel.partidas("bala") != 0 or not MiNivel.en_ubicacion("bala"):
			motivo = "cada ritmo lleva su nivel por separado"
		elif MiNivel.ultimo_rival("rapida") != "lucia" or not MiNivel.ultimo_rival("bala").is_empty():
			motivo = "el historial recuerda el ultimo rival de cada ritmo"
		elif not "±" in MiNivel.texto("rapida", hoy):
			motivo = "el nivel se muestra con su margen: " + MiNivel.texto("rapida", hoy)
		elif float(MiNivel.nivel("rapida", hoy + 400)["desviacion"]) <= float(despues["desviacion"]):
			motivo = "con los dias sin jugar la duda crece"
	# Lo guardado se vuelve a leer igual.
	if motivo.is_empty():
		MiNivel.reiniciar()
		if MiNivel.partidas("rapida") != MiNivel.UBICACION or absf(float(MiNivel.nivel("rapida", hoy)["puntos"]) - float(despues["puntos"])) > 0.01:
			motivo = "el nivel debe quedar guardado en su archivo"
	Guardado.borrar("user://prueba_nivel_progreso.json")
	Progreso.reiniciar(real_progreso)
	_restaurar(real)
	return motivo


func test_memoria_y_premios(_arbol: SceneTree) -> String:
	var real: String = _aislar()
	var motivo: String = ""
	if MiNivel.se_conocen("tomas") or MiNivel.vencido("tomas"):
		motivo = "al empezar no se conoce a nadie"
	elif MiNivel.tablero_disponible("ebano") or not MiNivel.tablero_disponible("nogal"):
		motivo = "los tableros de fabrica estan siempre; los de premio hay que ganarlos"
	MiNivel.anotar_encuentro("tomas", 1.0, false)
	MiNivel.anotar_encuentro("tomas", 0.0, true)
	MiNivel.anotar_encuentro("tomas", 0.5, true)
	if motivo.is_empty():
		var ficha: Dictionary = MiNivel.encuentros("tomas")
		if int(ficha["ganadas"]) != 1 or int(ficha["perdidas"]) != 1 or int(ficha["tablas"]) != 1 or not MiNivel.se_conocen("tomas"):
			motivo = "el rival recuerda cada partida"
		elif MiNivel.vencido("tomas") or MiNivel.tablero_disponible("ebano"):
			motivo = "ganar una amistosa no da el sello ni el premio"
	MiNivel.anotar_encuentro("tomas", 1.0, true)
	if motivo.is_empty() and (not MiNivel.vencido("tomas") or not MiNivel.tablero_disponible("ebano") or MiNivel.tablero_disponible("jade")):
		motivo = "ganar por el nivel da el sello y solo el premio de ese rival"
	_restaurar(real)
	return motivo
