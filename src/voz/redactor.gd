class_name Redactor
extends Node
## El redactor: un modelo de lenguaje que SOLO vuelve a escribir, con mas naturalidad, hechos que ya saco el programa
## (los detectores y el motor). No ve el tablero ni decide nada. Lo que devuelve pasa por el mismo validador que
## las plantillas: si nombra una jugada, una casilla o una cifra que no esta en los hechos, se descarta y queda
## la plantilla. Sin clave, sin red o con el ajuste apagado todo sigue con plantillas.

## texto: lo que se debe mostrar (la version del modelo si paso el validador; si no, la plantilla o el aviso).
signal listo(texto: String, pedido: int)

## Raices de palabras que valoran una jugada o una posicion (espanol e ingles). Solo pasan si ya venian en la base.
const JUICIOS: Array[String] = ["error", "imprecis", "mal[ao]s?\\b", "buen[ao]?s?\\b", "mejor", "peor", "brillante", "excelente",
	"fuerte", "d[eé]bil", "ganador", "ganad[ao]", "perdid", "ventaja", "aciert", "acertad", "equivoc", "fall[oó]", "desastre",
	"genial", "gran\\b", "grande\\b", "dudos", "correct", "precis", "inferior", "superior", "decisiv", "grave", "terrible",
	"mistake", "blunder", "inaccura", "good\\b", "bad\\b", "best\\b", "better", "worse", "worst", "brilliant", "excellent",
	"strong", "weak", "winning", "losing", "advantage", "great\\b", "wrong", "accurate", "decisive", "poor\\b",
	"mediocre", "floj", "s[oó]lid", "pasiv", "agresiv", "ambicios", "interesante", "discutible", "arriesgad", "natural", "l[oó]gic",
	"sospechos", "regular\\b", "pobre", "valiente", "t[ií]mid", "solid\\b", "passive", "risky", "dubious", "interesting", "sound\\b"]
const URL: String = "https://openrouter.ai/api/v1/chat/completions"
const VARIABLE: String = "OPENROUTER_API_KEY"
## Modelos gratuitos, por orden de preferencia: si el primero no responde se prueba el siguiente.
const MODELOS: Array[String] = ["nvidia/nemotron-3-ultra-550b-a55b:free", "google/gemma-4-31b-it:free", "meta/muse-ember-1.1:free"]
const ESPERA_S: float = 9.0
const MAXIMO: int = 420

## Solo para pruebas: reemplaza a la red. func(cuerpo: Dictionary, al_terminar) y al_terminar.call(texto_del_modelo).
static var transporte: Callable = Callable()

var _http: HTTPRequest
var _pedido: int = 0
var _hechos: Array[Dictionary] = []
var _plantilla: String = ""
var _pregunta: String = ""
var _obligatorio: String = ""
var _intento: int = 0


static func disponible() -> bool:
	return bool(Ajustes.leer("ia_redacta")) and (transporte.is_valid() or Claves.hay(VARIABLE))


## Los hechos de una jugada, en renglones que el modelo puede leer. Solo lo que esta en el diccionario.
static func hechos_en_texto(h: Dictionary) -> String:
	if not bool(h.get("valido", false)):
		return ""
	var r: PackedStringArray = PackedStringArray()
	r.append("Jugada: %s (mueve: %s)" % [str(h["san"]), _pieza(int(h.get("pieza", 0)))])
	if int(h.get("captura", 0)) != 0:
		r.append("Captura: %s%s" % [_pieza(int(h["captura"])), " que estaba sin defensa" if bool(h.get("captura_libre", false)) else ""])
	if bool(h.get("mate", false)):
		r.append("Es jaque mate")
	elif bool(h.get("jaque", false)):
		r.append("Da jaque")
	if bool(h.get("ahogado", false)):
		r.append("Deja al rival ahogado (tablas)")
	if int(h.get("mate_en", 0)) > 1:
		r.append("Lleva a mate forzado en %d" % int(h["mate_en"]))
	elif int(h.get("mate_en", 0)) < 0:
		r.append("Permite al rival un mate forzado en %d" % -int(h["mate_en"]))
	if int(h.get("promocion", 0)) != 0:
		r.append("Corona: %s" % _pieza(int(h["promocion"])))
	if bool(h.get("enroque", false)):
		r.append("Es un enroque")
	if bool(h.get("cuelga", false)):
		r.append("La pieza movida queda atacada y sin defensa")
	var atacadas: PackedInt32Array = h.get("atacadas", PackedInt32Array())
	if not atacadas.is_empty():
		var nombres: PackedStringArray = PackedStringArray()
		for tipo: int in atacadas:
			nombres.append(_pieza(tipo))
		r.append("La pieza movida ataca: %s" % ", ".join(nombres))
	if not str(h.get("respuesta", "")).is_empty():
		r.append("Respuesta esperada del rival: %s" % str(h["respuesta"]))
	if bool(h.get("con_linea", false)) and int(h.get("saldo", 0)) != 0:
		r.append("Material al final de la linea: %s%d puntos para quien hizo la jugada" % ["+" if int(h["saldo"]) > 0 else "", int(h["saldo"])])
	return "\n".join(r)


