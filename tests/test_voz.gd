extends RefCounted
## La voz y el redactor, sin red: el tope corta, la cache acierta, las voces clonadas quedan bloqueadas, el respaldo
## entra cuando el servicio falla y el redactor no puede decir nada que no este en los hechos.

const RUTA_GASTO: String = "user://prueba_voz_gasto.json"

var _pedidos: Array[Dictionary] = []
var _locales: Array[String] = []
var _codigo: int = 200


func _vaciar_cache() -> void:
	DirAccess.make_dir_recursive_absolute(Voz.CARPETA)
	for archivo: String in DirAccess.get_files_at(Voz.CARPETA):
		DirAccess.remove_absolute(Voz.CARPETA.path_join(archivo))


func _preparar() -> void:
	_pedidos.clear()
	_locales.clear()
	_codigo = 200
	Guardado.borrar(RUTA_GASTO)
	_vaciar_cache()
	Voz.presupuesto = PresupuestoVoz.new()
	Voz.presupuesto.ruta = RUTA_GASTO
	Voz._fallo_hasta = 0
	Voz._en_curso = {}
	Voz._pendiente = {}
	Voz.transporte = func(texto: String, voz_id: String, modelo: String, al_terminar: Callable) -> void:
		_pedidos.append({"texto": texto, "voz": voz_id, "modelo": modelo})
		al_terminar.call(_codigo, PackedByteArray([1, 2, 3]) if _codigo == 200 else PackedByteArray())
	Voz.respaldo = func(texto: String) -> bool:
		_locales.append(texto)
		return true
	Ajustes.poner("hablar", Hablar.Nivel.VOZ)


func _soltar() -> void:
	Ajustes.poner("hablar", Hablar.Nivel.VOZ)
	Voz.transporte = Callable()
	Voz.respaldo = Callable()
	Voz._fallo_hasta = 0
	Voz.presupuesto = PresupuestoVoz.new()
	Guardado.borrar(RUTA_GASTO)
	_vaciar_cache()


func test_ritmos_de_voz_conservan_los_indices_guardados(_arbol: SceneTree) -> String:
	var previo: int = int(Ajustes.leer("velocidad_voz"))
	var ritmos: Array[float] = [0.8, 0.92, 1.0, 1.12, 1.25]
	var motivo: String = ""
	var altavoz: AudioStreamPlayer = AudioStreamPlayer.new()
	for i: int in ritmos.size():
		Ajustes.poner("velocidad_voz", i)
		if not is_equal_approx(VozRevision.velocidad(), ritmos[i]):
			motivo = "ritmo inesperado para la opcion %d" % i
		Voz.ajustar_ritmo(altavoz, ritmos[i])
		if i == 2:
			if altavoz.bus != &"Voz":
				motivo = "la voz normal no debe filtrarse"
		else:
			var indice: int = AudioServer.get_bus_index(altavoz.bus)
			if indice < 0 or AudioServer.get_bus_send(indice) != &"Voz" or not is_equal_approx(altavoz.pitch_scale * Voz._tono.pitch_scale, 1.0):
				motivo = "la voz cambia de tono o se salta el volumen de voz"
	altavoz.free()
	Ajustes.poner("velocidad_voz", previo)
	return motivo


func test_ritmo_reutiliza_el_bus_y_el_efecto(_arbol: SceneTree) -> String:
	var altavoz: AudioStreamPlayer = AudioStreamPlayer.new()
	Voz.ajustar_ritmo(altavoz, 0.8)
	var cantidad: int = AudioServer.bus_count
	var indice: int = AudioServer.get_bus_index(&"VozEstudio")
	## Simula volver a crear la voz con la mezcla de audio ya configurada.
	Voz._tono = null
	Voz.ajustar_ritmo(altavoz, 1.25)
	altavoz.free()
	if AudioServer.bus_count != cantidad or AudioServer.get_bus_effect_count(indice) != 1:
		return "se duplico el bus de estudio o el compensador"
	if AudioServer.get_bus_effect(indice, 0) != Voz._tono or not is_equal_approx(Voz._tono.pitch_scale, 0.8):
		return "la voz no ajusta el efecto del bus que se oye"
	return ""


