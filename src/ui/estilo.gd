class_name Estilo
extends RefCounted
## Colores, tipografia y tema de la interfaz. Clasico: madera oscura, marfil y oro viejo.

const FONDO: Color = Color("17120f")
const PANEL: Color = Color("241c17")
const PANEL_CLARO: Color = Color("33281f")
const TEXTO: Color = Color("efe4cf")
const TEXTO_SUAVE: Color = Color("a89a84")
const ORO: Color = Color("c9a24a")
const ROJO: Color = Color("c0483c")
const VERDE: Color = Color("7fa650")

const TABLEROS: Dictionary = {
	"nogal": {"clara": Color("e3c9a0"), "oscura": Color("8a5a3a"), "borde": Color("4a2e1e"), "material": "madera"},
	"torneo": {"clara": Color("ecebd2"), "oscura": Color("6f8f5a"), "borde": Color("3a2a1c"), "material": "pintado"},
	"marmol": {"clara": Color("e6e3dc"), "oscura": Color("7d8791"), "borde": Color("33373d"), "material": "marmol"},
	"pizarra": {"clara": Color("9aa0a8"), "oscura": Color("3d434c"), "borde": Color("1b1e23"), "material": "pizarra"},
	# Premios de la escalera (src/bots/rivales.gd): se ganan al vencer a un rival. Solo cambian el aspecto.
	"ebano": {"clara": Color("d9b98a"), "oscura": Color("3b2a22"), "borde": Color("5a3f2c"), "material": "madera"},
	"coral": {"clara": Color("f3e3d3"), "oscura": Color("c9705a"), "borde": Color("4a2a22"), "material": "pintado"},
	"jade": {"clara": Color("e3ece0"), "oscura": Color("4f8a6f"), "borde": Color("1f3a30"), "material": "marmol"},
	"medianoche": {"clara": Color("8f9bc0"), "oscura": Color("2a3157"), "borde": Color("12152b"), "material": "pizarra"},
}
## Juegos de piezas incluidos (carpetas de arte/piezas). Licencias en arte/piezas/LICENCIAS.md.
const PIEZAS: Array[String] = ["chessnut", "rhosgfx", "fantasy", "celtic", "spatial"]
const VELOCIDADES: Array[float] = [0.0, 0.6, 1.0, 1.6]
## Hasta 200 %: en una pantalla 4K la interfaz al doble se ve como en una de 1080.
const ESCALAS: Array[float] = [0.9, 1.0, 1.15, 1.3, 1.5, 1.75, 2.0]
const COLOR_CLASE: Array[Color] = [Color("a88865"), Color("97a8b8"), Color("26c2a3"), Color("5c8bb0"), Color("7fa650"),
	Color("7fa650"), Color("95b776"), Color("f0c15c"), Color("e58f2a"), Color("ca3431"), Color("d46b8c")]

## La interfaz agrandada nunca deja la ventana con menos sitio que la ventana minima a 100 % (1100x700), que es lo
## mas pequeno donde todo cabe: a 200 % en una ventana de 1100x700 quedaban 550 puntos de ancho y el tablero no cabia.
## Asi «200 %» en una ventana pequena agranda hasta donde se puede y llega al doble al maximizar en una pantalla grande.
const VENTANA_MINIMA: Vector2 = Vector2(1100.0, 700.0)


static func factor_interfaz(escala: float, ventana: Vector2i) -> float:
	var tope: float = minf(ventana.x / VENTANA_MINIMA.x, ventana.y / VENTANA_MINIMA.y)
	return clampf(minf(escala, tope), 0.5, 4.0)


static var _serif: Font
static var _texto: Font
static var _numeros: Font
static var _tema: Theme
static var _titular: Font


static func serif() -> Font:
	if _serif == null:
		var fuente: SystemFont = SystemFont.new()
		fuente.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "serif"])
		_serif = fuente
	return _serif


static func texto() -> Font:
	if _texto == null:
		var fuente: SystemFont = SystemFont.new()
		fuente.font_names = PackedStringArray(["Segoe UI", "Verdana", "sans-serif"])
		_texto = fuente
	return _texto


