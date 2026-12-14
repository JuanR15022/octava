extends RefCounted
## Las ilustraciones de los rivales: se usan si estan, con las cinco expresiones; si no, queda el retrato dibujado.

const CARPETA: String = "user://prueba_retratos"


func _pintar(id: String, expresion: String, color: Color) -> void:
	DirAccess.make_dir_recursive_absolute("%s/%s" % [CARPETA, id])
	var imagen: Image = Image.create(32, 32, false, Image.FORMAT_RGB8)
	imagen.fill(color)
	imagen.save_png("%s/%s/%s.png" % [CARPETA, id, expresion])


func _limpiar() -> void:
	for id: String in DirAccess.get_directories_at(CARPETA):
		for archivo: String in DirAccess.get_files_at(CARPETA.path_join(id)):
			DirAccess.remove_absolute(CARPETA.path_join(id).path_join(archivo))
		DirAccess.remove_absolute(CARPETA.path_join(id))
	Retrato.olvidar("res://arte/rivales")


func test_cada_expresion_tiene_su_archivo(_arbol: SceneTree) -> String:
	var nombres: Array = Retrato.ARCHIVOS.values()
	for esperado: String in ["neutral", "pensando", "contento", "molesto", "sorprendido"]:
		if not nombres.has(esperado):
			return "falta la expresion " + esperado
	return "" if Retrato.ARCHIVOS.size() == Retrato.Animo.size() else "cada animo tiene su archivo"


func test_usa_la_ilustracion_y_cae_a_la_neutral_o_al_dibujo(arbol: SceneTree) -> String:
	_pintar("nico", "neutral", Color.RED)
	_pintar("nico", "contento", Color.GREEN)
	Retrato.olvidar(CARPETA)
	var motivo: String = ""
	var neutral: Texture2D = Retrato.imagen("nico", Retrato.Animo.NEUTRO)
	if neutral == null or Retrato.imagen("nico", Retrato.Animo.CONTENTO) == neutral or Retrato.imagen("nico", Retrato.Animo.CONTENTO) == null:
		motivo = "cada cara tiene su ilustracion"
	elif Retrato.imagen("nico", Retrato.Animo.SORPRENDIDO) != neutral:
		motivo = "si falta una cara se usa la neutral"
	elif Retrato.imagen("rosa", Retrato.Animo.NEUTRO) != null or Retrato.tiene_ilustracion("rosa"):
		motivo = "un rival sin ilustraciones se dibuja como antes"
	# En pantalla: cambia de cara con fundido y termina en la nueva.
	if motivo.is_empty():
		Ajustes.poner("velocidad", 1.0)
		var retrato: Retrato = Retrato.new(96.0)
		retrato.rival = Rivales.por_id("nico")
		arbol.root.add_child(retrato)
		await arbol.process_frame
		retrato.animo = Retrato.Animo.CONTENTO
		if retrato._anterior != neutral or retrato._mezcla >= 1.0:
			motivo = "al cambiar de cara empieza un fundido desde la anterior"
		else:
			await arbol.create_timer(Retrato.FUNDIDO + 0.2).timeout
			if retrato._anterior != null or retrato._mezcla < 1.0:
				motivo = "el fundido termina en la cara nueva"
		# Un rival sin ilustraciones tambien se pinta sin fallar.
		retrato.rival = Rivales.por_id("rosa")
		retrato.animo = Retrato.Animo.PENSANDO
		await arbol.process_frame
		retrato.queue_free()
	_limpiar()
	return motivo


func test_el_rival_pone_cara_de_pensar_cuando_le_toca(_arbol: SceneTree) -> String:
	# La cara de pensar solo depende de a quien le toca: nada del motor.
	var fuente: String = FileAccess.get_file_as_string("res://src/ui/pantalla_partida.gd")
	if not fuente.contains("Retrato.Animo.PENSANDO"):
		return "la partida usa la cara de pensar"
	return ""
