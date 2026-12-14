extends RefCounted
## Regla de Juan (10 dic 2026): en una partida normal no hay NINGUNA ayuda. Ni clase de jugada, ni barra o numero de
## evaluacion, ni flechas, ni narrador que delate si una jugada fue buena o mala. Todo eso va en la revision, al
## final. La unica excepcion es el entrenador, que el jugador enciende a proposito, nunca vale en partidas que
## cuentan para el nivel y se avisa en pantalla. Estas pruebas lo garantizan.

## Palabras que valoran una jugada: ninguna frase del narrador en vivo puede llevarlas.
const VALORAN: Array[String] = ["buena", "mala", "mejor", "peor", "error", "imprecis", "brillante", "gran jugada", "sin defensa",
	"gratis", "colgad", "regal", "acierto", "good", "bad", "best", "worst", "mistake", "blunder", "inaccura", "brilliant",
	"great move", "undefended", "free piece", "hanging"]
## Renglones de hechos que serian ayuda si llegaran al redactor durante la partida.
const HECHOS_QUE_VALORAN: Array[String] = ["sin defensa", "atacada", "ataca:", "Material", "mate forzado", "Respuesta esperada"]


func test_las_frases_en_vivo_no_valoran_la_jugada(_arbol: SceneTree) -> String:
	if Narrador.VARIANTES.has("SUELTA"):
		return "el narrador en vivo no comenta piezas sueltas: eso delata un error"
	for idioma: String in ["es", "en"]:
		TranslationServer.set_locale(idioma)
		for tipo: String in Narrador.VARIANTES:
			for n: int in int(Narrador.VARIANTES[tipo]):
				var plantilla: String = str(TranslationServer.translate("NAR_%s_%d" % [tipo, n])).to_lower()
				for palabra: String in VALORAN:
					if palabra in plantilla:
						TranslationServer.set_locale("es")
						return "NAR_%s_%d (%s) valora la jugada con «%s»" % [tipo, n, idioma, palabra]
	TranslationServer.set_locale("es")
	return ""


func test_el_narrador_calla_ante_una_pieza_regalada(_arbol: SceneTree) -> String:
	# El caballo negro de e4 esta regalado: el peon de d3 lo captura gratis. Para el narrador en vivo no hay nada que decir.
	var p: Posicion = Posicion.desde_fen("rnbqkb1r/pppppppp/8/8/4n3/3P4/PPP1PPPP/RNBQKBNR w KQkq - 0 3")
	var j: int = Notacion.de_san(p, "dxe4")
	var completos: Dictionary = PorQue.hechos(p, j, PackedStringArray(), {}, Notacion.LETRAS_PGN)
	if not bool(completos.get("captura_libre", false)):
		return "la posicion de la prueba debe tener una pieza sin defensa"
	var narrador: Narrador = Narrador.new()
	if not narrador.comentar(p, j, 20, "", Notacion.LETRAS_PGN).is_empty():
		return "capturar una pieza regalada no se comenta durante la partida"
	var visibles: Dictionary = Narrador.hechos_visibles(p, j, Notacion.LETRAS_PGN)
	for clave: String in ["cuelga", "atacadas", "captura_libre", "saldo", "respuesta", "mate_en", "cp", "con_linea"]:
		if visibles.has(clave):
			return "los hechos visibles no pueden llevar «%s»" % clave
	var texto: String = Redactor.hechos_en_texto(visibles)
	for renglon: String in HECHOS_QUE_VALORAN:
		if renglon in texto:
			return "al redactor en vivo no le puede llegar «%s»: %s" % [renglon, texto]
	if not "dxe4" in texto or not "caballo" in texto:
		return "lo que se ve si se cuenta (la jugada y lo que captura): " + texto
	return ""


func _pantalla(arbol: SceneTree, config: Dictionary) -> PantallaPartida:
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = config
	arbol.root.add_child(pantalla)
	return pantalla


