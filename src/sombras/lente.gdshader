shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// El tercio de arriba del molde (UV.y < 0,33) es cristal; el resto, marco.
uniform vec4 cristal : source_color = vec4(0.9, 0.95, 1.0, 0.10);
uniform vec4 marco : source_color = vec4(0.62, 0.44, 0.17, 1.0);

void fragment() {
	bool es_marco = UV.y > 0.33;
	ALBEDO = es_marco ? marco.rgb : cristal.rgb;
	ALPHA = es_marco ? 1.0 : cristal.a;
	METALLIC = es_marco ? 0.6 : 0.0;
	ROUGHNESS = es_marco ? 0.28 : 0.12;
	SPECULAR = es_marco ? 0.5 : 0.35;
}