func test_presupuesto_corta_y_se_renueva(_arbol: SceneTree) -> String:
	var p: PresupuestoVoz = PresupuestoVoz.new()
	p.ruta = RUTA_GASTO
	Guardado.borrar(RUTA_GASTO)
	if PresupuestoVoz.costo("0123456789", "eleven_flash_v2_5") != 5 or PresupuestoVoz.costo("abc", "eleven_flash_v2_5") != 2 \
			or PresupuestoVoz.costo("abc", "otro") != 3:
		return "costo: medio credito por caracter en el modelo rapido, redondeado hacia arriba; uno en los demas"
	if not p.puede(2000, "2026-12-10") or p.puede(2001, "2026-12-10"):
		return "el tope diario es de 2.000 creditos"
	p.anotar(1500, "2026-12-10")
	if p.puede(501, "2026-12-10") or not p.puede(500, "2026-12-10"):
		return "lo gastado hoy cuenta para el tope diario"
	if not p.puede(2000, "2026-12-11") or p.gastado_mes("2026-12-11") != 1500 or p.gastado_dia("2026-12-11") != 0:
		return "al dia siguiente el tope diario vuelve a cero y el del mes sigue"
	# Quince dias gastando el maximo llenan el mes.
	for dia: int in range(11, 26):
		p.anotar(1900, "2026-12-%02d" % dia)
	if p.gastado_mes("2026-12-26") != 30000 or p.puede(1, "2026-12-26") or p.aviso("2026-12-26") != 100:
		return "al llegar a 30.000 en el mes no cabe ni un credito mas: %d" % p.gastado_mes("2026-12-26")
	if not p.puede(100, "2027-01-01") or p.gastado_mes("2027-01-01") != 0:
		return "al cambiar el mes la cuenta vuelve a cero"
	p.poner_tope(999999)
	if p.tope_mes != PresupuestoVoz.TOPE_MES_MAXIMO:
		return "el tope no se puede subir por encima de 30.000"
	p.poner_tope(5000)
	p.anotar(2000, "2027-01-01")
	p.anotar(2000, "2027-01-02")
	if p.aviso("2027-01-02") != 80 or p.puede(1001, "2027-01-03") or not p.puede(1000, "2027-01-03"):
		return "con el tope bajado a 5.000 se corta antes y avisa al 80 %"
	# Lo anotado queda en disco: otra sesion lo lee.
	var otra: PresupuestoVoz = PresupuestoVoz.new()
	otra.ruta = RUTA_GASTO
	otra.cargar()
	Guardado.borrar(RUTA_GASTO)
	if otra.gastado_mes("2027-01-02") != 4000:
		return "el gasto debe sobrevivir a cerrar el programa"
	return ""


func test_voces_clonadas_bloqueadas(_arbol: SceneTree) -> String:
	if Voces.CLONADAS.size() != 3:
		return "la lista vigilada debe tener los tres ids de las voces clonadas"
	var vistos: Dictionary = {}
	for clave: Variant in Voces.ESTANDAR.keys() + Voces.NATIVAS.keys():
		var voz_id: String = Voces.id_de(str(clave))
		if voz_id.is_empty() or vistos.has(voz_id) or voz_id in Voces.CLONADAS:
			return "voz estandar repetida, vacia o clonada: %s" % str(clave)
		vistos[voz_id] = true
	for personaje: String in ["narrador", "entrenador", "rival", "", "bot_juan"]:
		for clonada: String in Voces.CLONADAS:
			if Voces.permitida(clonada, personaje, false):
				return "sin el interruptor de verificacion nadie usa una voz clonada (%s)" % personaje
			if personaje != Voces.PERSONAJE_JUAN and Voces.permitida(clonada, personaje, true):
				return "solo Bot Juan puede usar una voz clonada, no «%s»" % personaje
	if not Voces.permitida(Voces.CLONADAS[0], Voces.PERSONAJE_JUAN, true):
		return "Bot Juan con el interruptor encendido si puede"
	if Voces.permitida("idQueNadieConoce123", "narrador", true) or Voces.permitida("", "narrador", true):
		return "un id que no esta en la lista de voces estandar se rechaza"
	for clave: String in Voces.DE_NARRADOR:
		if not Voces.ESTANDAR.has(clave):
			return "voz de narrador desconocida: " + clave
	for personaje: Variant in Voces.PERSONAJES:
		if not Voces.ESTANDAR.has(str(Voces.PERSONAJES[personaje])):
			return "personaje con voz desconocida: " + str(personaje)
	# Y por la puerta de verdad: aunque alguien pida una clave rara, la voz no sale.
	_preparar()
	var hablo: bool = Voz.decir("hola", "narrador", "no_existe")
	_soltar()
	if hablo or not _pedidos.is_empty():
		return "una voz que no esta en la lista no se manda a decir"
	return ""