static func _pieza(tipo: int) -> String:
	return ["nada", "peon", "caballo", "alfil", "torre", "dama", "rey"][clampi(tipo, 0, 6)]


## Lo que se le manda al modelo. "pregunta" vacia = solo redactar la explicacion.
static func mensajes(hechos: Array[Dictionary], plantilla: String, pregunta: String, idioma: String, obligatorio: String = "") -> Array:
	var lengua: String = "espanol" if idioma.begins_with("es") else "ingles"
	var reglas: String = "Eres la voz del entrenador de un programa de ajedrez. Escribe en %s, con tono cercano y claro, " % lengua \
		+ "sin saludos ni adornos. Reglas que no puedes romper: usa SOLO los hechos que te doy; no nombres ninguna jugada " \
		+ "ni casilla que no aparezca en ellos y escribe las jugadas exactamente como aparecen; no des evaluaciones, " \
		+ "porcentajes ni cifras que no esten en los hechos; no inventes planes, variantes ni amenazas. " \
		+ "Responde solo con el texto final, sin comillas, sin listas y sin formato."
	var bloques: PackedStringArray = PackedStringArray()
	for i: int in hechos.size():
		var texto: String = hechos_en_texto(hechos[i])
		if not texto.is_empty():
			bloques.append("Hechos %d:\n%s" % [i + 1, texto])
	var pedido: String = "\n\n".join(bloques) + "\n\nExplicacion base (correcta): " + plantilla + "\n\n"
	if pregunta.is_empty():
		pedido += "Reescribe la explicacion base con tus palabras en una o dos frases (maximo 45 palabras)."
		if not obligatorio.is_empty():
			pedido += " Debe aparecer tal cual: " + obligatorio
	else:
		pedido += "El jugador pregunta: «%s». Respondele en maximo tres frases usando solo los hechos. " % pregunta.left(200) \
			+ "Si con los hechos no se puede responder, dilo en una frase y repite la explicacion base."
	return [{"role": "system", "content": reglas}, {"role": "user", "content": pedido}]


## Si el texto no trae ninguna palabra de valoracion que no estuviera ya en la explicacion base o en los hechos.
static func sin_juicios_nuevos(texto: String, plantilla: String, hechos: Array[Dictionary]) -> bool:
	var permitido: String = plantilla.to_lower()
	for h: Dictionary in hechos:
		permitido += "\n" + hechos_en_texto(h).to_lower()
	var minusculas: String = texto.to_lower()
	for raiz: String in JUICIOS:
		var patron: RegEx = RegEx.create_from_string("(^|[^a-záéíóúüñ])" + raiz)
		if patron.search(minusculas) != null and patron.search(permitido) == null:
			return false
	return true


## Deja pasar la respuesta del modelo solo si no dice nada que no este en los hechos. "" = rechazada.
static func aceptar(respuesta: String, hechos: Array[Dictionary], plantilla: String, obligatorio: String = "") -> String:
	var texto: String = " ".join(respuesta.replace("\n", " ").split(" ", false)).strip_edges()
	for comilla: String in ["\"", "«", "»", "“", "”"]:
		if texto.begins_with(comilla):
			texto = texto.substr(1)
		if texto.ends_with(comilla):
			texto = texto.left(-1)
	texto = texto.strip_edges()
	if texto.is_empty() or texto.length() > MAXIMO:
		return ""
	# Formato de chat (negritas, titulos, enlaces): no es una frase para decir en voz alta. El "#" suelto si vale: es el mate.
	if texto.begins_with("#"):
		return ""
	for marca: String in ["*", "`", "[", "]", "{", "}", "http"]:
		if marca in texto:
			return ""
	if not obligatorio.is_empty() and not obligatorio in texto:
		return ""
	if not PorQue.validar_con(texto, hechos):
		return ""
	# Opiniones: el modelo no puede anadir un juicio ("fue un error", "gran jugada") que no estuviera ya en la
	# explicacion base o en los hechos. Nombrar la jugada permitida no le da derecho a valorarla.
	if not sin_juicios_nuevos(texto, plantilla, hechos):
		return ""
	# Cifras: solo las que ya estaban en la explicacion base o en los hechos (asi no cuela una evaluacion).
	var permitido: String = plantilla
	var resto: String = texto
	var sans: Array = []
	for h: Dictionary in hechos:
		permitido += "\n" + hechos_en_texto(h)
		sans.append_array(Array(h.get("sans", PackedStringArray())))
	sans.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for san: String in sans:
		resto = resto.replace(san, " ")
	var numeros: RegEx = RegEx.create_from_string("\\d+")
	var validos: Dictionary = {}
	for hallado: RegExMatch in numeros.search_all(permitido):
		validos[hallado.get_string()] = true
	for hallado: RegExMatch in numeros.search_all(resto):
		if not validos.has(hallado.get_string()):
			return ""
	return texto


