// Copia diminuta y promediada de la imagen 3D (Tablero3D._reduccion): de aqui lee el fondo del programa el color del
// borde. Leer la imagen grande punto a punto dejaba rayas: una linea fina (el filo del tablero) caia en una muestra si
// y en la de al lado no. Las imagenes de un SubViewport no tienen mipmaps, asi que el promedio se hace aqui.
shader_type canvas_item;

uniform sampler2D origen : filter_linear, repeat_disable;

void fragment() {
	// Cada punto de la copia cubre un cuadro de la imagen grande: 4x4 muestras dentro de ese cuadro.
	vec2 celda = SCREEN_PIXEL_SIZE;
	vec3 suma = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		for (int j = 0; j < 4; j++) {
			suma += texture(origen, UV + (vec2(float(i), float(j)) - 1.5) * celda * 0.25).rgb;
		}
	}
	COLOR = vec4(suma / 16.0, 1.0);
}
