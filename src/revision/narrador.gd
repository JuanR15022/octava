class_name Narrador
extends RefCounted
## El narrador por texto: frases cortas de comentarista en los momentos que lo merecen, no en cada jugada.
## Durante la partida solo mira lo que cualquiera ve en el tablero (la dama que cae, jaques, enroque, coronacion, mate
## y el nombre de la apertura, que sale de un libro): nunca la evaluacion del motor ni la calidad de la jugada
## (ni siquiera "esa pieza estaba sin defensa"), asi que no da pistas.
## En la revision si comenta con la clase que el analisis le dio a cada jugada.
## Regla dura: cada frase solo nombra la jugada hecha (o el nombre de la apertura); nada mas.

## Medias jugadas que deben pasar entre dos comentarios (el mate y la coronacion se comentan siempre).
const PAUSA: int = 4
const TOPE_APERTURAS: int = 2
## Cuantas frases distintas hay de cada tipo (claves NAR_<TIPO>_<n> en i18n/textos.csv).
const VARIANTES: Dictionary = {"MATE": 3, "PROMOCION": 2, "DAMA": 3, "ENROQUE": 3, "APERTURA": 3, "JAQUE": 3}
const VARIANTES_REVISION: Dictionary = {"BRILLANTE": 2, "GRAN_JUGADA": 2, "ERROR_GRAVE": 2, "OPORTUNIDAD_PERDIDA": 2, "MATE": 1}

var _ultima: int = -100
var _apertura: String = ""
var _anuncios_apertura: int = 0
var _variantes_voz: Dictionary = {}
var ultima_voz: String = ""
## Lo que nombro la ultima frase (la jugada hecha o el nombre de la apertura): el redactor debe conservarlo tal cual.
var ultimo_dicho: String = ""


func reiniciar() -> void:
	_ultima = -100
	_apertura = ""
	_anuncios_apertura = 0
	_variantes_voz.clear()
	ultima_voz = ""


## Comentario para la jugada "j" hecha en "p" (la posicion ANTERIOR), o "" si no toca hablar.
## "n": cuantas medias jugadas lleva la partida contando esta. "apertura": el nombre visible de la posicion a la
## que se llega, si el libro la conoce.
func comentar(p: Posicion, j: int, n: int, apertura: String, letras: String) -> String:
	var tipo: String = tipo_de(p, j, n, apertura)
	if tipo.is_empty():
		return ""
	if tipo == "APERTURA":
		_apertura = apertura
		_anuncios_apertura += 1
	_ultima = n
	var dicho: String = apertura if tipo == "APERTURA" else str(PorQue.hechos(p, j, PackedStringArray(), {}, letras).get("san", ""))
	ultimo_dicho = dicho
	var texto: String = frase("NAR_%s_%d" % [tipo, n % int(VARIANTES[tipo])], dicho)
	var elegida: int = int(_variantes_voz.get(tipo, 0))
	_variantes_voz[tipo] = (elegida + 1) % int(VARIANTES[tipo])
	ultima_voz = frase("NAR_%s_%d" % [tipo, elegida], dicho) if tipo == "APERTURA" else str(TranslationServer.translate("NAR_VOZ_%s_%d" % [tipo, elegida]))
	return texto


## Que clase de comentario merece la jugada ("" = ninguno), ya contando la pausa entre comentarios.
func tipo_de(p: Posicion, j: int, n: int, apertura: String) -> String:
	var h: Dictionary = PorQue.hechos(p, j, PackedStringArray(), {}, Notacion.LETRAS_PGN)
	if not bool(h.get("valido", false)):
		return ""
	if bool(h["mate"]):
		return "MATE"
	if int(h["promocion"]) != 0:
		return "PROMOCION"
	if n - _ultima < PAUSA:
		return ""
	if int(h["captura"]) == Posicion.DAMA:
		return "DAMA"
	if bool(h["enroque"]):
		return "ENROQUE"
	if not apertura.is_empty() and apertura != _apertura and n >= 4 and _anuncios_apertura < TOPE_APERTURAS:
		return "APERTURA"
	if bool(h["jaque"]):
		return "JAQUE"
	return ""