static func numeros() -> Font:
	if _numeros == null:
		var fuente: SystemFont = SystemFont.new()
		fuente.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "Courier New", "monospace"])
		fuente.font_weight = 700
		_numeros = fuente
	return _numeros


static func caja(color: Color, radio: int = 8, borde: Color = Color.TRANSPARENT, margen: int = 12) -> StyleBoxFlat:
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = color
	estilo.set_corner_radius_all(radio)
	estilo.set_content_margin_all(margen)
	if borde.a > 0.0:
		estilo.set_border_width_all(1)
		estilo.border_color = borde
	return estilo


static func tema() -> Theme:
	if _tema != null:
		return _tema
	var t: Theme = Theme.new()
	t.default_font = texto()
	t.default_font_size = 17
	t.set_color("font_color", "Label", TEXTO)
	t.set_stylebox("normal", "Button", caja(PANEL_CLARO, 8, Color(ORO, 0.25), 10))
	t.set_stylebox("hover", "Button", caja(PANEL_CLARO.lightened(0.08), 8, Color(ORO, 0.6), 10))
	t.set_stylebox("pressed", "Button", caja(PANEL_CLARO.darkened(0.15), 8, ORO, 10))
	t.set_stylebox("disabled", "Button", caja(PANEL, 8, Color.TRANSPARENT, 10))
	t.set_stylebox("focus", "Button", caja(Color.TRANSPARENT, 8, ORO, 10))
	t.set_color("font_color", "Button", TEXTO)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", ORO)
	t.set_color("font_disabled_color", "Button", Color(TEXTO_SUAVE, 0.5))
	t.set_stylebox("panel", "PanelContainer", caja(PANEL, 12, Color(ORO, 0.12), 16))
	t.set_color("default_color", "RichTextLabel", TEXTO)
	t.set_font("normal_font", "RichTextLabel", texto())
	t.set_stylebox("normal", "RichTextLabel", caja(Color(0, 0, 0, 0.18), 8, Color.TRANSPARENT, 10))
	for tipo: String in ["OptionButton", "CheckButton", "CheckBox"]:
		for estado: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			var origen: String = "hover" if estado == "hover_pressed" else estado
			t.set_stylebox(estado, tipo, t.get_stylebox(origen, "Button"))
		t.set_color("font_color", tipo, TEXTO)
		t.set_color("font_hover_color", tipo, Color.WHITE)
		t.set_color("font_pressed_color", tipo, TEXTO)
		t.set_color("font_hover_pressed_color", tipo, Color.WHITE)
		t.set_color("font_focus_color", tipo, TEXTO)
	# Los interruptores son filas de una lista: sin caja propia, solo se aclaran al pasar o al tener el foco.
	for estado: String in ["normal", "pressed", "disabled"]:
		t.set_stylebox(estado, "CheckButton", caja(Color(1, 1, 1, 0.03), 8, Color.TRANSPARENT, 10))
	for estado: String in ["hover", "hover_pressed"]:
		t.set_stylebox(estado, "CheckButton", caja(Color(1, 1, 1, 0.07), 8, Color.TRANSPARENT, 10))
	t.set_color("font_focus_color", "Button", TEXTO)
	t.set_color("font_hover_pressed_color", "Button", ORO)
	t.set_stylebox("hover_pressed", "Button", caja(PANEL_CLARO.darkened(0.1), 8, ORO, 10))
	# Menus desplegables.
	t.set_stylebox("panel", "PopupMenu", caja(PANEL_CLARO.darkened(0.1), 8, Color(ORO, 0.45), 6))
	t.set_stylebox("hover", "PopupMenu", caja(Color(ORO, 0.22), 4, Color.TRANSPARENT, 4))
	t.set_color("font_color", "PopupMenu", TEXTO)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_constant("v_separation", "PopupMenu", 8)
	# Deslizadores y barras.
	var riel: StyleBoxFlat = caja(Color(0, 0, 0, 0.45), 4, Color.TRANSPARENT, 0)
	riel.content_margin_top = 4
	riel.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", riel)
	var lleno: StyleBoxFlat = caja(ORO.darkened(0.15), 4, Color.TRANSPARENT, 0)
	lleno.content_margin_top = 4
	lleno.content_margin_bottom = 4
	t.set_stylebox("grabber_area", "HSlider", lleno)
	t.set_stylebox("grabber_area_highlight", "HSlider", caja(ORO, 4, Color.TRANSPARENT, 0))
	t.set_stylebox("background", "ProgressBar", caja(Color(0, 0, 0, 0.45), 6, Color.TRANSPARENT, 0))
	t.set_stylebox("fill", "ProgressBar", caja(ORO.darkened(0.1), 6, Color.TRANSPARENT, 0))
	t.set_color("font_color", "ProgressBar", TEXTO)
	# Campos de texto, listas y barras de desplazamiento.
	t.set_stylebox("normal", "LineEdit", caja(Color(0, 0, 0, 0.3), 8, Color(ORO, 0.2), 10))
	t.set_stylebox("focus", "LineEdit", caja(Color(0, 0, 0, 0.3), 8, ORO, 10))
	t.set_color("font_color", "LineEdit", TEXTO)
	t.set_color("font_placeholder_color", "LineEdit", Color(TEXTO_SUAVE, 0.7))
	t.set_color("caret_color", "LineEdit", ORO)
	t.set_stylebox("panel", "ItemList", caja(Color(0, 0, 0, 0.18), 8))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("hovered", "ItemList", caja(Color(1, 1, 1, 0.04), 4, Color.TRANSPARENT, 2))
	for nombre: String in ["selected", "selected_focus", "cursor", "cursor_unfocused", "hovered_selected",
			"hovered_selected_focus"]:
		t.set_stylebox(nombre, "ItemList", caja(Color(ORO, 0.16), 4, Color(ORO, 0.5), 2))
	t.set_color("font_color", "ItemList", TEXTO)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_color("font_hovered_color", "ItemList", Color.WHITE)
	for barra: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", barra, caja(Color(0, 0, 0, 0.2), 4, Color.TRANSPARENT, 3))
		t.set_stylebox("grabber", barra, caja(Color(ORO, 0.35), 4, Color.TRANSPARENT, 3))
		t.set_stylebox("grabber_highlight", barra, caja(Color(ORO, 0.6), 4, Color.TRANSPARENT, 3))
		t.set_stylebox("grabber_pressed", barra, caja(ORO, 4, Color.TRANSPARENT, 3))
	t.set_stylebox("panel", "TooltipPanel", caja(PANEL_CLARO, 6, Color(ORO, 0.5), 8))
	t.set_color("font_color", "TooltipLabel", TEXTO)
	_tema = t
	return t


