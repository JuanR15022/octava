extends RefCounted
## Precarga 3D (0.8.1): lo que el primer tablero 3D leeria del disco en el cuadro en que se crea la pantalla se lee
## antes, en otro hilo, y lo que se arma (mallas, materiales, cielo y mesa) va de a un paso por cuadro.


func test_sin_vista_3d_no_lee_nada(_arbol: SceneTree) -> String:
	Precarga3D.reiniciar()
	Ajustes.poner("vista_3d", false)
	Precarga3D.empezar()
	if not Precarga3D.terminada():
		return "con la vista 2D no hay nada que precargar"
	Precarga3D.reiniciar()
	return ""


func test_con_vista_3d_lee_en_otro_hilo_y_arma_por_pasos(arbol: SceneTree) -> String:
	Precarga3D.reiniciar()
	Ajustes.poner("vista_3d", true)
	var rutas: PackedStringArray = Precarga3D.rutas()
	var motivo: String = ""
	if not "res://arte/piezas3d/relieve.jpg" in rutas or rutas.size() < 4:
		motivo = "debe leer las texturas de las piezas y de la mesa del ambiente"
	Precarga3D.empezar()
	var pasos: int = 0
	var inicio: int = Time.get_ticks_msec()
	var peor_ms: float = 0.0
	while motivo.is_empty() and not Precarga3D.terminada():
		var antes: int = Time.get_ticks_usec()
		Precarga3D.paso()
		peor_ms = maxf(peor_ms, (Time.get_ticks_usec() - antes) / 1000.0)
		pasos += 1
		await arbol.process_frame
		if Time.get_ticks_msec() - inicio > 10000:
			motivo = "la precarga no termino en 10 s"
	if motivo.is_empty() and pasos < 2:
		motivo = "lo que se arma debe ir repartido en varios cuadros, no en uno"
	if motivo.is_empty():
		for ruta: String in rutas:
			if not ResourceLoader.has_cached(ruta):
				motivo = "al terminar, %s debe quedar leido (y guardado: si no, Godot lo suelta)" % ruta
				break
	if motivo.is_empty():
		## Ya precargado, crear un tablero 3D no vuelve a leer del disco.
		var antes: int = Time.get_ticks_usec()
		var tablero: Tablero3D = Tablero3D.crear_con(true) as Tablero3D
		tablero.lado = 480.0
		arbol.root.add_child(tablero)
		var ms: float = (Time.get_ticks_usec() - antes) / 1000.0
		tablero.queue_free()
		print("PRECARGA 3D | pasos=%d | peor paso=%.1f ms | crear tablero 3D=%.1f ms" % [pasos, peor_ms, ms])
	Precarga3D.reiniciar()
	Ajustes.poner("vista_3d", Ajustes.DEFECTO["vista_3d"])
	await arbol.process_frame
	return motivo


func test_al_cambiar_el_ambiente_se_precarga_el_nuevo(arbol: SceneTree) -> String:
	var vista_anterior: bool = bool(Ajustes.leer("vista_3d"))
	var fondo_anterior: String = Fondo3D.elegido()
	Precarga3D.reiniciar()
	Ajustes.poner("vista_3d", true)
	var motivo: String = ""
	for cual: String in ["estudio", "sala"]:
		Ajustes.poner("fondo_3d", cual)
		Precarga3D.empezar()
		if Precarga3D.terminada():
			motivo = "el cambio de ambiente debe preparar %s" % cual
			break
		var limite: int = Time.get_ticks_msec() + 10000
		while not Precarga3D.paso() and Time.get_ticks_msec() < limite:
			await arbol.process_frame
		if not Precarga3D.terminada() or not ResourceLoader.has_cached(Fondo3D.RUTA % [cual, "cielo.exr"]):
			motivo = "la precarga de %s debe dejar listo su cielo" % cual
			break
	Precarga3D.reiniciar()
	Ajustes.poner("vista_3d", vista_anterior)
	Ajustes.poner("fondo_3d", fondo_anterior)
	return motivo
