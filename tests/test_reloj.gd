extends RefCounted
## Relojes con tiempo simulado.


func test_fischer(_arbol: SceneTree) -> String:
	var reloj: Reloj = Reloj.crear(Reloj.Modo.FISCHER, 60000, 2000)
	reloj.iniciar(Posicion.BLANCO)
	reloj.avanzar(5000)
	reloj.pulsar()
	if reloj.restante_ms[0] != 57000 or reloj.activo != Posicion.NEGRO:
		return "Fischer: 60 - 5 + 2 = 57 s; salio %d" % reloj.restante_ms[0]
	reloj.avanzar(500)
	reloj.pulsar()
	if reloj.restante_ms[1] != 61500:
		return "Fischer puede subir por encima del inicial: %d" % reloj.restante_ms[1]
	return ""


func test_bronstein(_arbol: SceneTree) -> String:
	var reloj: Reloj = Reloj.crear(Reloj.Modo.BRONSTEIN, 60000, 2000)
	reloj.iniciar(Posicion.BLANCO)
	reloj.avanzar(500)
	reloj.pulsar()
	if reloj.restante_ms[0] != 60000:
		return "Bronstein devuelve solo lo gastado: %d" % reloj.restante_ms[0]
	reloj.avanzar(5000)
	reloj.pulsar()
	if reloj.restante_ms[1] != 57000:
		return "Bronstein devuelve como mucho el incremento: %d" % reloj.restante_ms[1]
	return ""


func test_retraso(_arbol: SceneTree) -> String:
	var reloj: Reloj = Reloj.crear(Reloj.Modo.RETRASO, 60000, 2000)
	reloj.iniciar(Posicion.BLANCO)
	reloj.avanzar(1500)
	if reloj.restante_ms[0] != 60000:
		return "durante el retraso el reloj no baja"
	reloj.avanzar(1500)
	if reloj.restante_ms[0] != 59000:
		return "pasado el retraso baja lo que sobra: %d" % reloj.restante_ms[0]
	reloj.pulsar()
	reloj.avanzar(2000)
	if reloj.restante_ms[1] != 60000 or reloj.restante_ms[0] != 59000:
		return "el retraso se renueva en cada jugada y no suma tiempo"
	return ""


func test_bandera_pausa_y_sin_reloj(_arbol: SceneTree) -> String:
	var reloj: Reloj = Reloj.crear(Reloj.Modo.FISCHER, 3000, 1000)
	var caidas: Array[int] = []
	reloj.bandera.connect(func(color: int) -> void: caidas.append(color))
	reloj.iniciar(Posicion.BLANCO)
	reloj.avanzar(1000)
	reloj.pausar()
	reloj.avanzar(10000)
	if reloj.restante_ms[0] != 2000:
		return "en pausa el reloj no baja"
	reloj.reanudar()
	reloj.avanzar(2500)
	if reloj.caido != Posicion.BLANCO or reloj.restante_ms[0] != 0 or caidas != [Posicion.BLANCO]:
		return "deberia caer la bandera blanca una sola vez"
	reloj.pulsar()
	reloj.avanzar(1000)
	reloj.reanudar()
	if reloj.restante_ms[1] != 3000 or reloj.restante_ms[0] != 0 or reloj.activo != -1:
		return "tras caer la bandera el reloj queda quieto"
	var libre: Reloj = Reloj.crear(Reloj.Modo.SIN_RELOJ, 0)
	libre.iniciar(Posicion.BLANCO)
	libre.avanzar(999999)
	if libre.caido != -1 or libre.activo != -1:
		return "sin reloj no pasa nada"
	return ""


func test_ventaja_de_tiempo_y_textos(_arbol: SceneTree) -> String:
	var reloj: Reloj = Reloj.crear(Reloj.Modo.FISCHER, 300000, 0)
	reloj.restante_ms[1] = 240000
	reloj.incremento_ms[1] = 5000
	reloj.iniciar(Posicion.NEGRO)
	reloj.avanzar(1000)
	reloj.pulsar()
	if reloj.restante_ms[1] != 244000 or reloj.restante_ms[0] != 300000:
		return "cada color puede tener su tiempo y su incremento"
	if Reloj.texto(300000) != "5:00" or Reloj.texto(9400) != "0:09.4" or Reloj.texto(3723000) != "1:02:03":
		return "texto del reloj: %s %s %s" % [Reloj.texto(300000), Reloj.texto(9400), Reloj.texto(3723000)]
	if Reloj.texto(59001) != "1:00" or Reloj.texto(0) != "0:00.0":
		return "el reloj redondea hacia arriba: %s %s" % [Reloj.texto(59001), Reloj.texto(0)]
	if Reloj.texto_pgn(298000) != "[%clk 0:04:58]":
		return "etiqueta de PGN: %s" % Reloj.texto_pgn(298000)
	return ""