func test_cache_gasto_y_respaldo(_arbol: SceneTree) -> String:
	_preparar()
	var motivo: String = ""
	var hoy: String = PresupuestoVoz.hoy()
	var frase: String = "[b]Dh5+[/b].\nBuena  idea."
	var hablado: String = "Dama a h cinco, con jaque. Buena idea."
	if Voz.limpiar(frase) != "Dh5+. Buena idea.":
		motivo = "limpiar quita formato y saltos: «%s»" % Voz.limpiar(frase)
	elif not Voz.decir(frase) or _pedidos.size() != 1 or Voz.ultimo_origen != "servicio":
		motivo = "la primera vez la frase se pide al servicio"
	elif str(_pedidos[0]["voz"]) != Voces.id_para("narrador", "", false) or str(_pedidos[0]["texto"]) != hablado:
		motivo = "al servicio va el texto limpio con la voz del narrador"
	elif Voz.presupuesto.gastado_mes(hoy) != hablado.length():
		motivo = "multilingüe cobra un crédito por carácter hablado: %d" % Voz.presupuesto.gastado_mes(hoy)
	elif not Voz.decir(frase) or _pedidos.size() != 1 or Voz.ultimo_origen != "cache" or Voz.presupuesto.gastado_mes(hoy) != hablado.length():
		motivo = "la segunda vez sale de la cache y no gasta"
	elif not Voz.decir(frase, "entrenador") or _pedidos.size() != 2 or str(_pedidos[1]["voz"]) != Voces.id_para("entrenador", "", false):
		motivo = "otra voz es otro audio: se pide aparte"
	if motivo.is_empty():
		# Con el tope del dia lleno no se pide nada nuevo: habla el respaldo local. La cache sigue sonando.
		Voz.presupuesto.anotar(PresupuestoVoz.TOPE_DIA, hoy)
		if not Voz.decir("Una frase nueva") or _pedidos.size() != 2 or Voz.ultimo_origen != "local" or _locales != ["Una frase nueva"]:
			motivo = "pasado el tope habla la voz local y no se pide nada"
		elif not Voz.decir(frase) or Voz.ultimo_origen != "cache":
			motivo = "pasado el tope, lo guardado sigue sonando"
	if motivo.is_empty():
		Ajustes.poner("hablar", Hablar.Nivel.TEXTO)
		if Voz.decir("Otra") or Voz.activa():
			motivo = "con el mando general en solo texto no se dice nada"
	_soltar()
	return motivo


func test_si_el_servicio_falla_entra_el_respaldo(_arbol: SceneTree) -> String:
	_preparar()
	_codigo = 401
	var motivo: String = ""
	var hoy: String = PresupuestoVoz.hoy()
	if not Voz.decir("Primera frase") or Voz.ultimo_origen != "local" or _locales != ["Primera frase"]:
		motivo = "si el servicio rechaza el pedido, la frase la dice la voz local"
	elif Voz.presupuesto.gastado_mes(hoy) != 0:
		motivo = "un pedido fallido no cuenta como gasto"
	elif Voz.servicio_disponible():
		motivo = "tras un fallo el servicio descansa un rato"
	else:
		_codigo = 200
		Voz.decir("Segunda frase")
		if _pedidos.size() != 1 or _locales.size() != 2:
			motivo = "mientras descansa no se le vuelve a pedir: habla el respaldo"
	_soltar()
	# Sin clave, sin transporte y sin voz local (asi corren las pruebas y las capturas) no hay voz que encender.
	if motivo.is_empty() and (Voz.disponible() or Claves.hay(Voz.VARIABLE)):
		motivo = "en pruebas no se lee ninguna clave real ni se usa la voz del sistema"
	return motivo


func test_la_notacion_se_dice_con_palabras(_arbol: SceneTree) -> String:
	_preparar()
	var idioma: String = TranslationServer.get_locale()
	TranslationServer.set_locale("es")
	Voz.decir("[b]Cxe5+[/b]. Después, O-O-O y gxh8=D#.")
	var motivo: String = ""
	if _pedidos.size() != 1:
		motivo = "debe llegar un pedido de voz"
	else:
		var hablado: String = str(_pedidos[0]["texto"])
		if hablado != "Caballo captura en e cinco, con jaque. Después, enroque largo y peón de g captura en h ocho, corona en dama, con mate.":
			motivo = "llegó al servicio: " + hablado
		elif _pedidos[0]["modelo"] != "eleven_multilingual_v2":
			motivo = "se debe pedir el modelo multilingüe"
	TranslationServer.set_locale(idioma)
	_soltar()
	return motivo


