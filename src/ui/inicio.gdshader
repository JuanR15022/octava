shader_type canvas_item;
// La luz de la entrada: un halo dorado detras del logo, unos rayos muy tenues que giran despacio y la onda que
// sale cuando la corona cae. Todo se suma sobre el fondo de siempre.

uniform float fuerza = 0.0;
uniform float onda = -1.0;
uniform vec2 centro = vec2(0.5, 0.4);
uniform vec3 oro = vec3(0.79, 0.64, 0.29);

float azar(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 p = UV - centro;
	p.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float d = length(p);
	float halo = exp(-d * d * 11.0) * 0.42 + exp(-d * d * 60.0) * 0.25;
	float angulo = atan(p.y, p.x);
	float rayos = (0.5 + 0.5 * sin(angulo * 9.0 + TIME * 0.21)) * (0.5 + 0.5 * sin(angulo * 23.0 - TIME * 0.13));
	rayos *= exp(-d * 3.6) * smoothstep(0.03, 0.16, d) * 0.3;
	float anillo = 0.0;
	if (onda >= 0.0) {
		anillo = smoothstep(0.035, 0.0, abs(d - onda)) * max(0.0, 1.0 - onda * 1.25) * 0.55;
	}
	float a = (halo + rayos) * fuerza + anillo;
	a += (azar(FRAGCOORD.xy) - 0.5) * 0.012;
	COLOR = vec4(mix(oro, vec3(1.0, 0.93, 0.74), clamp(halo * fuerza, 0.0, 1.0)), clamp(a, 0.0, 1.0));
}
