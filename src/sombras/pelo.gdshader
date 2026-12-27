shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D hebras : filter_linear_mipmap_anisotropic;
uniform vec4 color : source_color = vec4(0.2, 0.1, 0.05, 1.0);
uniform float corte = 9.0;     // Alto desde el que se esconde, medido desde la coronilla.
uniform float caida = 0.0;     // Inclinación del corte hacia la nuca.

void fragment() {
	vec4 h = texture(hebras, UV);
	if (UV2.x > corte + caida * UV2.y) discard;
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = n;
	float l = h.r;
	vec3 c = color.rgb * mix(0.35, 1.9, l);
	ALBEDO = c * mix(0.45, 1.0, COLOR.r);
	// Banda de brillo que sigue las hebras.
	float v = 1.0 - abs(dot(n, normalize(VIEW)) - 0.72) * 3.2;
	EMISSION = (color.rgb * 0.5 + 0.03) * pow(clamp(v, 0.0, 1.0), 2.0) * smoothstep(0.45, 0.95, l) * 0.35 * COLOR.r;
	ROUGHNESS = 0.55;
	SPECULAR = 0.25;
	ALPHA = h.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(hebras, 0));
}
