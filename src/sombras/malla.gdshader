shader_type spatial;
render_mode cull_disabled;
// Prenda interior lisa. Bajo la falda se adelgaza, para que no asome entre los pliegues.
uniform vec4 tono : source_color = vec4(0.15, 0.14, 0.17, 1.0);
uniform float desde = -9.0;
uniform float atras = 0.0;
uniform float sisa = 9.0;  // Con hombros descubiertos: ancho desde el que se ve la axila y no tela.
uniform vec3 axila = vec3(0.6, 0.4, 0.3);
varying float altura;
varying float ancho;

void vertex() {
	altura = VERTEX.y;
	ancho = abs(VERTEX.x);
	VERTEX -= NORMAL * 0.016 * (1.0 - smoothstep(desde - 0.05, desde + 0.02, altura));
	// Un paso atrás solo en profundidad: la falda siempre tapa lo que lleva debajo.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	vec4 lejos = PROJECTION_MATRIX * vec4(v.xyz + normalize(v.xyz) * atras * (1.0 - smoothstep(desde, desde + 0.05, altura)), 1.0);
	POSITION.z = lejos.z / lejos.w * POSITION.w;
}

void fragment() {
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = (ancho > sisa && altura > 1.30 ? axila : tono.rgb) * COLOR.rgb;
	ROUGHNESS = 0.9;
}