## Pide la redaccion. Devuelve el numero del pedido; la senal "listo" llega despues con ese mismo numero.
## Un pedido nuevo deja sin efecto el anterior.
func pedir(hechos: Array[Dictionary], plantilla: String, pregunta: String = "", obligatorio: String = "") -> int:
	cancelar()
	_hechos = hechos
	_plantilla = plantilla
	_pregunta = pregunta
	_obligatorio = obligatorio
	_intento = 0
	_enviar()
	return _pedido


func cancelar() -> void:
	_pedido += 1
	if _http != null:
		_http.cancel_request()
		_http.queue_free()
		_http = null


func _enviar() -> void:
	var cuerpo: Dictionary = {"model": MODELOS[_intento], "max_tokens": 260, "temperature": 0.4,
		"messages": mensajes(_hechos, _plantilla, _pregunta, TranslationServer.get_locale(), _obligatorio)}
	var numero: int = _pedido
	if transporte.is_valid():
		transporte.call(cuerpo, func(texto: String) -> void: _recibir(texto, numero))
		return
	## El estado del cliente puede seguir desconectado mientras HTTPRequest ya tiene un pedido. Un nodo por intento
	## evita reutilizarlo ocupado, y el sondeo no bloqueante evita esperar un hilo de red al pasar de jugada.
	var http: HTTPRequest = HTTPRequest.new()
	http.timeout = ESPERA_S if _pregunta.is_empty() else ESPERA_S * 2.5
	http.body_size_limit = 65536
	http.request_completed.connect(_al_responder.bind(http, numero))
	add_child(http)
	_http = http
	var cabeceras: PackedStringArray = PackedStringArray(["Authorization: Bearer " + Claves.leer(VARIABLE),
		"Content-Type: application/json"])
	if http.request(URL, cabeceras, HTTPClient.METHOD_POST, JSON.stringify(cuerpo)) != OK:
		_http = null
		http.queue_free()
		_recibir("", numero)


func _al_responder(resultado: int, codigo: int, _cabeceras: PackedStringArray, cuerpo: PackedByteArray,
		http: HTTPRequest, numero: int) -> void:
	if http != _http or numero != _pedido:
		return
	_http = null
	http.queue_free()
	var texto: String = ""
	if resultado == HTTPRequest.RESULT_SUCCESS and codigo == 200:
		var leido: Variant = JSON.parse_string(cuerpo.get_string_from_utf8())
		if leido is Dictionary and (leido as Dictionary).get("choices") is Array and not ((leido as Dictionary)["choices"] as Array).is_empty():
			var primera: Variant = ((leido as Dictionary)["choices"] as Array)[0]
			if primera is Dictionary and (primera as Dictionary).get("message") is Dictionary:
				var contenido: Variant = ((primera as Dictionary)["message"] as Dictionary).get("content")
				if contenido is String:
					texto = contenido
	elif _intento + 1 < MODELOS.size() and resultado != HTTPRequest.RESULT_TIMEOUT:
		# Ese modelo no esta disponible ahora: se prueba el siguiente de la lista.
		_intento += 1
		_enviar()
		return
	_recibir(texto, numero)


func _recibir(respuesta: String, numero: int) -> void:
	if numero != _pedido:
		return
	var aceptado: String = aceptar(respuesta, _hechos, _plantilla, _obligatorio)
	if aceptado.is_empty():
		aceptado = _plantilla if _pregunta.is_empty() else "%s %s" % [TranslationServer.translate("ENT_NO_SE"), _plantilla]
	listo.emit(aceptado, numero)
