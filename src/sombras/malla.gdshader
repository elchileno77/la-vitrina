shader_type spatial;
// Prenda interior lisa. Bajo la falda larga no se dibuja, para que no asome entre los pliegues.
uniform vec4 tono : source_color = vec4(0.15, 0.14, 0.17, 1.0);
uniform float desde = -9.0;
varying float altura;

void vertex() {
	altura = VERTEX.y;
}

void fragment() {
	if (altura < desde) discard;
	ALBEDO = tono.rgb * COLOR.rgb;
	ROUGHNESS = 0.9;
}