## La serif con las letras separadas, para el nombre del programa y los rotulos grandes.
static func titular(separacion: int = 6) -> FontVariation:
	var fuente: FontVariation = FontVariation.new()
	fuente.base_font = serif()
	fuente.spacing_glyph = separacion
	return fuente


static func titulo(texto_titulo: String, tamano: int = 30, color: Color = TEXTO) -> Label:
	var etiqueta: Label = Label.new()
	etiqueta.text = texto_titulo
	etiqueta.add_theme_font_override("font", serif())
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.add_theme_color_override("font_color", color)
	return etiqueta


static func boton(texto_boton: String, al_pulsar: Callable) -> Button:
	var b: Button = Button.new()
	b.text = texto_boton
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func() -> void: Sonido.tocar("ui_clic"))
	b.pressed.connect(al_pulsar)
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			Sonido.tocar("ui_pasar"))
	return b


## Boton de la accion principal de una pantalla: relleno de oro.
static func boton_principal(texto_boton: String, al_pulsar: Callable) -> Button:
	var b: Button = boton(texto_boton, al_pulsar)
	b.add_theme_stylebox_override("normal", caja(ORO.darkened(0.12), 8, ORO, 10))
	b.add_theme_stylebox_override("hover", caja(ORO, 8, ORO.lightened(0.3), 10))
	b.add_theme_stylebox_override("pressed", caja(ORO.darkened(0.3), 8, ORO, 10))
	b.add_theme_stylebox_override("focus", caja(Color.TRANSPARENT, 8, Color.WHITE, 10))
	for nombre: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(nombre, Color("1a130d"))
	return b


