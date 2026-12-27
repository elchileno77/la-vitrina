shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D vello : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 color : source_color = vec4(0.04, 0.03, 0.03, 1.0);
uniform float parpadeo = 0.0;
uniform vec4 giro = vec4(0.0, 0.0, 0.0, 1.0);

void vertex() {
	vec3 d = CUSTOM0.xyz;
	d += 2.0 * cross(giro.xyz, cross(giro.xyz, d) + giro.w * d);
	VERTEX += d * parpadeo;
}

void fragment() {
	vec4 t = texture(vello, UV);
	ALBEDO = t.rgb * color.rgb;
	ALPHA = t.a;
	ROUGHNESS = 1.0;
}