func test_la_captura_de_peon_conserva_su_columna(_arbol: SceneTree) -> String:
	var idioma: String = TranslationServer.get_locale()
	TranslationServer.set_locale("es")
	var desde_d: String = Voz.texto_para_voz("dxe5")
	var desde_f: String = Voz.texto_para_voz("fxe5")
	TranslationServer.set_locale(idioma)
	if desde_d != "Peón de d captura en e cinco" or desde_f != "Peón de f captura en e cinco":
		return "las capturas en la misma casilla se distinguen por su columna: %s / %s" % [desde_d, desde_f]
	return ""


func test_las_plantillas_habladas_no_contienen_notacion(_arbol: SceneTree) -> String:
	var notacion: RegEx = RegEx.create_from_string("[+#=]|(?<![a-zA-Z])x(?![a-zA-Z])|[a-h][1-8]|[0O]-[0O]")
	var frase_rival: RegEx = RegEx.create_from_string("^RIV_.+_(SALUDO|OTRA_VEZ|JAQUE|CAPTURA|GANA|PIERDE|TABLAS)(_ALT)?$")
	var idioma_anterior: String = TranslationServer.get_locale()
	var motivo: String = ""
	for archivo: String in ["textos", "aprender"]:
		var csv: FileAccess = FileAccess.open("res://i18n/%s.csv" % archivo, FileAccess.READ)
		while not csv.eof_reached() and motivo.is_empty():
			var fila: PackedStringArray = csv.get_csv_line()
			if fila.size() < 3:
				continue
			var clave: String = fila[0]
			if not clave.begins_with("NAR_") and not clave.begins_with("PQ_") and not clave.begins_with("CAL_") \
					and clave not in ["ENT_NO_SE", "AJ_VOZ_PRUEBA"] and frase_rival.search(clave) == null:
				continue
			for columna: int in [1, 2]:
				TranslationServer.set_locale("es" if columna == 1 else "en")
				var san: String = "Cxe5+" if columna == 1 else "Nxe5+"
				var frase: String = fila[columna].replace("%s", san).replace("%d", "2").replace("%%", "%")
				var hablada: String = Voz.texto_para_voz(frase)
				if hablada.is_empty() or notacion.search(hablada) != null:
					motivo = "%s deja una frase inválida: %s" % [clave, hablada]
	TranslationServer.set_locale(idioma_anterior)
	return motivo


func test_la_partida_presenta_al_rival_junto_a_su_reloj(arbol: SceneTree) -> String:
	var motivo: String = ""
	for color: int in [Posicion.BLANCO, Posicion.NEGRO]:
		var pantalla: PantallaPartida = PantallaPartida.new()
		pantalla.config = {"modo": "bot", "nivel": 1, "rival": "nico", "color": color, "ritmo": "sin"}
		arbol.root.add_child(pantalla)
		var jugador: Node = pantalla.find_child("jugador%d" % (1 - color), true, false)
		var retrato: Retrato = jugador.find_child("retrato_rival", true, false) as Retrato
		var presentacion: Control = pantalla.find_child("presentacion_rival", true, false) as Control
		if retrato == null or not retrato.visible or retrato.rival.get("id") != "nico":
			motivo = "el retrato de Nico debe estar junto al reloj de su color"
		elif presentacion == null or not presentacion.visible or not pantalla.tablero.interactivo:
			motivo = "la presentación debe verse al empezar y dejar mover las piezas"
		elif Hablar.voz("rival"):
			Voz.voz_iniciada.emit("Subtítulo de prueba", "nico", 1.0)
			if retrato._brillo <= 0.0 or pantalla._frase.text != "Subtítulo de prueba":
				motivo = "el audio del rival debe activar el brillo y su subtítulo"
		pantalla.queue_free()
		await arbol.process_frame
		if not motivo.is_empty():
			break
	return motivo


func test_el_subtitulo_espera_a_la_voz_y_conserva_el_respaldo(arbol: SceneTree) -> String:
	_preparar()
	# Prueba el camino del servicio: las frases de Nico no deben salir del audio que trae el programa.
	Voz.usar_frases = false
	var ajuste: int = Hablar.nivel("rival")
	Ajustes.poner("hablar_rival", Hablar.Nivel.VOZ)
	var respuestas: Array[Callable] = []
	Voz.transporte = func(_texto: String, _id: String, _modelo: String, responder: Callable) -> void:
		respuestas.append(responder)
	Voz.respaldo = Callable()
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = {"modo": "bot", "nivel": 1, "rival": "nico", "color": Posicion.BLANCO, "ritmo": "sin"}
	arbol.root.add_child(pantalla)
	var motivo: String = ""
	if respuestas.size() != 1 or not pantalla._frase.text.is_empty():
		motivo = "el saludo hablado espera a que empiece su audio"
	if respuestas.size() == 1:
		respuestas[0].call(200, PackedByteArray([1, 2, 3]))
		var saludo: String = pantalla._frase.text
		pantalla._decir_rival("JAQUE")
		pantalla._decir_rival("CAPTURA")
		if motivo.is_empty() and (saludo.is_empty() or pantalla._frase.text != saludo):
			motivo = "las frases pendientes no reemplazan el subtítulo de la voz que empezó"
		respuestas[1].call(200, PackedByteArray([1, 2, 3]))
		if motivo.is_empty() and pantalla._frase.text != saludo:
			motivo = "la voz descartada nunca muestra su subtítulo"
		respuestas[2].call(503, PackedByteArray())
		if motivo.is_empty() and pantalla._frase.text != pantalla._ultima_frase_rival:
			motivo = "si falla el servicio sin voz local la última frase se muestra como texto"
	pantalla.queue_free()
	await arbol.process_frame
	Ajustes.poner("hablar_rival", ajuste)
	Voz.usar_frases = true
	_soltar()
	return motivo


