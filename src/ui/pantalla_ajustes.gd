class_name PantallaAjustes
extends Control
## Todos los ajustes en una pantalla, con el tablero de muestra al lado: lo que se cambia se ve y se oye al momento.
## Cambiar el idioma o el tamano obliga a rehacer la pantalla: por eso avisa con "recargar".

signal salir
signal recargar
signal guia

const MUESTRA: String = "r1bq1rk1/pp2bppp/2n1pn2/2pp4/3P1B2/2PBPN2/PP1N1PPP/R2QK2R w KQ - 0 8"

var tablero: Tablero
var _marco: Control
var _aviso: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margen: MarginContainer = MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado: String in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 40)
	add_child(margen)
	var todo: VBoxContainer = VBoxContainer.new()
	todo.add_theme_constant_override("separation", 16)
	margen.add_child(todo)
	var cabecera: HBoxContainer = HBoxContainer.new()
	cabecera.add_theme_constant_override("separation", 18)
	todo.add_child(cabecera)
	var volver: Button = Estilo.boton("←  " + tr("VOLVER"), func() -> void: salir.emit())
	cabecera.add_child(volver)
	cabecera.add_child(Estilo.titulo(tr("AJUSTES"), 36, Estilo.ORO))
	var fila: HBoxContainer = HBoxContainer.new()
	fila.add_theme_constant_override("separation", 28)
	fila.size_flags_vertical = Control.SIZE_EXPAND_FILL
	todo.add_child(fila)
	var rollo: ScrollContainer = ScrollContainer.new()
	rollo.custom_minimum_size.x = 640
	rollo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Con mando o teclado la lista baja sola hasta el ajuste que tiene el foco.
	rollo.follow_focus = true
	fila.add_child(rollo)
	var lista: VBoxContainer = VBoxContainer.new()
	lista.add_theme_constant_override("separation", 14)
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rollo.add_child(lista)

	var sonido: VBoxContainer = _seccion(lista, tr("AJ_SONIDO"))
	sonido.add_child(Estilo.fila(tr("AJ_VOLUMEN"), Estilo.deslizador(float(Ajustes.leer("volumen")),
		func(v: float) -> void: _volumen("volumen", v))))
	sonido.add_child(Estilo.fila(tr("AJ_VOLUMEN_EFECTOS"), Estilo.deslizador(float(Ajustes.leer("volumen_efectos")),
		func(v: float) -> void: _volumen("volumen_efectos", v))))
	sonido.add_child(Estilo.fila(tr("AJ_VOLUMEN_MUSICA"), Estilo.deslizador(float(Ajustes.leer("volumen_musica")),
		func(v: float) -> void: Ajustes.poner("volumen_musica", v))))
	sonido.add_child(_interruptor(tr("AJ_SILENCIAR_SIN_FOCO"), "silenciar_sin_foco"))

	var aspecto: VBoxContainer = _seccion(lista, tr("AJ_TABLERO_Y_PIEZAS"))
	var claves_tablero: Array[String] = []
	var nombres_tablero: Array[String] = []
	for clave: Variant in Estilo.TABLEROS:
		# Los tableros de premio aparecen cuando se ganan en la escalera de rivales.
		if not MiNivel.tablero_disponible(str(clave)):
			continue
		claves_tablero.append(str(clave))
		nombres_tablero.append(tr("TABLERO_" + str(clave).to_upper()))
	aspecto.add_child(Estilo.fila(tr("TABLERO"), _lista(nombres_tablero, claves_tablero.find(str(Ajustes.leer("tablero"))),
		func(i: int) -> void: Ajustes.poner("tablero", claves_tablero[i]))))
	var nombres_piezas: Array[String] = []
	for juego: String in Estilo.PIEZAS:
		nombres_piezas.append(tr("PIEZAS_" + juego.to_upper()))
	aspecto.add_child(Estilo.fila(tr("PIEZAS"), _lista(nombres_piezas, Estilo.PIEZAS.find(str(Ajustes.leer("piezas"))),
		func(i: int) -> void: Ajustes.poner("piezas", Estilo.PIEZAS[i]))))
	aspecto.add_child(_interruptor(tr("AJ_COORDENADAS"), "coordenadas"))
	aspecto.add_child(_interruptor(tr("AJ_DESTINOS"), "destinos"))
	aspecto.add_child(_interruptor(tr("AJ_LETRAS_ES"), "letras_es"))

	# Vista 3D: el tablero de muestra de la derecha cambia al momento, asi se ve lo que hace cada calidad.
	var tres_d: VBoxContainer = _seccion(lista, tr("AJ_VISTA_3D_T"))
	tres_d.add_child(_interruptor(tr("AJ_VISTA_3D"), "vista_3d"))
	var calidades: Array[String] = [tr("CALIDAD_0"), tr("CALIDAD_1"), tr("CALIDAD_2"), tr("CALIDAD_3")]
	tres_d.add_child(Estilo.fila(tr("AJ_CALIDAD_3D"), Estilo.selector(calidades, clampi(int(Ajustes.leer("calidad_3d")), 0, 3),
		func(i: int) -> void: Ajustes.poner("calidad_3d", i)), 420))
	var limites: Array[String] = []
	for limite: int in Calidad3D.LIMITES_FPS:
		limites.append(tr("FPS_PANTALLA") if limite == 0 else str(limite))
	tres_d.add_child(Estilo.fila(tr("AJ_LIMITE_FPS"), Estilo.selector(limites,
		maxi(0, Calidad3D.LIMITES_FPS.find(int(Ajustes.leer("limite_fps")))),
		func(i: int) -> void: Ajustes.poner("limite_fps", Calidad3D.LIMITES_FPS[i])), 380))
	var juegos_3d: Array[String] = []
	for juego: String in Piezas3D.JUEGOS_3D:
		juegos_3d.append(tr("PIEZAS_3D_" + juego.to_upper()))
	tres_d.add_child(Estilo.fila(tr("AJ_PIEZAS_3D"), Estilo.selector(juegos_3d, Piezas3D.JUEGOS_3D.find(Piezas3D.juego()),
		func(i: int) -> void: Ajustes.poner("piezas_3d", Piezas3D.JUEGOS_3D[i])), 380))
	var fondos_3d: Array[String] = []
	for ambiente: String in Fondo3D.AMBIENTES:
		fondos_3d.append(tr("FONDO_3D_" + ambiente.to_upper()))
	tres_d.add_child(Estilo.fila(tr("AJ_FONDO_3D"), Estilo.selector(fondos_3d, Fondo3D.AMBIENTES.find(Fondo3D.elegido()),
		func(i: int) -> void: Ajustes.poner("fondo_3d", Fondo3D.AMBIENTES[i])), 420))
	tres_d.add_child(_interruptor(tr("AJ_CAMARA_3D"), "camara_3d"))
	tres_d.add_child(_nota(tr("AJ_VISTA_3D_NOTA")))

	var movimiento: VBoxContainer = _seccion(lista, tr("AJ_MOVIMIENTO"))
	var velocidades: Array[String] = [tr("VEL_NINGUNA"), tr("VEL_LENTA"), tr("VEL_NORMAL"), tr("VEL_RAPIDA")]
	movimiento.add_child(Estilo.fila(tr("AJ_VELOCIDAD"), Estilo.selector(velocidades,
		_mas_cercano(Estilo.VELOCIDADES, float(Ajustes.leer("velocidad"))),
		func(i: int) -> void:
			Ajustes.poner("velocidad", Estilo.VELOCIDADES[i])
			_probar_jugada()), 380))
	movimiento.add_child(_interruptor(tr("MODO_SOBRIO"), "sobrio"))
	movimiento.add_child(_interruptor(tr("AJ_GIRO_AUTO"), "giro_auto"))
	movimiento.add_child(_interruptor(tr("AJ_CONFIRMAR_RENDICION"), "confirmar_rendicion"))

	var narrador: VBoxContainer = _seccion(lista, tr("AJ_NARRADOR_T"))
	# Mando general y, debajo, cada clase de comentario por separado: voz y texto, solo texto o apagado.
	var niveles: Array[String] = [tr("HABLAR_2"), tr("HABLAR_1"), tr("HABLAR_0")]
	narrador.add_child(Estilo.fila(tr("AJ_HABLAR"), Estilo.selector(niveles, 2 - Hablar.general(),
		func(i: int) -> void: Ajustes.poner("hablar", 2 - i)), 420))
	narrador.add_child(_nota(tr("AJ_HABLAR_NOTA")))
	var cortos: Array[String] = [tr("HABLAR_CORTO_2"), tr("HABLAR_CORTO_1"), tr("HABLAR_CORTO_0")]
	for categoria: String in ["rival", "narrador", "calidad"]:
		narrador.add_child(Estilo.fila(tr("AJ_HABLAR_" + categoria.to_upper()), Estilo.selector(cortos,
			2 - clampi(int(Ajustes.leer("hablar_" + categoria)), 0, 2),
			func(i: int) -> void: Ajustes.poner("hablar_" + categoria, 2 - i)), 330))
		if categoria == "calidad":
			narrador.add_child(_nota(tr("AJ_HABLAR_CALIDAD_NOTA")))
	# El texto del "por que" se pide con un boton y se muestra siempre: aqui solo se elige si ademas se dice.
	var solo_dos: Array[String] = [tr("HABLAR_CORTO_2"), tr("HABLAR_CORTO_1")]
	narrador.add_child(Estilo.fila(tr("AJ_HABLAR_POR_QUE"), Estilo.selector(solo_dos,
		0 if int(Ajustes.leer("hablar_por_que")) >= 2 else 1,
		func(i: int) -> void: Ajustes.poner("hablar_por_que", 2 - i)), 330))
	narrador.add_child(Estilo.fila(tr("AJ_VOLUMEN_VOZ"), Estilo.deslizador(float(Ajustes.leer("volumen_voz")),
		func(v: float) -> void: Ajustes.poner("volumen_voz", v))))
	var ritmos_voz: Array[String] = [tr("VEL_LENTA"), tr("AJ_VOZ_PAUSADA"), tr("VEL_NORMAL"), tr("VEL_RAPIDA"), tr("AJ_VOZ_125")]
	narrador.add_child(Estilo.fila(tr("AJ_VELOCIDAD_VOZ"), Estilo.selector(ritmos_voz,
		clampi(int(Ajustes.leer("velocidad_voz")), 0, ritmos_voz.size() - 1),
		func(i: int) -> void: Ajustes.poner("velocidad_voz", i))))
	var nombres_voz: Array[String] = []
	for clave: String in Voces.DE_NARRADOR:
		nombres_voz.append(Voces.nombre_de(clave))
	narrador.add_child(Estilo.fila(tr("AJ_VOZ_NARRADOR"), _lista(nombres_voz, Voces.DE_NARRADOR.find(str(Ajustes.leer("voz_narrador"))),
		func(i: int) -> void: Ajustes.poner("voz_narrador", Voces.DE_NARRADOR[i]))))
	# La voz propia de "Bot Juan": solo la enciende el dueno cuando su voz quede verificada. Apagado, habla con la de reemplazo.
	var voz_juan: CheckButton = _interruptor(tr("AJ_VOZ_JUAN"), "voz_juan_verificada")
	voz_juan.tooltip_text = tr("AJ_VOZ_JUAN_AYUDA")
	narrador.add_child(voz_juan)
	# Nada de creditos, topes ni gasto aqui: eso es asunto interno del programa (lo lleva src/voz/presupuesto_voz.gd
	# y queda en el registro). Al jugador solo le toca decidir quien habla, con que voz y a que volumen.
	var probar: Button = Estilo.boton(tr("AJ_VOZ_PROBAR"), func() -> void:
		# Probar es pedirla a proposito: suena aunque el mando general este en solo texto o en silencio.
		Voz.decir(tr("AJ_VOZ_PRUEBA"), "narrador", "", true))
	narrador.add_child(probar)

	var pantalla: VBoxContainer = _seccion(lista, tr("AJ_PANTALLA"))
	pantalla.add_child(Estilo.fila(tr("AJ_IDIOMA"), Estilo.selector(["Español", "English"],
		0 if str(Ajustes.leer("idioma")) == "es" else 1,
		func(i: int) -> void:
			Ajustes.poner("idioma", "es" if i == 0 else "en")
			recargar.emit())))
	pantalla.add_child(_interruptor(tr("AJ_PANTALLA_COMPLETA"), "pantalla_completa"))
	var escalas: Array[String] = ["90 %", "100 %", "115 %", "130 %", "150 %", "175 %", "200 %"]
	pantalla.add_child(Estilo.fila(tr("AJ_ESCALA"), Estilo.selector(escalas,
		_mas_cercano(Estilo.ESCALAS, float(Ajustes.leer("escala"))),
		func(i: int) -> void:
			Ajustes.poner("escala", Estilo.ESCALAS[i])
			recargar.emit()), 380))
	pantalla.add_child(_nota(tr("AJ_ESCALA_NOTA")))

	var pie: HBoxContainer = HBoxContainer.new()
	pie.add_theme_constant_override("separation", 14)
	lista.add_child(pie)
	pie.add_child(Estilo.boton(tr("GUIA_AJUSTES"), func() -> void: guia.emit()))
	pie.add_child(Estilo.boton(tr("AJ_RESTABLECER"), func() -> void:
		Ajustes.restablecer()
		recargar.emit()))
	_aviso = Label.new()
	_aviso.add_theme_color_override("font_color", Estilo.ROJO)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aviso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pie.add_child(_aviso)

	_marco = Control.new()
	_marco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marco.resized.connect(_acomodar)
	fila.add_child(_marco)
	tablero = Tablero3D.crear()
	tablero.interactivo = false
	_marco.add_child(tablero)
	tablero.poner(Posicion.desde_fen(MUESTRA))
	Ajustes.cambiado.connect(_al_cambiar)
	_acomodar()
	Estilo.enfocar(volver)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		salir.emit()


