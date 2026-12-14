// Material de las piezas 3D: madera torneada (veta a lo largo de la pieza y anillos en las caras de arriba), marmol
// (vetas), metal o laca, todo procedural. Cada pieza tiene su "semilla": la misma madera, pero ninguna veta igual.
// Color de vertice: g marca la mitra del alfil torneado (ahi va su corte).
// Las piezas esculpidas (relieve = 1) traen su detalle fino en un mapa de relieve (ojos, ollares y crin del caballo,
// molduras) y su sombra propia en los huecos (mapa_ao): los dos son del mismo modelo CC0 que la malla.
// Debajo de 1,3 mm de alto va el fieltro (verde, mate). brillo enciende un borde dorado en la pieza elegida; jaque, uno
// rojo que late en el rey amenazado.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 color_base : source_color = vec3(0.86, 0.71, 0.5);
uniform vec3 color_veta : source_color = vec3(0.66, 0.47, 0.28);
uniform float patron = 0.0;
uniform float rugosidad = 0.4;
uniform float metal = 0.0;
uniform float barniz = 0.5;
uniform float oscura = 0.0;
instance uniform float brillo = 0.0;
instance uniform float jaque = 0.0;
instance uniform float semilla = 0.0;
instance uniform float relieve = 0.0;
// 0 en los trozos de una pieza rota: son astillas, no tienen fieltro debajo.
instance uniform float fieltro = 1.0;
uniform sampler2D mapa_relieve : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mapa_ao : hint_default_white, filter_linear_mipmap, repeat_disable;

varying vec3 local_pos;
varying vec3 local_normal;
varying vec4 marca;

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
	local_normal = NORMAL;
	marca = COLOR;
}

void fragment() {
	vec3 p = local_pos + vec3(semilla * 3.7, semilla * 1.3, semilla * 5.9);
	float n = fbm3(p * vec3(6.0, 2.5, 6.0));
	float mezcla = 0.0;
	float rugoso = rugosidad;
	float capa = barniz;
	vec3 base = color_base * (1.0 + (fract(semilla * 7.31) - 0.5) * 0.06);
	if (patron < 0.5) {
		// Madera: la veta corre a lo largo de la pieza (el torno corta el tronco a lo largo), ondulada; en lo que mira
		// hacia arriba se ven los anillos.
		float ondas = fbm3(p * vec3(2.5, 0.7, 2.5)) * 2.2;
		float vetas = fract((p.x * 0.8 + p.z * 0.6) * 11.0 + ondas + sin(p.y * 3.0 + semilla * 6.0) * 0.25);
		float linea = smoothstep(0.0, 0.18, vetas) * (1.0 - smoothstep(0.32, 0.6, vetas));
		float anillos = fract(length(p.xz - vec2(semilla * 0.3, 0.0)) * 14.0 + n * 1.2);
		float arriba = smoothstep(0.55, 0.9, abs(local_normal.y));
		mezcla = mix(linea * 0.42, smoothstep(0.1, 0.5, anillos) * 0.35, arriba) + (n - 0.5) * 0.35;
		// El poro: el brillo no es igual en toda la pieza.
		rugoso += (fbm3(p * 40.0) - 0.5) * 0.12;
	} else if (patron < 1.5) {
		float v = abs(sin((p.x + p.y * 0.7 + p.z * 0.4) * 7.0 + n * 7.0));
		mezcla = pow(1.0 - v, 10.0) + n * 0.15;
		rugoso += (n - 0.5) * 0.06;
	} else if (patron < 2.5) {
		mezcla = n * 0.35;
		rugoso += (n - 0.5) * 0.18 + (fbm3(p * 60.0) - 0.5) * 0.1;
	} else {
		mezcla = n * 0.1;
		rugoso += (fbm3(p * 30.0) - 0.5) * 0.05;
	}
	vec3 albedo = mix(base, color_veta, clamp(mezcla, 0.0, 1.0));
	float metalico = metal;
	// La ranura de la mitra: un corte en diagonal del lado de delante de la pieza.
	if (marca.g > 0.5) {
		vec3 c = local_pos - vec3(0.0, 0.97, 0.0);
		float plano = dot(c, normalize(vec3(0.6, 0.8, 0.0)));
		float corte = (1.0 - smoothstep(0.009, 0.016, abs(plano))) * step(0.02, local_pos.x);
		albedo = mix(albedo, albedo * 0.18, corte);
		rugoso = mix(rugoso, 0.9, corte);
		capa *= 1.0 - corte;
	}
	if (relieve > 0.5) {
		NORMAL_MAP = texture(mapa_relieve, UV).rgb;
		NORMAL_MAP_DEPTH = 1.0;
		// La sombra de los huecos (bajo la quijada, entre las orejas, en las molduras) tambien oscurece un poco el
		// color: asi se lee el volumen aunque la calidad no traiga oclusion ambiental.
		float hueco = texture(mapa_ao, UV).r;
		AO = hueco;
		AO_LIGHT_AFFECT = 0.4;
		albedo *= mix(0.62, 1.0, hueco);
	}
	// El fieltro de debajo.
	if (local_pos.y < 0.013 && fieltro > 0.5) {
		albedo = vec3(0.035, 0.09, 0.05);
		rugoso = 1.0;
		capa = 0.0;
		metalico = 0.0;
	}
	ALBEDO = albedo;
	ROUGHNESS = clamp(rugoso, 0.05, 1.0);
	METALLIC = metalico;
	CLEARCOAT = capa;
	CLEARCOAT_ROUGHNESS = 0.35;
	RIM = 0.12 + oscura * 0.12;
	RIM_TINT = 0.6;
	float borde = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION = vec3(1.0, 0.74, 0.32) * brillo * (0.25 + 1.6 * borde) + vec3(1.0, 0.16, 0.1) * jaque * 1.7 * borde * borde;
}