func test_la_clave_no_se_escribe_en_ningun_archivo(_arbol: SceneTree) -> String:
	var secreto: String = "clave-de-mentira-9f3a7c"
	Claves.forzadas = {Voz.VARIABLE: secreto, Redactor.VARIABLE: secreto}
	_preparar()
	Voz.decir("Frase con la clave puesta")
	Voz.presupuesto.guardar()
	Ajustes.poner("voz_tope", 20000)
	Ajustes.poner("voz_tope", 30000)
	var motivo: String = ""
	if not Claves.hay(Voz.VARIABLE):
		motivo = "la clave forzada debe leerse"
	for ruta: String in [Ajustes.RUTA, RUTA_GASTO]:
		if secreto in FileAccess.get_file_as_string(ruta):
			motivo = "la clave no puede quedar escrita en " + ruta
	Claves.forzadas = {}
	_soltar()
	return motivo


func _hechos() -> Array[Dictionary]:
	# Las blancas capturan la dama suelta de g5 con el alfil.
	var p: Posicion = Posicion.desde_fen("rnb1kbnr/pppp1ppp/8/4p1q1/4P3/3P4/PPP2PPP/RNBQKBNR w KQkq - 1 3")
	var varios: Array[Dictionary] = [PorQue.hechos(p, Notacion.de_san(p, "Bxg5"), PackedStringArray(), {}, Notacion.LETRAS_ES)]
	return varios


func test_el_redactor_no_puede_inventar(_arbol: SceneTree) -> String:
	var hechos: Array[Dictionary] = _hechos()
	var plantilla: String = PorQue.explicar_buena(hechos[0])
	var san: String = str(hechos[0]["san"])
	if san != "Axg5" or plantilla.is_empty():
		return "hechos de la prueba: %s / %s" % [san, plantilla]
	var texto_hechos: String = Redactor.hechos_en_texto(hechos[0])
	if not "Axg5" in texto_hechos or not "dama" in texto_hechos or not "sin defensa" in texto_hechos:
		return "los hechos en texto deben decir la jugada y lo que captura: " + texto_hechos
	var buena: String = "Con Axg5 te llevas la dama, que estaba sin defensa."
	if Redactor.aceptar("  \"%s\"\n" % buena, hechos, plantilla) != buena:
		return "una redaccion fiel pasa (sin comillas ni saltos): «%s»" % Redactor.aceptar("\"%s\"" % buena, hechos, plantilla)
	var malas: Dictionary = {
		"otra jugada": "Con Axg5 ganas la dama y luego Dd2 remata.",
		"otra casilla": "Axg5 gana la dama y deja libre f4.",
		"una evaluacion": "Axg5 gana la dama: ventaja de 87 por ciento.",
		"un enroque inventado": "Axg5 y despues O-O.",
		"formato": "**Axg5** gana la dama.",
		"vacia": "   ",
		"demasiado larga": "Axg5 gana la dama. " + "Muy bien. ".repeat(60),
	}
	for nombre: Variant in malas:
		if not Redactor.aceptar(str(malas[nombre]), hechos, plantilla).is_empty():
			return "debe rechazarse (%s): %s" % [str(nombre), str(malas[nombre])]
	if not Redactor.aceptar("Gana la dama de inmediato.", hechos, plantilla, san).is_empty():
		return "si la jugada debe aparecer tal cual y no aparece, se rechaza"
	var pedido: Array = Redactor.mensajes(hechos, plantilla, "", "es", san)
	var todo: String = str((pedido[0] as Dictionary)["content"]) + str((pedido[1] as Dictionary)["content"])
	if pedido.size() != 2 or not plantilla in todo or not "Axg5" in todo or "rnb1kbnr" in todo:
		return "al modelo solo le llegan las reglas, los hechos y la explicacion base (nunca el tablero)"
	return ""


