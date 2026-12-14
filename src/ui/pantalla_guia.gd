class_name PantallaGuia
extends Control
## Presentación y cierre de la primera partida. Las otras etapas usan las pantallas de juego y estudio.

signal accion(clave: String)

var titulo: String
var texto: String
var botones: Array[Dictionary] = []
var cancelar: String = "saltar"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro: CenterContainer = CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size.x = 560
	panel.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PANEL, 18, Estilo.ORO, 32))
	centro.add_child(panel)
	var columna: VBoxContainer = VBoxContainer.new()
	columna.add_theme_constant_override("separation", 14)
	panel.add_child(columna)
	columna.add_child(Estilo.titulo(titulo, 36, Estilo.ORO))
	var cuerpo: Label = Estilo.titulo(texto, 20, Estilo.TEXTO)
	cuerpo.custom_minimum_size.x = 490
	cuerpo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(cuerpo)
	for i: int in botones.size():
		var dato: Dictionary = botones[i]
		var enviar: Callable = func() -> void: accion.emit(str(dato["clave"]))
		var boton: Button = Estilo.boton_principal(str(dato["texto"]), enviar) if i == 0 else Estilo.boton(str(dato["texto"]), enviar)
		columna.add_child(boton)
		if i == 0:
			Estilo.enfocar(boton)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		accion.emit(cancelar)
