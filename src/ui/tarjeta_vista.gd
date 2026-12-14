class_name TarjetaVista
extends Control
## Como se ve la tarjeta de una partida (los datos los arma Tarjeta.crear). Tamano fijo: asi la imagen que se
## exporta es siempre igual; para mostrarla mas chica se cambia "scale" desde fuera.

const TAMANO: Vector2 = Vector2(960, 540)
const LADO_TABLERO: float = 360.0

var tablero: Tablero
var _datos: Dictionary = {}
var _columna: VBoxContainer


func _init() -> void:
	custom_minimum_size = TAMANO
	size = TAMANO
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	theme = Estilo.tema()
	var fondo: Panel = Panel.new()
	fondo.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PANEL, 18, Color(Estilo.ORO, 0.55), 0))
	fondo.size = TAMANO
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	tablero = Tablero.new()
	tablero.interactivo = false
	tablero.mudo = true
	add_child(tablero)
	tablero.cambiar_lado(LADO_TABLERO)
	tablero.position = Vector2(56, (TAMANO.y - LADO_TABLERO) * 0.5 - 4.0)
	_columna = VBoxContainer.new()
	_columna.position = Vector2(486, 34)
	_columna.size = Vector2(438, 472)
	_columna.add_theme_constant_override("separation", 7)
	add_child(_columna)
	_llenar()


func mostrar(tarjeta: Dictionary) -> void:
	_datos = tarjeta
	if is_node_ready():
		_llenar()


## "una_linea": la etiqueta mide lo que mide su texto (para numeros y rotulos cortos que no deben encogerse).
func _etiqueta(texto: String, tamano: int, color: Color, fuente: Font = null, una_linea: bool = false) -> Label:
	var etiqueta: Label = Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.add_theme_color_override("font_color", color)
	if fuente != null:
		etiqueta.add_theme_font_override("font", fuente)
	if not una_linea:
		etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		etiqueta.max_lines_visible = 2
		etiqueta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return etiqueta


func _rotulo(clave: String) -> Label:
	# Un poco de aire encima: el rotulo abre un bloque nuevo.
	var etiqueta: Label = _etiqueta(tr(clave).to_upper(), 13, Estilo.TEXTO_SUAVE, Estilo.titular(2), true)
	etiqueta.custom_minimum_size.y = 30
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return etiqueta


