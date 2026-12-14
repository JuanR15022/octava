extends RefCounted
## Mide fotogramas de las pantallas reales, con audio y red de pruebas aislados por tools/check.sh.
## Criterio (0.8.1), para separar lo del juego de lo del equipo:
## - Entorno: se mide el bucle vacio (sin pantallas). Si su p95 pasa de 18 ms o algun cuadro vacio pasa de
##   25 ms, la toma se informa como no concluyente. En modo estricto hace falta una toma valida para aprobar.
## - Juego: el cuadro que construye la pantalla (el 0) tiene su propio tope, PRESUPUESTO_CREAR_MS: en el juego cae al
##   empezar el fundido entre pantallas. Todos los demas, PRESUPUESTO_MS. Antes de medir se precarga lo mismo que precarga
##   la entrada del juego (las piezas 2D), para no contar lecturas de disco que el jugador nunca ve.

const PRESUPUESTO_MS: float = 25.0
const PRESUPUESTO_CREAR_MS: float = 50.0
const VACIO_P95_MS: float = 18.0
const TEMAS: Array[String] = ["menu", "partida", "revision"]


func test_fotogramas_de_menu_partida_y_revision(arbol: SceneTree) -> String:
	var anteriores: int = Engine.max_fps
	Engine.max_fps = 60
	var tablero_menu: PantallaMenu = PantallaMenu.new()
	var juego: PantallaPartida = PantallaPartida.new()
	juego.config = {"modo": "amigo", "nivel": 1, "color": 0, "ritmo": "sin"}
	var revision: PantallaRevision = PantallaRevision.new()
	revision.partida = Partida.nueva()
	for jugada: int in Exhibicion.jugadas(4):
		revision.partida.jugar(jugada)
	var motor: MotorUci = MotorUci.new()
	if not motor.iniciar(Motores.stockfish()):
		tablero_menu.free()
		juego.free()
		revision.free()
		Engine.max_fps = anteriores
		return "no se pudo iniciar Stockfish para medir la revisión"
	revision.motor = motor
	revision._analizador.nodos = 1000
	## Como la entrada del juego (PantallaInicio): las doce piezas 2D ya rasterizadas.
	for indice: int in 12:
		Tablero.precargar_pieza(str(Ajustes.leer("piezas")), indice)
	var vacio: Array[float] = []
	await arbol.process_frame
	var previo: int = Time.get_ticks_usec()
	for _cuadro: int in 115:
		await arbol.process_frame
		var luego: int = Time.get_ticks_usec()
		vacio.append((luego - previo) / 1000.0)
		previo = luego
	vacio.sort()
	var vacio_p95: float = vacio[floori((vacio.size() - 1) * 0.95)]
	var cargado: bool = vacio_p95 > VACIO_P95_MS or vacio.back() > PRESUPUESTO_MS
	print("FLUIDEZ vacio | cuadros=%d | p95=%.2f ms | máx=%.2f ms%s" % [vacio.size(), vacio_p95, vacio.back(),
		" | ENTORNO CARGADO: toma no concluyente" if cargado else ""])
	var pantallas: Array[Control] = [tablero_menu, juego, revision]
	var incumplen: PackedStringArray = []
	var informe_entregado: bool = false
	for i: int in pantallas.size():
		var pantalla: Control = pantallas[i]
		await arbol.process_frame
		var anterior: int = Time.get_ticks_usec()
		arbol.root.add_child(pantalla)
		if i == 0:
			tablero_menu._empezar_exhibicion()
			tablero_menu._espera = 0.0
		var construir_ms: float = (Time.get_ticks_usec() - anterior) / 1000.0
		var muestras: Array[float] = []
		var proceso_ms: Array[float] = []
		var cuadro_informe: int = -1
		for cuadro: int in (300 if i == 2 else 115):
			## El temporizador se ejecuta tras los _process del arbol, antes de la espera del siguiente cuadro.
			var inicio_cuadro: int = anterior
			arbol.create_timer(0.0).timeout.connect(func() -> void:
				proceso_ms.append((Time.get_ticks_usec() - inicio_cuadro) / 1000.0))
			await arbol.process_frame
			var ahora: int = Time.get_ticks_usec()
			muestras.append((ahora - anterior) / 1000.0)
			anterior = ahora
			if i == 1 and cuadro == 10:
				juego.tablero.jugada_elegida.emit(Notacion.de_uci(juego.partida.posicion, "e2e4"))
			if i == 2 and not revision._informe.is_empty():
				if cuadro_informe < 0:
					cuadro_informe = cuadro
					informe_entregado = true
				elif cuadro == cuadro_informe + 4:
					## Deja pasar la explicación automática y las tareas de salida del análisis antes del clic.
					revision.por_que()
				elif cuadro == cuadro_informe + 8:
					break
		pantalla.queue_free()
		## Pares intervalo/actividad del arbol. El cuadro 0 incluye la creacion, que se mide tambien por separado.
		var lentos_en: PackedStringArray = []
		for n: int in muestras.size():
			if muestras[n] > PRESUPUESTO_MS:
				lentos_en.append("%d:%.1f/%.1f" % [n, muestras[n], proceso_ms[n]])
		var crear: float = muestras[0]
		var resto: Array[float] = muestras.slice(1)
		resto.sort()
		var maximo: float = resto.back()
		var lentos: int = 0
		for ms: float in resto:
			lentos += int(ms > PRESUPUESTO_MS)
		print("FLUIDEZ %s | crear=%.2f ms (trabajo=%.2f ms) | cuadros=%d | p95=%.2f ms | máx=%.2f ms | >25 ms=%d%s%s" % [
			TEMAS[i], crear, construir_ms, resto.size(), resto[floori((resto.size() - 1) * 0.95)], maximo, lentos,
			" | informe=%d" % cuadro_informe if cuadro_informe >= 0 else "",
			" | cuadro:intervalo/arbol " + " ".join(lentos_en) if not lentos_en.is_empty() else ""])
		if maximo > PRESUPUESTO_MS or crear > PRESUPUESTO_CREAR_MS:
			incumplen.append(TEMAS[i])
	motor.cerrar()
	Engine.max_fps = anteriores
	if not informe_entregado:
		return "la revisión no entregó el análisis durante la medición"
	if OS.has_environment("OCTAVA_EXIGIR_FLUIDEZ"):
		if cargado:
			return "medición de fluidez no concluyente: el bucle vacío excedió su presupuesto"
		if not incumplen.is_empty():
			return "fotogramas de más de 25 ms (o pantalla que tarda más de 50 ms en crearse) en " + ", ".join(incumplen)
	return ""