func _seccion(padre: Control, titulo: String) -> VBoxContainer:
	var partes: Array = Estilo.seccion(titulo)
	padre.add_child(partes[0])
	return partes[1]


## Un renglon de letra chica para explicar un ajuste.
func _nota(texto: String) -> Label:
	var nota: Label = Label.new()
	nota.text = texto
	nota.add_theme_color_override("font_color", Estilo.TEXTO_SUAVE)
	nota.add_theme_font_size_override("font_size", 15)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return nota


func _interruptor(texto: String, clave: String) -> CheckButton:
	var interruptor: CheckButton = CheckButton.new()
	interruptor.text = texto
	interruptor.button_pressed = bool(Ajustes.leer(clave))
	interruptor.toggled.connect(func(activo: bool) -> void:
		Sonido.tocar("ui_clic")
		Ajustes.poner(clave, activo))
	return interruptor


func _lista(textos: Array[String], elegido: int, al_cambiar: Callable) -> OptionButton:
	var lista: OptionButton = OptionButton.new()
	for texto: String in textos:
		lista.add_item(texto)
	lista.select(maxi(0, elegido))
	lista.item_selected.connect(al_cambiar)
	return lista


static func _mas_cercano(valores: Array[float], valor: float) -> int:
	var mejor: int = 0
	for i: int in valores.size():
		if absf(valores[i] - valor) < absf(valores[mejor] - valor):
			mejor = i
	return mejor