## Los hechos de la jugada que se pueden contar DURANTE la partida: lo que cualquiera ve al mirar el tablero (que
## pieza se movio, si capturo, si es jaque, mate, enroque o coronacion). Fuera queda todo lo que valore la jugada
## (pieza colgada, pieza sin defensa, lo que ataca, material de la linea): eso seria ayuda y solo va en la revision.
static func hechos_visibles(p: Posicion, j: int, letras: String) -> Dictionary:
	var h: Dictionary = PorQue.hechos(p, j, PackedStringArray(), {}, letras)
	if not bool(h.get("valido", false)):
		return h
	var visibles: Dictionary = {"valido": true}
	for clave: String in ["san", "pieza", "enroque", "promocion", "captura", "jaque", "mate", "ahogado", "casilla"]:
		visibles[clave] = h[clave]
	visibles["sans"] = PackedStringArray([str(h["san"])])
	visibles["casillas"] = h["casillas"]
	return visibles


static func frase(clave: String, dicho: String) -> String:
	var plantilla: String = TranslationServer.translate(clave)
	# Sin traduccion o sin hueco para el dato no hay frase: mejor callar que mostrar una clave.
	if plantilla == clave or not "%s" in plantilla or dicho.is_empty():
		return ""
	return plantilla % dicho


## Comentario de la revision para la media jugada "i" del informe. "san": la jugada como se muestra.
static func de_jugada(dato: Dictionary, i: int, san: String) -> String:
	var tipo: String = ""
	var evaluacion: Dictionary = dato.get("evaluacion", {})
	if evaluacion.has("mate") and int(evaluacion["mate"]) == 0:
		tipo = "MATE"
	else:
		var clase: int = int(dato.get("clase", Medida.Clase.MEJOR))
		if clase >= 0 and clase < Medida.CLAVES.size() and VARIANTES_REVISION.has(Medida.CLAVES[clase]):
			tipo = Medida.CLAVES[clase]
	if tipo.is_empty():
		return ""
	return frase("NAR_REV_%s_%d" % [tipo, i % int(VARIANTES_REVISION[tipo])], san)


## El indice de la media jugada que mas cambio la partida entre los momentos clave, o -1 si no hay ninguno.
static func vuelco(informe: Dictionary, momentos: PackedInt32Array) -> int:
	var jugadas: Array = informe.get("jugadas", [])
	var mejor: int = -1
	var mayor: float = 0.0
	for i: int in momentos:
		if i < 0 or i >= jugadas.size():
			continue
		var dato: Dictionary = jugadas[i]
		var cambio: float = absf(float(dato.get("ganar_despues", 0.0)) - float(dato.get("ganar_antes", 0.0)))
		if cambio > mayor:
			mayor = cambio
			mejor = i
	return mejor


## La cronica de la partida en dos o tres frases: apertura, el momento que mas peso y como termino.
## "apertura": nombre visible o "". "sans": las jugadas como se muestran. Todo sale del informe y de la partida.
static func cronica(partida: Partida, informe: Dictionary, momentos: PackedInt32Array, apertura: String, sans: PackedStringArray) -> String:
	var partes: PackedStringArray = PackedStringArray()
	if not apertura.is_empty():
		partes.append(TranslationServer.translate("NAR_CRO_APERTURA") % apertura)
	var i: int = vuelco(informe, momentos)
	if i >= 0 and i < sans.size():
		var dato: Dictionary = (informe["jugadas"] as Array)[i]
		# Siempre desde las blancas, para que las dos cifras se lean igual sea quien sea el que movio.
		var antes: float = float(dato["ganar_antes"])
		var despues: float = float(dato["ganar_despues"])
		if int(dato.get("color", 0)) == 1:
			antes = 100.0 - antes
			despues = 100.0 - despues
		partes.append(TranslationServer.translate("NAR_CRO_VUELCO") % [numero_de(partida, i), sans[i], roundi(antes), roundi(despues)])
	elif not informe.is_empty():
		partes.append(TranslationServer.translate("NAR_CRO_PAREJA"))
	if partida.terminada():
		var ganador: int = partida.ganador()
		var quien: String = "TABLAS" if ganador < 0 else ("GANAN_BLANCAS" if ganador == 0 else "GANAN_NEGRAS")
		partes.append("%s: %s." % [TranslationServer.translate(quien), str(TranslationServer.translate("FIN_%d" % partida.fin)).to_lower()])
	return " ".join(partes)


## Como se escribe el numero de la media jugada "i": "12." si mueven blancas, "12..." si negras.
static func numero_de(partida: Partida, i: int) -> String:
	var p: Posicion = partida.posicion_inicial()
	var negras_primero: bool = p != null and p.turno == Posicion.NEGRO
	var base: int = p.numero if p != null else 1
	var medias: int = i + (1 if negras_primero else 0)
	@warning_ignore("integer_division")
	var numero: int = base + medias / 2
	return "%d%s" % [numero, "." if medias % 2 == 0 else "..."]
