// La vista 3D se funde con el fondo del programa por los bordes: sin marco duro alrededor del tablero.
shader_type canvas_item;

// Estrecho: el encuadre deja el tablero a un 6,5 % del borde y un fundido mas ancho oscurecia sus filas de fuera.
uniform float borde = 0.06;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 d = min(UV, vec2(1.0) - UV);
	float a = smoothstep(0.0, borde, d.x) * smoothstep(0.0, borde, d.y);
	COLOR = vec4(c.rgb, c.a * a);
}