func _llenar() -> void:
	Estilo.vaciar(_columna)
	if _datos.is_empty():
		tablero.poner(Posicion.inicial())
		return
	var p: Posicion = Posicion.desde_fen(str(_datos.get("fen", "")))
	if p == null:
		p = Posicion.inicial()
	var uci: String = str(_datos.get("ultima", ""))
	var ultima: int = 0
	if uci.length() >= 4 and Posicion.casilla_de(uci.substr(0, 2)) >= 0 and Posicion.casilla_de(uci.substr(2, 2)) >= 0:
		# Solo para pintar de donde a donde fue la ultima jugada.
		ultima = Posicion.jugada(Posicion.casilla_de(uci.substr(0, 2)), Posicion.casilla_de(uci.substr(2, 2)))
	tablero.poner(p, ultima)

	var cabecera: HBoxContainer = HBoxContainer.new()
	cabecera.add_theme_constant_override("separation", 10)
	cabecera.add_child(Marca.new(34.0))
	var nombre: Label = _etiqueta("OCTAVA", 21, Estilo.ORO, Estilo.titular(6), true)
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cabecera.add_child(nombre)
	var fecha: Label = _etiqueta(str(_datos.get("fecha", "")), 15, Estilo.TEXTO_SUAVE, null, true)
	fecha.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cabecera.add_child(fecha)
	_columna.add_child(cabecera)

	var jugadores: Label = _etiqueta("%s  —  %s" % [str(_datos.get("blancas", "?")), str(_datos.get("negras", "?"))], 25,
		Estilo.TEXTO, Estilo.serif())
	jugadores.max_lines_visible = 1
	_columna.add_child(jugadores)

	var fila_resultado: HBoxContainer = HBoxContainer.new()
	fila_resultado.add_theme_constant_override("separation", 18)
	var marcador: Label = _etiqueta(marcador_visible(str(_datos.get("resultado", "*"))), 52, Estilo.ORO, Estilo.serif(), true)
	fila_resultado.add_child(marcador)
	var al_lado: VBoxContainer = VBoxContainer.new()
	al_lado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	al_lado.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	al_lado.add_theme_constant_override("separation", 0)
	var fin: int = int(_datos.get("fin", 0))
	if fin > 0:
		al_lado.add_child(_etiqueta(tr("FIN_%d" % fin), 16, Estilo.TEXTO))
	al_lado.add_child(_etiqueta(tr("MP_JUGADAS") % int(_datos.get("jugadas", 0)), 15, Estilo.TEXTO_SUAVE))
	fila_resultado.add_child(al_lado)
	_columna.add_child(fila_resultado)

	var apertura: String = str(_datos.get("apertura", ""))
	if not apertura.is_empty():
		_columna.add_child(_etiqueta("%s  ·  %s" % [str(_datos.get("eco", "")), apertura], 16, Color(Estilo.ORO, 0.9)))
	var raya: ColorRect = ColorRect.new()
	raya.color = Color(Estilo.ORO, 0.28)
	raya.custom_minimum_size.y = 1
	_columna.add_child(raya)

	_columna.add_child(_rotulo("TAR_PRECISION"))
	var precision: Array = _datos.get("precision", [-1.0, -1.0])
	var fila_precision: HBoxContainer = HBoxContainer.new()
	fila_precision.add_theme_constant_override("separation", 26)
	for color: int in 2:
		var valor: float = float(precision[color]) if color < precision.size() else -1.0
		var par: HBoxContainer = HBoxContainer.new()
		par.add_theme_constant_override("separation", 8)
		var quien: Label = _etiqueta(tr("BLANCAS") if color == 0 else tr("NEGRAS"), 16, Estilo.TEXTO_SUAVE, null, true)
		quien.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		par.add_child(quien)
		var numero: Label = _etiqueta("%.1f" % valor if valor >= 0.0 else "—", 26, Estilo.TEXTO, Estilo.numeros(), true)
		par.add_child(numero)
		fila_precision.add_child(par)
	_columna.add_child(fila_precision)

	_columna.add_child(_rotulo("TAR_MOMENTO"))
	var momento: Dictionary = _datos.get("momento", {})
	if momento.is_empty():
		_columna.add_child(_etiqueta(tr("TAR_SIN_MOMENTO"), 17, Estilo.TEXTO))
	else:
		var clase: int = clampi(int(momento.get("clase", Medida.Clase.MEJOR)), 0, Medida.CLAVES.size() - 1)
		_columna.add_child(_etiqueta("%s %s  —  %s" % [str(momento.get("numero", "")), str(momento.get("san", "")),
			tr("CLASE_" + Medida.CLAVES[clase])], 21, Estilo.COLOR_CLASE[clase], Estilo.serif()))
		_columna.add_child(_etiqueta(tr("TAR_BLANCAS_PASAN") % [roundi(float(momento.get("antes", 50.0))),
			roundi(float(momento.get("despues", 50.0)))], 15, Estilo.TEXTO_SUAVE))

	var heroe: String = Tarjeta.texto_heroe(_datos.get("heroe", {}))
	if not heroe.is_empty():
		_columna.add_child(_rotulo("TAR_HEROE"))
		_columna.add_child(_etiqueta(heroe, 17, Estilo.TEXTO))


## "1-0" se ve mejor con raya larga y espacios; las tablas, con medios.
static func marcador_visible(resultado: String) -> String:
	match resultado:
		"1-0":
			return "1 – 0"
		"0-1":
			return "0 – 1"
		"1/2-1/2":
			return "½ – ½"
	return "· – ·"
