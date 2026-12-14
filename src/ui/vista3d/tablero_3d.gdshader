// Cara de arriba del tablero 3D: casillas (madera en parquet, marmol con vetas, pizarra o pintado), filete dorado y
// marco. Coordenadas locales: las casillas van de -4 a 4 en X y Z; a1 queda en (-3.5, 3.5) con las blancas cerca.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 clara : source_color = vec3(0.89, 0.79, 0.63);
uniform vec3 oscura : source_color = vec3(0.54, 0.35, 0.23);
uniform vec3 borde : source_color = vec3(0.29, 0.18, 0.12);
uniform vec3 oro : source_color = vec3(0.83, 0.66, 0.36);
uniform float material = 0.0;

varying vec3 local_pos;

float h3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1.0, 0.0, 0.0)), f.x), mix(h3(i + vec3(0.0, 1.0, 0.0)), h3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(h3(i + vec3(0.0, 0.0, 1.0)), h3(i + vec3(1.0, 0.0, 1.0)), f.x), mix(h3(i + vec3(0.0, 1.0, 1.0)), h3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * n3(p);
		p = p * 2.02 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 p = local_pos.xz;
	vec2 q = abs(p);
	float lejos = max(q.x, q.y);
	// Las casillas, el filete y el marco se pintan aqui, dentro de una sola cara: el antialias de la tarjeta (MSAA) no
	// ve esos cortes y quedaban en escalera, pixel a pixel. Se suavizan a mano con lo que mide un pixel sobre el
	// tablero en ese punto (fwidth): cada corte se funde en un pixel, de cerca y de lejos.
	vec2 pixel = max(fwidth(p), vec2(1e-5));
	float pixel_lejos = max(fwidth(lejos), 1e-5);
	float rugoso = 0.45;
	float metalico = 0.0;
	float capa = 0.4;
	// Casillas.
	vec2 celda = floor(clamp(p + 4.0, vec2(0.0), vec2(7.999)));
	bool es_oscura = mod(celda.x + celda.y, 2.0) > 0.5;
	vec2 f = fract(p + 4.0);
	vec2 al_corte = min(f, 1.0 - f);
	// 0 justo en el corte entre dos casillas, 1 a un pixel de el: ahi la casilla se funde con el tono medio.
	float dentro = clamp(min(al_corte.x / pixel.x, al_corte.y / pixel.y), 0.0, 1.0);
	vec3 base = mix((clara + oscura) * 0.5, es_oscura ? oscura : clara, dentro);
	vec3 c;
	float n;
	if (material < 0.5) {
		// Parquet: la veta cambia de direccion en cada casilla.
		vec2 veta = es_oscura ? p.xy : p.yx;
		n = fbm3(vec3(veta.x * 0.9, veta.y * 22.0, celda.x * 3.1 + celda.y * 7.7));
		c = base * (0.82 + 0.36 * n);
		rugoso = 0.5 - n * 0.15;
		capa = 0.45;
	} else if (material < 1.5) {
		n = fbm3(vec3(p * 1.7, 0.5));
		float vetas = pow(1.0 - abs(sin((p.x * 0.8 + p.y * 0.55) * 3.0 + n * 9.0)), 12.0);
		c = mix(base, base * (es_oscura ? 1.55 : 0.72), vetas * 0.65 * dentro) * (0.93 + 0.12 * n);
		rugoso = 0.12;
		capa = 0.9;
	} else if (material < 2.5) {
		n = fbm3(vec3(p * 9.0, 1.0));
		c = base * (0.86 + 0.22 * n);
		rugoso = 0.72 - n * 0.2;
		capa = 0.0;
	} else {
		n = fbm3(vec3(p * 3.0, 2.0));
		c = base * (0.95 + 0.07 * n);
		rugoso = 0.3;
		capa = 0.7;
	}
	// La junta entre casillas: nunca mas fina que un pixel (mas fina, parpadea al mover la camara).
	float junta = min(al_corte.x, al_corte.y);
	c *= mix(0.78, 1.0, smoothstep(0.0, max(0.014, min(pixel.x, pixel.y) * 1.5), junta));
	// Filete dorado.
	float en_filete = smoothstep(4.0 - pixel_lejos, 4.0 + pixel_lejos, lejos);
	c = mix(c, oro, en_filete);
	metalico = en_filete;
	rugoso = mix(rugoso, 0.32, en_filete);
	capa = mix(capa, 0.0, en_filete);
	// Marco.
	float en_marco = smoothstep(4.07 - pixel_lejos, 4.07 + pixel_lejos, lejos);
	float a_lo_largo = q.x > q.y ? p.y : p.x;
	float n_marco = fbm3(vec3(a_lo_largo * 1.2, lejos * 26.0, 4.0));
	c = mix(c, borde * (0.8 + 0.4 * n_marco), en_marco);
	metalico = mix(metalico, 0.0, en_marco);
	rugoso = mix(rugoso, 0.4, en_marco);
	capa = mix(capa, 0.6, en_marco);
	ALBEDO = c;
	ROUGHNESS = clamp(rugoso, 0.05, 1.0);
	METALLIC = metalico;
	CLEARCOAT = capa;
	CLEARCOAT_ROUGHNESS = 0.2;
}