func test_partida_normal_sin_ninguna_ayuda(arbol: SceneTree) -> String:
	Ajustes.poner("velocidad", 0.0)
	Ajustes.poner("hablar_calidad", 0)
	Ajustes.poner("ia_redacta", true)
	var pedidos: Array[String] = []
	Redactor.transporte = func(cuerpo: Dictionary, al_terminar: Callable) -> void:
		for mensaje: Variant in cuerpo["messages"]:
			pedidos.append(str((mensaje as Dictionary)["content"]))
		al_terminar.call("")
	var clases: Array[String] = []
	for clave: String in Medida.CLAVES:
		clases.append(str(TranslationServer.translate("CLASE_" + clave)).to_lower())
	var pantalla: PantallaPartida = _pantalla(arbol, {"modo": "amigo", "nivel": 1, "color": 0, "ritmo": "sin"})
	var motivo: String = ""
	# Las blancas regalan la dama, las negras la capturan, y despues hay cambios, un jaque y un enroque.
	for san: String in "e4 e5 Qh5 Nc6 Qxf7+ Kxf7 Nf3 Nf6 Bc4+ d5 exd5 Nxd5 O-O Be6 Bxd5 Bxd5 Nxe5+ Nxe5".split(" "):
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
		var dicho: String = pantalla._comentario.text.to_lower()
		for palabra: String in VALORAN + clases:
			if not palabra.is_empty() and palabra in dicho:
				motivo = "tras %s el narrador valoro la jugada: %s" % [san, pantalla._comentario.text]
		if pantalla._entrenador != null or pantalla._ayuda.visible or pantalla._juicio.visible:
			motivo = "en una partida normal no hay entrenador ni avisos de calidad"
		if not pantalla.tablero.marcas.is_empty():
			motivo = "en una partida normal no se marca ninguna casilla ni jugada (tras %s)" % san
		if not motivo.is_empty():
			break
	# En vivo ya no se le pide nada al redactor: un modelo podria opinar de la jugada. Solo frases hechas.
	if motivo.is_empty() and not pedidos.is_empty():
		motivo = "en plena partida no se le pide nada al redactor (%d pedidos)" % pedidos.size()
	for pedido: String in pedidos:
		for renglon: String in HECHOS_QUE_VALORAN:
			if renglon in pedido and motivo.is_empty():
				motivo = "al redactor le llego un hecho que valora la jugada («%s»)" % renglon
	# Ni barra ni numero de evaluacion en la pantalla de la partida.
	if motivo.is_empty() and not pantalla.find_children("*", "ProgressBar", true, false).is_empty():
		motivo = "la partida no lleva barra de evaluacion"
	pantalla.queue_free()
	Redactor.transporte = Callable()
	Ajustes.poner("velocidad", 1.0)
	return motivo


func test_el_codigo_de_la_partida_no_conoce_el_analisis(_arbol: SceneTree) -> String:
	# La pantalla de la partida no puede ni nombrar las piezas del analisis: asi una pista no se cuela por descuido.
	var fuente: String = FileAccess.get_file_as_string("res://src/ui/pantalla_partida.gd")
	if fuente.is_empty():
		return "no se pudo leer la pantalla de la partida"
	for prohibido: String in ["Analizador", "Medida.", "Momentos.", "ganar_antes", "ganar_despues", "COLOR_CLASE", "CLASE_",
			"mejor_san", "mejor_uci", ".marcar(", "PorQue.explicar", "Errores."]:
		if prohibido in fuente:
			return "pantalla_partida.gd usa «%s»: eso es de la revision, no de la partida" % prohibido
	return ""