func test_el_redactor_cae_a_la_plantilla(arbol: SceneTree) -> String:
	var hechos: Array[Dictionary] = _hechos()
	var plantilla: String = PorQue.explicar_buena(hechos[0])
	var respuestas: Array[String] = ["Con Axg5 te llevas la dama, que estaba sin defensa.", "Mejor era Cf3, que ataca e5.", ""]
	var cuerpos: Array[Dictionary] = []
	Redactor.transporte = func(cuerpo: Dictionary, al_terminar: Callable) -> void:
		cuerpos.append(cuerpo)
		al_terminar.call(respuestas[cuerpos.size() - 1])
	var redactor: Redactor = Redactor.new()
	arbol.root.add_child(redactor)
	var recibidos: Array = []
	redactor.listo.connect(func(texto: String, pedido: int) -> void: recibidos.append([texto, pedido]))
	var motivo: String = ""
	Ajustes.poner("ia_redacta", true)
	if not Redactor.disponible():
		motivo = "con transporte y el ajuste encendido el redactor esta disponible"
	var primero: int = redactor.pedir(hechos, plantilla)
	var segundo: int = redactor.pedir(hechos, plantilla)
	var tercero: int = redactor.pedir(hechos, plantilla, "¿y si enroco?")
	if motivo.is_empty() and (recibidos.size() != 3 or recibidos[0] != [respuestas[0], primero]):
		motivo = "la redaccion fiel se entrega tal cual: %s" % str(recibidos)
	elif motivo.is_empty() and recibidos[1] != [plantilla, segundo]:
		motivo = "si el modelo nombra otra jugada, queda la plantilla: %s" % str(recibidos[1])
	elif motivo.is_empty() and (not plantilla in str(recibidos[2][0]) or not str(TranslationServer.translate("ENT_NO_SE")) in str(recibidos[2][0])
			or recibidos[2][1] != tercero):
		motivo = "una pregunta sin respuesta valida dice que no sabe y repite la base: %s" % str(recibidos[2])
	elif motivo.is_empty() and not "enroco" in str(((cuerpos[2]["messages"] as Array)[1] as Dictionary)["content"]):
		motivo = "la pregunta del jugador va en el pedido"
	Ajustes.poner("ia_redacta", false)
	if motivo.is_empty() and Redactor.disponible():
		motivo = "con el ajuste apagado no hay redactor"
	Ajustes.poner("ia_redacta", true)
	Redactor.transporte = Callable()
	if motivo.is_empty() and Redactor.disponible():
		motivo = "sin clave (asi corren las pruebas) no hay redactor: quedan las plantillas"
	redactor.queue_free()
	return motivo


## Regla de Juan (10 dic): los creditos, el tope y el gasto de la voz son asunto interno. En Ajustes no se ve ni una
## cifra ni una palabra de eso; el tope sigue mandando por dentro.
func test_ajustes_no_muestran_creditos_ni_gasto(arbol: SceneTree) -> String:
	# Un cuadro, para que la voz ya este enlazada con los ajustes (lo hace en diferido al arrancar).
	await arbol.process_frame
	_preparar()
	Voz.presupuesto.anotar(1234, PresupuestoVoz.hoy())
	var motivo: String = ""
	for idioma: String in ["es", "en"]:
		Ajustes.poner("idioma", idioma)
		var pantalla: PantallaAjustes = PantallaAjustes.new()
		arbol.root.add_child(pantalla)
		var textos: PackedStringArray = PackedStringArray()
		for nodo: Node in pantalla.find_children("*", "Control", true, false):
			if nodo is Label:
				textos.append((nodo as Label).text)
			elif nodo is Button:
				textos.append((nodo as Button).text)
			elif nodo is OptionButton:
				for i: int in (nodo as OptionButton).item_count:
					textos.append((nodo as OptionButton).get_item_text(i))
		var todo: String = " | ".join(textos).to_lower()
		for prohibida: String in ["crédito", "credito", "credit", "tope", "gast", "spen", " cap", "elevenlabs", "openrouter",
				"clave", " key", "1.234", "1,234", "30.000", "30,000", "2.000", "2,000"]:
			if todo.contains(prohibida) and motivo.is_empty():
				motivo = "Ajustes (%s) no debe mostrar «%s»" % [idioma, prohibida]
		if motivo.is_empty() and not todo.contains(pantalla.tr("AJ_VOLUMEN_VOZ").to_lower()):
			motivo = "Ajustes debe seguir dejando regular el volumen de la voz"
		pantalla.queue_free()
	Ajustes.poner("idioma", "es")
	if motivo.is_empty():
		Ajustes.poner("voz_tope", 5000)
		if Voz.presupuesto.tope_mes != 5000:
			motivo = "el tope sigue mandando por dentro: %d" % Voz.presupuesto.tope_mes
		Ajustes.poner("voz_tope", 30000)
	_soltar()
	return motivo


