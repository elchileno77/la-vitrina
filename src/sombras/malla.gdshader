shader_type spatial;
// Prenda interior lisa. Bajo la falda larga no se dibuja, para que no asome entre los pliegues.
uniform vec4 tono : source_color = vec4(0.15, 0.14, 0.17, 1.0);
uniform float desde = -9.0;
uniform float sisa = 9.0;  // Con hombros descubiertos: ancho desde el que se ve la axila y no tela.
uniform vec3 axila = vec3(0.6, 0.4, 0.3);
varying float altura;
varying float ancho;

void vertex() {
	altura = VERTEX.y;
	ancho = abs(VERTEX.x);
}

void fragment() {
	if (altura < desde) discard;
	ALBEDO = (ancho > sisa && altura > 1.30 ? axila : tono.rgb) * COLOR.rgb;
	ROUGHNESS = 0.9;
}