func test_el_entrenador_solo_con_permiso_y_avisado(arbol: SceneTree) -> String:
	Ajustes.poner("velocidad", 0.0)
	var motivo: String = ""
	# Apagado de fabrica.
	if int(Ajustes.DEFECTO["hablar_calidad"]) != 0 or int(Ajustes.DEFECTO["hablar_rival"]) != 2:
		motivo = "de fabrica: avisos de calidad apagados y el rival con sus frases encendido"
	# Encendido, pero en una partida que cuenta para el nivel o con un amigo: no hay entrenador.
	Ajustes.poner("hablar_calidad", 2)
	for config: Dictionary in [{"modo": "bot", "nivel": 1, "color": 0, "ritmo": "sin", "clasificada": true},
			{"modo": "amigo", "nivel": 1, "color": 0, "ritmo": "sin"}]:
		var normal: PantallaPartida = _pantalla(arbol, config)
		if motivo.is_empty() and (normal.con_ayuda() or normal._entrenador != null or normal._ayuda.visible):
			motivo = "el entrenador no puede estar en una partida con clasificacion ni entre dos personas"
		normal.queue_free()
	if not FileAccess.file_exists(Motores.stockfish()):
		print("  (resto saltado: falta el motor)")
		Ajustes.poner("hablar_calidad", 0)
		Ajustes.poner("velocidad", 1.0)
		return motivo
	# Partida de practica contra el bot con el entrenador encendido: se avisa en pantalla y juzga la jugada.
	var practica: PantallaPartida = _pantalla(arbol, {"modo": "bot", "nivel": 1, "color": 0, "ritmo": "sin"})
	if motivo.is_empty() and (practica._entrenador == null or not practica._ayuda.visible):
		motivo = "con la ayuda encendida la partida de practica lleva entrenador y lo dice en pantalla"
	if motivo.is_empty():
		practica._jugar(Notacion.de_san(practica.partida.posicion, "e4"))
		var inicio: int = Time.get_ticks_msec()
		while not practica._juicio.visible and Time.get_ticks_msec() - inicio < 30000:
			await arbol.process_frame
		var juicio: String = practica._juicio.text
		if not practica._juicio.visible or not "e4" in juicio:
			motivo = "el entrenador debe juzgar la jugada hecha: «%s»" % juicio
		elif not PorQue.validar(juicio, {"sans": PackedStringArray(["e4"]), "casillas": PackedStringArray(["e4"])}):
			motivo = "el aviso solo puede nombrar la jugada hecha, nunca la que habia que hacer: " + juicio
		elif not practica.tablero.marcas.is_empty():
			motivo = "ni con entrenador se muestran flechas ni casillas"
	# Si se apaga la ayuda, la siguiente partida vuelve a ir sin nada.
	Ajustes.poner("hablar_calidad", 0)
	practica.empezar({"modo": "bot", "nivel": 1, "color": 0, "ritmo": "sin"})
	if motivo.is_empty() and (practica._entrenador != null or practica._ayuda.visible or practica._juicio.visible):
		motivo = "al apagar la ayuda, la partida nueva va sin entrenador"
	practica.queue_free()
	Ajustes.poner("velocidad", 1.0)
	return motivo


func test_el_juicio_del_entrenador(_arbol: SceneTree) -> String:
	var antes: Dictionary = {"cp": 40, "mejor": "e2e4"}
	if Entrenador.clase_de(antes, {"cp": -35}, "e2e4") != Medida.Clase.MEJOR:
		return "la jugada que el motor preferia es la mejor"
	if Entrenador.clase_de(antes, {"cp": -38}, "d2d4") > Medida.Clase.BUENA:
		return "una jugada que casi no pierde nada es buena"
	if Entrenador.clase_de(antes, {"cp": 500}, "g2g4") != Medida.Clase.ERROR_GRAVE:
		return "regalar una pieza es un error grave"
	if Entrenador.clase_de({"mate": 2, "mejor": "d1h5"}, {"mate": 0, "mejor": ""}, "d1h5") != Medida.Clase.MEJOR:
		return "dar el mate es la mejor"
	if Entrenador.clase_de({"mate": 1, "mejor": "d1h5"}, {"cp": 0, "mejor": ""}, "a2a3") != Medida.Clase.ERROR_GRAVE:
		return "dejar escapar un mate y quedar en tablas es un error grave"
	for idioma: String in ["es", "en"]:
		TranslationServer.set_locale(idioma)
		for clase: int in [Medida.Clase.MEJOR, Medida.Clase.EXCELENTE, Medida.Clase.BUENA, Medida.Clase.IMPRECISION, Medida.Clase.ERROR,
				Medida.Clase.ERROR_GRAVE]:
			var frase: String = Entrenador.frase(clase, "Cf3")
			if frase.count("Cf3") != 1 or not PorQue.validar(frase, {"sans": PackedStringArray(["Cf3"]), "casillas": PackedStringArray()}):
				TranslationServer.set_locale("es")
				return "el aviso nombra solo la jugada hecha: " + frase
	TranslationServer.set_locale("es")
	return ""


