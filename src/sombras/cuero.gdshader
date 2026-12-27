shader_type spatial;
render_mode cull_disabled;
// Zapatos. Bajo una falda quedan un paso atrás en profundidad, para que la tela siempre los tape.
uniform sampler2D dibujo : source_color, filter_linear_mipmap_anisotropic;
uniform float atras = 0.0;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	vec4 lejos = PROJECTION_MATRIX * vec4(v.xyz + normalize(v.xyz) * atras, 1.0);
	POSITION.z = lejos.z / lejos.w * POSITION.w;
}

void fragment() {
	ALBEDO = texture(dibujo, UV).rgb;
	ROUGHNESS = 0.38;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
