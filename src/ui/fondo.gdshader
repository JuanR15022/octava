shader_type canvas_item;
// Fondo de todo el programa: penumbra calida, mas clara donde cae la lampara. Lleva un grano minimo para que
// el degradado no forme anillos en pantallas de 8 bits.
// Con el tablero en 3D y un ambiente elegido (Fondo3D.telon()), toma sus tonos y deja adivinar, muy borrosa, la mesa
// en que esta el tablero (su madera o su piedra), con la luz de la lampara centrada en el tablero: la imagen 3D se
// funde con algo que es su continuacion, no con negro.

uniform vec3 fondo = vec3(0.09, 0.07, 0.06);
uniform vec3 luz = vec3(0.2, 0.135, 0.085);
uniform sampler2D mesa : source_color, repeat_enable, filter_linear_mipmap;
uniform float mezcla = 0.0;
// Donde esta la imagen 3D en la pantalla (centro en UV) y cuanto mide su medio lado (en altos de pantalla).
uniform vec2 centro = vec2(0.4, 0.45);
uniform float radio = 0.45;
// La imagen 3D misma (Fondo3D.prolongar) y su rectangulo en UV de la pantalla (x, y, ancho, alto). Junto a la imagen, el
// fondo prolonga muy borroso el color de su borde: asi el fundido de la imagen cae sobre su propio tono y no se adivina
// el corte, sea cual sea el ambiente, la luz o el giro de la camara (un tono fijo no empataba con la piedra).
uniform sampler2D imagen : source_color, filter_linear, repeat_disable;
uniform float con_imagen = 0.0;
uniform vec4 caja = vec4(0.3, 0.1, 0.4, 0.8);

float azar(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float ancho = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec3 color;
	if (mezcla > 0.0) {
		vec2 p = UV - centro;
		p.x *= ancho;
		// La luz de la lampara cae sobre el tablero: junto a la imagen 3D la mesa tiene su tono; lejos, penumbra.
		float lejos = max(abs(p.x), abs(p.y)) / max(radio, 0.01);
		float cerca = 1.0 - smoothstep(0.95, 2.4, lejos);
		color = mix(fondo, luz, cerca * cerca);
		// La mesa, desenfocada (un nivel chico de su textura): solo su veta o sus losas, en claro y oscuro.
		vec3 veta = textureLod(mesa, p * 1.15 + vec2(0.37, 0.21), 3.0).rgb;
		float tono = dot(veta, vec3(0.3, 0.5, 0.2));
		color *= mix(1.0, 0.55 + tono * 1.6, mezcla);
		if (con_imagen > 0.0) {
			// Donde cae este punto en la imagen 3D (0-1 dentro de ella) y cuanto se aleja de ella, en lados de la imagen.
			vec2 q = (UV - caja.xy) / max(caja.zw, vec2(0.001));
			vec2 fuera = max(max(-q, q - vec2(1.0)), vec2(0.0));
			float aparte = length(fuera);
			float dentro = min(min(q.x, q.y), min(1.0 - q.x, 1.0 - q.y));
			// Solo hace falta cerca del borde: dentro, la imagen tapa el fondo; lejos, manda la penumbra del ambiente.
			if (aparte < 0.4 && dentro < 0.12) {
				// Cada lado de la imagen da su color: el promedio de su franja de borde a lo largo del lado (nunca hacia
				// dentro, que repetiria el tablero), mas ancho cuanto mas lejos. Pesan mas los lados mas cercanos.
				float paso = 0.05 + aparte * 0.3;
				vec2 c = clamp(q, vec2(0.0), vec2(1.0));
				vec3 suma = vec3(0.0);
				float pesos = 0.0;
				for (int l = 0; l < 4; l++) {
					vec2 punto = l == 0 ? vec2(0.0, c.y) : (l == 1 ? vec2(1.0, c.y) : (l == 2 ? vec2(c.x, 0.0) : vec2(c.x, 1.0)));
					vec2 franja = l == 0 ? vec2(0.04, c.y) : (l == 1 ? vec2(0.96, c.y) : (l == 2 ? vec2(c.x, 0.04) : vec2(c.x, 0.96)));
					vec2 rumbo = l < 2 ? vec2(0.0, 1.0) : vec2(1.0, 0.0);
					vec3 lado = vec3(0.0);
					for (int k = -3; k <= 3; k++) {
						float w = 4.0 - abs(float(k));
						lado += texture(imagen, clamp(franja + rumbo * float(k) * paso, vec2(0.04), vec2(0.96))).rgb * w;
					}
					float d = length(q - punto);
					float w_lado = 1.0 / (d * d + 0.0004);
					suma += lado / 16.0 * w_lado;
					pesos += w_lado;
				}
				vec3 borde = suma / pesos;
				// Un poco de la losa o la veta tambien aqui, para que no sea una mancha lisa.
				borde *= mix(1.0, 0.55 + tono * 1.6, mezcla * 0.35);
				float peso = 1.0 - smoothstep(0.0, 0.4, aparte);
				color = mix(color, borde, peso * con_imagen);
			}
		}
	} else {
		vec2 p = UV - vec2(0.4, 0.45);
		p.x *= ancho;
		float cerca = smoothstep(1.0, 0.0, length(p));
		color = mix(fondo, luz, cerca * cerca * 0.9);
	}
	color += (azar(FRAGCOORD.xy) - 0.5) * 0.012;
	COLOR = vec4(color, 1.0);
}