## Varias opciones en fila de las que solo una queda marcada. al_cambiar recibe el indice.
static func selector(textos: Array[String], elegido: int, al_cambiar: Callable) -> HBoxContainer:
	var fila: HBoxContainer = HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var grupo: ButtonGroup = ButtonGroup.new()
	for i: int in textos.size():
		var b: Button = Button.new()
		b.text = textos[i]
		b.toggle_mode = true
		b.button_group = grupo
		b.button_pressed = i == elegido
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			Sonido.tocar("ui_clic")
			al_cambiar.call(i))
		fila.add_child(b)
	return fila


## Una fila de formulario: nombre a la izquierda, control a la derecha.
static func fila(nombre: String, control: Control, ancho: int = 300) -> HBoxContainer:
	var caja_fila: HBoxContainer = HBoxContainer.new()
	caja_fila.add_theme_constant_override("separation", 12)
	var etiqueta: Label = Label.new()
	etiqueta.text = nombre
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.custom_minimum_size.x = 150
	caja_fila.add_child(etiqueta)
	control.custom_minimum_size.x = ancho
	caja_fila.add_child(control)
	return caja_fila


## Deslizador de 0 a 100 % con su numero al lado. al_cambiar recibe de 0.0 a 1.0.
static func deslizador(valor: float, al_cambiar: Callable) -> HBoxContainer:
	var caja_fila: HBoxContainer = HBoxContainer.new()
	caja_fila.add_theme_constant_override("separation", 10)
	var barra: HSlider = HSlider.new()
	barra.min_value = 0
	barra.max_value = 100
	barra.step = 5
	barra.value = roundf(valor * 100.0)
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caja_fila.add_child(barra)
	var numero: Label = Label.new()
	numero.custom_minimum_size.x = 56
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	numero.text = "%d %%" % int(barra.value)
	caja_fila.add_child(numero)
	barra.value_changed.connect(func(v: float) -> void:
		numero.text = "%d %%" % int(v)
		al_cambiar.call(v / 100.0))
	return caja_fila


## Tarjeta con titulo para agrupar ajustes o contenidos.
static func seccion(titulo_seccion: String) -> Array:
	var panel: PanelContainer = PanelContainer.new()
	var columna: VBoxContainer = VBoxContainer.new()
	columna.add_theme_constant_override("separation", 10)
	panel.add_child(columna)
	if not titulo_seccion.is_empty():
		columna.add_child(titulo(titulo_seccion, 22, ORO))
	return [panel, columna]


## Da el foco del teclado a un control en el siguiente cuadro, si para entonces sigue en pantalla.
static func enfocar(control: Control) -> void:
	if control == null:
		return
	# Se guarda el numero del control y no el control: si lo borran antes del siguiente cuadro no pasa nada.
	var numero: int = control.get_instance_id()
	(func() -> void:
		var vivo: Control = instance_from_id(numero) as Control
		if vivo != null and vivo.is_inside_tree() and vivo.is_visible_in_tree():
			vivo.grab_focus()).call_deferred()


static func vaciar(contenedor: Node) -> void:
	for hijo: Node in contenedor.get_children():
		contenedor.remove_child(hijo)
		hijo.queue_free()


## Las letras de pieza que se muestran: las espanolas (C, A, T, D, R) solo con la interfaz en espanol y el ajuste puesto.
static func letras() -> String:
	if bool(Ajustes.leer("letras_es")) and TranslationServer.get_locale().begins_with("es"):
		return Notacion.LETRAS_ES
	return Notacion.LETRAS_PGN


## Pasa un SAN con letras de PGN (N, B, R, Q, K) a letras espanolas (C, A, T, D, R).
static func san_visible(san: String) -> String:
	if letras() == Notacion.LETRAS_PGN:
		return san
	var salida: String = ""
	for letra: String in san:
		var i: int = Notacion.LETRAS_PGN.find(letra)
		salida += Notacion.LETRAS_ES[i] if i >= 2 else letra
	return salida