func test_narrador_redactado_en_la_partida(arbol: SceneTree) -> String:
	# En vivo el narrador dice solo sus frases hechas: al redactor no se le pide nada (ni en amistosas), porque un
	# modelo podria valorar la jugada. El redactor queda para la revision.
	Ajustes.poner("velocidad", 0.0)
	Ajustes.poner("ia_redacta", true)
	var n: Array[int] = [0]
	Redactor.transporte = func(_cuerpo: Dictionary, al_terminar: Callable) -> void:
		n[0] += 1
		al_terminar.call("e4 es una jugada mediocre.")
	var pantalla: PantallaPartida = PantallaPartida.new()
	pantalla.config = {"modo": "amigo", "nivel": 1, "color": 0, "ritmo": "sin"}
	arbol.root.add_child(pantalla)
	var motivo: String = ""
	for san: String in "e4 e5 Qh5 Nc6 Qxf7+".split(" "):
		pantalla._jugar(Notacion.de_san(pantalla.partida.posicion, san))
	var hecha: String = pantalla._comentario.text
	if n[0] != 0 or pantalla._espera_redactor:
		motivo = "en vivo no se le pide nada al redactor (%d pedidos)" % n[0]
	elif hecha.is_empty() or not Estilo.san_visible("Qxf7+") in hecha or "mediocre" in hecha:
		motivo = "el narrador dice su frase hecha: %s" % hecha
	pantalla.queue_free()
	Redactor.transporte = Callable()
	Ajustes.poner("velocidad", 1.0)
	return motivo


func test_por_que_redactado_y_pregunta_en_la_revision(arbol: SceneTree) -> String:
	var ruta: String = ProjectSettings.globalize_path("res://motores/stockfish/bin/stockfish.exe")
	if not FileAccess.file_exists(ruta):
		print("  (saltada: falta el motor)")
		return ""
	var motor: MotorUci = MotorUci.new()
	if not motor.iniciar(ruta):
		return ""
	motor.opcion("Threads", 1)
	motor.opcion("Hash", 16)
	var partida: Partida = Partida.nueva()
	for san: String in "e4 e5 Qh5 Nc6 Bc4 Nf6 Qxf7#".split(" "):
		partida.jugar_san(san)
	var pantalla: PantallaRevision = PantallaRevision.new()
	var automatica: bool = bool(Ajustes.leer("revision_automatica"))
	Ajustes.poner("revision_automatica", false)
	pantalla.partida = partida
	pantalla.motor = motor
	arbol.root.add_child(pantalla)
	var inicio: int = Time.get_ticks_msec()
	while pantalla._informe.is_empty() and Time.get_ticks_msec() - inicio < 60000:
		motor.procesar()
		await arbol.process_frame
	var motivo: String = ""
	var pedidos: Array[Dictionary] = []
	var respuesta: Array[String] = [""]
	Redactor.transporte = func(cuerpo: Dictionary, al_terminar: Callable) -> void:
		pedidos.append(cuerpo)
		al_terminar.call(respuesta[0])
	Ajustes.poner("ia_redacta", true)
	if pantalla._informe.is_empty():
		motivo = "el analisis no termino"
	else:
		# La jugada del mate: una redaccion fiel reemplaza a la frase hecha.
		pantalla._mostrar(6)
		var san: String = Estilo.san_visible("Qxf7#")
		respuesta[0] = "%s remata la partida: es jaque mate." % san
		pantalla.por_que()
		if not respuesta[0] in pantalla._detalle.text or not pantalla._pregunta.visible:
			motivo = "la redaccion validada se muestra y aparece el campo para preguntar: " + pantalla._detalle.text
		var base: String = pantalla._explicacion
		# Una pregunta cuya respuesta inventa una casilla: dice que no sabe y repite la base.
		respuesta[0] = "Porque el rey no puede huir a e7."
		pantalla.preguntar("¿por qué es mate?")
		if motivo.is_empty() and (not base in pantalla._detalle.text or not pantalla.tr("ENT_NO_SE") in pantalla._detalle.text
				or "e7" in pantalla._detalle.text):
			motivo = "una respuesta que nombra algo fuera de los hechos no se muestra: " + pantalla._detalle.text
		if motivo.is_empty() and (pedidos.size() != 2 or not "es mate" in str(((pedidos[1]["messages"] as Array)[1] as Dictionary)["content"])):
			motivo = "la pregunta debe ir al redactor"
		# Al cambiar de jugada, la pregunta de la anterior desaparece.
		pantalla._mostrar(2)
		if motivo.is_empty() and (pantalla._pregunta.visible or not pantalla._explicacion.is_empty()):
			motivo = "al cambiar de jugada se limpia la explicacion"
		if motivo.is_empty():
			var hablaba: int = Hablar.general()
			var hablaba_porque: int = int(Ajustes.leer("hablar_por_que"))
			var silenciada: bool = bool(Ajustes.leer("revision_silenciada"))
			Ajustes.poner("hablar", Hablar.Nivel.VOZ)
			Ajustes.poner("hablar_por_que", Hablar.Nivel.VOZ)
			Ajustes.poner("revision_silenciada", false)
			var tardias: Array[Callable] = []
			Redactor.transporte = func(_cuerpo: Dictionary, completar: Callable) -> void: tardias.append(completar)
			var audios: Array[String] = []
			Voz.revision.transporte = func(texto: String, _id: String, _modelo: String, _audio: Callable, _fin: Callable) -> void:
				audios.append(texto)
			pantalla._mostrar(6)
			pantalla.por_que()
			pantalla._voz_hasta = Time.get_ticks_msec() - 1
			pantalla._process(0.0)
			if not tardias.is_empty():
				tardias[0].call("%s remata la partida: es jaque mate." % san)
			if audios.size() != 1 or ("remata la partida" in pantalla._detalle.text):
				motivo = "al enviar la plantilla, el subtítulo se mantiene y la redacción tardía no pide otra voz"
			pantalla._cancelar_explicacion()
			Voz.revision.transporte = Callable()
			Ajustes.poner("hablar", hablaba)
			Ajustes.poner("hablar_por_que", hablaba_porque)
			Ajustes.poner("revision_silenciada", silenciada)
	Redactor.transporte = Callable()
	pantalla.queue_free()
	motor.cerrar()
	Ajustes.poner("revision_automatica", automatica)
	return motivo