func test_cada_voz_se_apaga_por_separado(arbol: SceneTree) -> String:
	var dichos: Array[String] = []
	Voz.transporte = func(texto: String, _voz: String, _modelo: String, al_terminar: Callable) -> void:
		dichos.append(texto)
		al_terminar.call(200, PackedByteArray([1]))
	Voz.presupuesto = PresupuestoVoz.new()
	Voz.presupuesto.ruta = "user://prueba_voz_gasto.json"
	Voz._fallo_hasta = 0
	var motivo: String = ""
	Ajustes.poner("hablar", 2)
	for categoria: String in Hablar.CATEGORIAS:
		Ajustes.poner("hablar_" + categoria, 2)
	# Cada categoria por separado.
	for categoria: String in Hablar.CATEGORIAS:
		Ajustes.poner("hablar_" + categoria, 1)
		for otra: String in Hablar.CATEGORIAS:
			var frase: String = "prueba %s con %s en solo texto" % [otra, categoria]
			var hablo: bool = Hablar.decir(otra, frase)
			if hablo != (otra != categoria) or Hablar.voz(otra) != (otra != categoria) or not Hablar.texto(otra):
				motivo = "bajar «%s» a solo texto solo calla a esa: fallo con «%s»" % [categoria, otra]
		Ajustes.poner("hablar_" + categoria, 0)
		if Hablar.voz(categoria) or Hablar.texto(categoria) != (categoria == "por_que"):
			motivo = "apagar «%s» quita su voz y su texto (el por que siempre se escribe)" % categoria
		Ajustes.poner("hablar_" + categoria, 2)
	# El mando general manda sobre todas.
	Ajustes.poner("hablar", 1)
	for categoria: String in Hablar.CATEGORIAS:
		if Hablar.voz(categoria) or not Hablar.texto(categoria) or Hablar.decir(categoria, "general en solo texto " + categoria):
			motivo = "con el mando general en solo texto nadie habla y todo se escribe"
	Ajustes.poner("hablar", 0)
	if Hablar.texto("narrador") or Hablar.texto("rival") or Hablar.texto("calidad") or Hablar.voz("por_que"):
		motivo = "silencio total: ni voz ni comentarios escritos"
	Ajustes.poner("hablar", 2)
	# El boton rapido de la partida recorre los tres estados y, en silencio, el narrador no escribe.
	Ajustes.poner("velocidad", 0.0)
	var pantalla: PantallaPartida = _pantalla(arbol, {"modo": "amigo", "nivel": 1, "color": 0, "ritmo": "sin"})
	var vistos: Array[int] = []
	for vuelta: int in 3:
		pantalla._boton_hablar.pressed.emit()
		vistos.append(Hablar.general())
		if pantalla._boton_hablar.text != pantalla.tr("HABLAR_%d" % Hablar.general()):
			motivo = "el boton rapido debe decir como quedo: " + pantalla._boton_hablar.text
	if vistos != [1, 0, 2]:
		motivo = "el boton rapido pasa por solo texto, silencio y voz: %s" % str(vistos)
	Ajustes.poner("hablar_narrador", 0)
	for san: String in "e4 e5 Qh5 Nc6 Qxf7+".split(" "):
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
	if not pantalla._comentario.text.is_empty():
		motivo = "con el narrador apagado no hay comentario ni escrito"
	Ajustes.poner("hablar_narrador", 2)
	pantalla.queue_free()
	Ajustes.poner("velocidad", 1.0)
	Voz.transporte = Callable()
	Voz.presupuesto = PresupuestoVoz.new()
	Guardado.borrar("user://prueba_voz_gasto.json")
	DirAccess.make_dir_recursive_absolute(Voz.CARPETA)
	for archivo: String in DirAccess.get_files_at(Voz.CARPETA):
		DirAccess.remove_absolute(Voz.CARPETA.path_join(archivo))
	return motivo
