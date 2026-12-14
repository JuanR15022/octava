// Lo que se marca sobre las casillas en 3D: ultima jugada, pieza elegida, destinos, cursor, pistas, jaque y el velo
// de la promocion. Tres texturas de 8x8 (una celda por casilla) que el tablero rellena en cada redibujo.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D relleno : filter_nearest;
uniform sampler2D anillo : filter_nearest;
uniform sampler2D forma : filter_nearest;
uniform vec3 verde : source_color = vec3(0.3, 0.6, 0.35);
uniform vec3 oro : source_color = vec3(0.83, 0.66, 0.36);
uniform vec3 rojo : source_color = vec3(0.85, 0.2, 0.18);

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 c = clamp(local_pos.xz + 4.0, vec2(0.0), vec2(7.999));
	vec2 celda = floor(c);
	vec2 f = fract(c) - 0.5;
	vec2 uv = (celda + 0.5) / 8.0;
	vec4 r = texture(relleno, uv);
	vec4 a = texture(anillo, uv);
	vec4 m = texture(forma, uv);
	float d = length(f);
	// Los cortes van dentro de una cara: se suavizan a mano con lo que mide un pixel aqui (ver tablero_3d.gdshader).
	vec2 pixel = max(fwidth(local_pos.xz), vec2(1e-5));
	vec2 al_corte = 0.5 - abs(f);
	vec4 col = r;
	// El relleno de una casilla (ultima jugada, cursor) no acaba en escalera: se funde en su ultimo pixel.
	col.a *= clamp(min(al_corte.x / pixel.x, al_corte.y / pixel.y), 0.0, 1.0);
	float punto = m.r * (1.0 - smoothstep(0.12, 0.14, d));
	col = mix(col, vec4(verde * 0.75, 0.85), punto);
	float aro = m.g * smoothstep(0.37, 0.39, d) * (1.0 - smoothstep(0.46, 0.48, d));
	col = mix(col, vec4(verde * 0.8, 0.9), aro);
	float pista = a.a * smoothstep(0.38, 0.4, d) * (1.0 - smoothstep(0.46, 0.48, d));
	col = mix(col, vec4(a.rgb, 1.0), pista);
	float ancho = max(pixel.x, pixel.y);
	float marco = m.b * smoothstep(0.44 - ancho, 0.44 + ancho, max(abs(f.x), abs(f.y)));
	col = mix(col, vec4(oro, 1.0), marco);
	float pulso = m.a * (0.6 + 0.3 * sin(TIME * 6.0)) * (1.0 - smoothstep(0.05, 0.6, d));
	col = mix(col, vec4(rojo * 1.6, 0.9), pulso);
	ALBEDO = col.rgb;
	ALPHA = col.a;
}