## Con la interfaz en espanol cada rival, el narrador y el entrenador hablan con una voz nativa distinta; en ingles,
## con la premade de siempre. Ninguna es clonada.
func test_voces_nativas_en_espanol(_arbol: SceneTree) -> String:
	var idioma: String = TranslationServer.get_locale()
	var motivo: String = ""
	TranslationServer.set_locale("es")
	var vistas: Dictionary = {}
	for rival: Dictionary in Rivales.LISTA:
		var personaje: String = str(rival["id"])
		var voz_id: String = Voces.id_para(personaje, str(rival["voz"]), false)
		if not Voces.ESPANOL_PERSONAJE.has(personaje) or voz_id != Voces.id_de(str(Voces.ESPANOL_PERSONAJE[personaje])):
			motivo = "en español %s habla con su voz nativa" % personaje
		elif vistas.has(voz_id) or voz_id in Voces.CLONADAS or not Voces.permitida(voz_id, personaje, false):
			motivo = "voz nativa repetida o no permitida: %s" % personaje
		if not motivo.is_empty():
			break
		vistas[voz_id] = true
	if motivo.is_empty():
		for personaje: String in ["narrador", "entrenador", Voces.PERSONAJE_JUAN]:
			var voz_id: String = Voces.id_para(personaje, "", false)
			if not Voces.NATIVAS.values().any(func(d: Dictionary) -> bool: return str(d["id"]) == voz_id):
				motivo = "en español %s también usa una voz nativa" % personaje
		for clave: String in Voces.DE_NARRADOR:
			if not Voces.NATIVAS.has(str(Voces.ESPANOL_CLAVE.get(clave, ""))):
				motivo = "cada voz de narrador de Ajustes tiene su pareja nativa: " + clave
	if motivo.is_empty() and Voces.id_para(Voces.PERSONAJE_JUAN, "", true) != Voces.CLONADAS[0]:
		motivo = "con el interruptor, Bot Juan sigue con su voz verificada"
	TranslationServer.set_locale("en")
	if motivo.is_empty():
		var rival: Dictionary = Rivales.LISTA[0]
		if Voces.id_para(str(rival["id"]), str(rival["voz"]), false) != Voces.id_de(str(rival["voz"])) \
				or Voces.id_para("narrador", "", false) != Voces.id_de(Voces.clave_de("narrador")):
			motivo = "en inglés suenan las voces premade de siempre"
	TranslationServer.set_locale(idioma)
	return motivo
