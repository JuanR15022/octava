class_name Polvo
extends CPUParticles2D
## Motas de polvo doradas que flotan despacio en la luz de la lampara. Solo ambiente: muy pocas, muy tenues, y no
## reciben el raton. Con "modo sobrio" no se crean.


func _init() -> void:
	amount = 54
	lifetime = 11.0
	preprocess = 11.0
	randomness = 1.0
	emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	direction = Vector2(0.25, -1.0)
	spread = 50.0
	gravity = Vector2.ZERO
	initial_velocity_min = 5.0
	initial_velocity_max = 16.0
	scale_amount_min = 1.2
	scale_amount_max = 3.2
	var apagado: Color = Color(Estilo.ORO.lightened(0.35), 0.0)
	var rampa: Gradient = Gradient.new()
	rampa.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	rampa.colors = PackedColorArray([apagado, Color(apagado, 0.2), Color(apagado, 0.13), apagado])
	color_ramp = rampa
	z_index = 0


## Reparte las motas por toda la pantalla (se llama al cambiar el tamano).
func ajustar(tamano: Vector2) -> void:
	position = tamano * 0.5
	emission_rect_extents = tamano * 0.5


static func hace_falta() -> bool:
	return not bool(Ajustes.leer("sobrio")) and float(Ajustes.leer("velocidad")) > 0.0
