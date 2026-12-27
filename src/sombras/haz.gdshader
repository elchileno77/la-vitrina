shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Haz de un foco en el aire de la sala.
uniform vec3 color : source_color = vec3(1.0, 0.85, 0.7);
uniform float fuerza = 0.10;
varying float baja;
void vertex() { baja = UV.y * 2.0; }
void fragment() {
	float borde = pow(abs(dot(normalize(NORMAL), VIEW)), 2.2);
	float polvo = 0.85 + 0.15 * sin(UV.x * 37.0 + TIME * 0.35) * sin(UV.y * 23.0 - TIME * 0.22);
	ALBEDO = color;
	ALPHA = clamp(fuerza * borde * polvo * pow(1.0 - clamp(baja, 0.0, 1.0), 1.4), 0.0, 1.0);
}
