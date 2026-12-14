shader_type canvas_item;
// El tablero y su marco, pintados por formula: cada casilla es su propio trozo de madera, marmol o pizarra.
// Asi cambia de material y de color sin dibujar ni guardar ninguna imagen (y sin arte de terceros).

uniform vec3 clara = vec3(0.89, 0.79, 0.63);
uniform vec3 oscura = vec3(0.54, 0.35, 0.23);
uniform vec3 borde = vec3(0.23, 0.14, 0.09);
uniform vec3 filete = vec3(0.79, 0.64, 0.29);
uniform float marco = 0.04;    // ancho del marco, en fraccion de (marco + tablero)
uniform float sombra = 0.03;   // margen exterior reservado a la sombra, en fraccion del rectangulo
uniform float material = 0.0;  // 0 madera, 1 marmol, 2 pizarra, 3 pintado
uniform float aliento = 0.0;

float azar(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1.0, 0.0)), f.x), mix(azar(i + vec2(0.0, 1.0)), azar(i + vec2(1.0, 1.0)), f.x), f.y);
}

float nubes(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * ruido(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

vec3 madera(vec3 base, vec2 p, float fuerza) {
	float ondas = nubes(vec2(p.x * 1.6, p.y * 0.4));
	float anillos = sin((p.x + ondas * 1.5) * 15.0) * 0.5 + 0.5;
	float fibra = ruido(vec2(p.x * 70.0, p.y * 2.5));
	return base * (1.0 + fuerza * ((anillos - 0.5) * 0.09 + (fibra - 0.5) * 0.045 + (ondas - 0.5) * 0.16));
}

vec3 marmol(vec3 base, vec2 p, float fuerza) {
	float nube = nubes(p * 2.2);
	float vena = pow(1.0 - abs(sin((p.x * 1.3 + p.y) * 2.6 + nubes(p * 3.1) * 6.0)), 16.0);
	return base * (1.0 + fuerza * ((nube - 0.5) * 0.2 - vena * 0.2));
}

vec3 pizarra(vec3 base, vec2 p, float fuerza) {
	float grano = ruido(p * 46.0);
	float nube = nubes(p * 2.6);
	return base * (1.0 + fuerza * ((grano - 0.5) * 0.09 + (nube - 0.5) * 0.2));
}

vec3 textura(vec3 base, vec2 p, float fuerza) {
	if (material < 0.5) {
		return madera(base, p, fuerza);
	} else if (material < 1.5) {
		return marmol(base, p, fuerza);
	} else if (material < 2.5) {
		return pizarra(base, p, fuerza);
	}
	return madera(base, p, fuerza * 0.3);
}

void fragment() {
	vec2 q = (UV - vec2(sombra)) / (1.0 - 2.0 * sombra);
	vec2 fuera = max(max(-q, q - vec2(1.0)), vec2(0.0));
	if (fuera.x > 0.0 || fuera.y > 0.0) {
		// Sombra blanda bajo el tablero, un poco caida hacia abajo.
		vec2 corrida = max(max(-(q - vec2(0.0, 0.012)), (q - vec2(0.0, 0.012)) - vec2(1.0)), vec2(0.0));
		float lejos = length(corrida) * (1.0 - 2.0 * sombra) / sombra;
		COLOR = vec4(0.0, 0.0, 0.0, 0.42 * pow(max(0.0, 1.0 - lejos), 2.0));
	} else {
		vec2 t = (q - vec2(marco)) / (1.0 - 2.0 * marco);
		vec3 color;
		if (t.x < 0.0 || t.y < 0.0 || t.x > 1.0 || t.y > 1.0) {
			float dx = min(q.x, 1.0 - q.x);
			float dy = min(q.y, 1.0 - q.y);
			float orilla = min(dx, dy);
			// La veta corre a lo largo de cada liston del marco.
			vec2 p = dy < dx ? vec2(q.y * 9.0, q.x * 2.0) : vec2(q.x * 9.0, q.y * 2.0);
			color = madera(borde, p + vec2(3.0, 11.0), 1.6);
			color *= 0.82 + 0.18 * smoothstep(0.0, marco * 0.35, orilla);
			color *= 1.0 - 0.25 * smoothstep(marco * 0.55, marco, orilla);
			if (marco - orilla < 0.0032) {
				color = filete * (0.78 + 0.3 * ruido(q * 90.0));
			}
		} else {
			vec2 c = t * 8.0;
			vec2 celda = floor(c);
			vec2 f = fract(c);
			float es_oscura = mod(celda.x + celda.y, 2.0);
			vec3 base = mix(clara, oscura, es_oscura);
			vec2 p = f + vec2(azar(celda) * 37.0, azar(celda + vec2(3.7, 1.3)) * 53.0);
			if (es_oscura > 0.5) {
				p = p.yx;
			}
			// En las casillas claras la veta se nota mas: se suaviza para que no compita con las piezas.
			color = textura(base, p * 1.3, mix(0.6, 1.0, es_oscura));
			float canto = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
			color *= 0.94 + 0.06 * smoothstep(0.0, 0.03, canto);
			// La lampara: algo mas de luz arriba a la izquierda.
			color *= 1.05 - 0.13 * distance(t, vec2(0.42, 0.38));
		}
		COLOR = vec4(color * (1.0 + aliento), 1.0);
	}
}