func _volumen(clave: String, valor: float) -> void:
	Ajustes.poner(clave, valor)
	Sonido.tocar("mover", Posicion.CABALLO)


func _al_cambiar(clave: String) -> void:
	if clave == "vista_3d" and Tablero3D.es_3d(tablero) != bool(Ajustes.leer("vista_3d")):
		while is_inside_tree() and tablero.ocupado_del_todo():
			await get_tree().process_frame
		if not is_inside_tree() or Tablero3D.es_3d(tablero) == bool(Ajustes.leer("vista_3d")):
			return
		tablero = Tablero3D.reemplazar(tablero, bool(Ajustes.leer("vista_3d")))
		_acomodar()
	tablero.aplicar_ajustes()
	_aviso.text = "" if Ajustes.ultimo_guardado_ok else tr("AJ_NO_SE_GUARDO")


## Una jugada de muestra para ver la velocidad elegida (ida y vuelta, para que el tablero quede igual).
func _probar_jugada() -> void:
	if tablero.ocupado:
		return
	var p: Posicion = Posicion.desde_fen(MUESTRA)
	tablero.poner(p)
	tablero.animar(Notacion.de_san(p, "Ne5"))


func _acomodar() -> void:
	var disponible: Vector2 = Tablero.hueco_de(_marco, size)
	var lado: float = floorf(minf(disponible.x, disponible.y) * 0.8 / 8.0) * 8.0
	tablero.cambiar_lado(maxf(240.0, lado))
	tablero.position = ((disponible - Vector2(tablero.lado, tablero.lado)) * 0.5).floor()
