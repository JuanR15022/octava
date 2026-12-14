class_name Marca
extends Control
## El logo de OCTAVA: un peon con corona (el peon que llego a la octava fila). Se dibuja con vectores, asi
## queda nitido a cualquier tamano. "corona" y "brillo" sirven para animar la entrada.
## El icono del programa (arte/marca/icono.svg) usa estas mismas medidas.

var corona: float = 1.0:
	set(valor):
		corona = valor
		queue_redraw()
var brillo: float = 0.0:
	set(valor):
		brillo = valor
		queue_redraw()
var tinta: Color = Estilo.ORO:
	set(valor):
		tinta = valor
		queue_redraw()


func _init(lado: float = 96.0) -> void:
	custom_minimum_size = Vector2(lado, lado)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var escala: float = minf(size.x, size.y) / 100.0
	draw_set_transform((size - Vector2(100, 100) * escala) * 0.5, 0.0, Vector2(escala, escala))
	if brillo > 0.0:
		for anillo: int in 10:
			draw_circle(Vector2(50, 34), 16.0 + anillo * 5.0, Color(tinta.lightened(0.4), brillo * 0.05))
	# Base, cuerpo, collar y cabeza.
	draw_rect(Rect2(31, 78, 38, 9), tinta)
	draw_circle(Vector2(31, 82.5), 4.5, tinta)
	draw_circle(Vector2(69, 82.5), 4.5, tinta)
	var cuerpo: PackedVector2Array = PackedVector2Array()
	for paso: int in 9:
		var t: float = paso / 8.0
		cuerpo.append(Vector2(44.5, 55).lerp(Vector2(44, 69), t).lerp(Vector2(44, 69).lerp(Vector2(35, 78), t), t))
	for paso: int in 9:
		var t: float = paso / 8.0
		cuerpo.append(Vector2(65, 78).lerp(Vector2(56, 69), t).lerp(Vector2(56, 69).lerp(Vector2(55.5, 55), t), t))
	draw_colored_polygon(cuerpo, tinta)
	var collar: PackedVector2Array = PackedVector2Array()
	for paso: int in 24:
		var angulo: float = TAU * paso / 24.0
		collar.append(Vector2(50, 53) + Vector2(cos(angulo) * 13.5, sin(angulo) * 3.4))
	draw_colored_polygon(collar, tinta)
	draw_circle(Vector2(50, 39), 11.5, tinta)
	# La corona cae desde arriba.
	if corona > 0.0:
		var caida: Vector2 = Vector2(0, -(1.0 - corona) * 30.0)
		var color: Color = Color(tinta.lightened(0.18 + 0.4 * brillo), clampf(corona * 1.6, 0.0, 1.0))
		draw_colored_polygon(PackedVector2Array([Vector2(39.5, 23.5) + caida, Vector2(38, 10.5) + caida,
			Vector2(44.5, 16.5) + caida, Vector2(50, 7.5) + caida, Vector2(55.5, 16.5) + caida, Vector2(62, 10.5) + caida,
			Vector2(60.5, 23.5) + caida]), color)
		for punta: Vector2 in [Vector2(38, 10.5), Vector2(50, 7.5), Vector2(62, 10.5)]:
			draw_circle(punta + caida, 2.1, color)
