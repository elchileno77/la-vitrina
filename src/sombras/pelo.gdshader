shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D hebras : filter_linear_mipmap_anisotropic;
uniform vec4 color : source_color = vec4(0.2, 0.1, 0.05, 1.0);
uniform vec4 color2 : source_color = vec4(0.6, 0.4, 0.2, 1.0);
uniform int mechas = 0;        // 0 sin mechas, 1 balayage, 2 rayitos, 3 mechón frontal
uniform float largo = 0.4;     // Desde la coronilla hasta la punta, en metros.
uniform float corte = 9.0;     // Alto desde el que se esconde, medido desde la coronilla.
uniform float caida = 0.0;     // Inclinación del corte hacia la nuca.

void fragment() {
	vec4 h = texture(hebras, UV);
	if (UV2.x > corte + caida * UV2.y) discard;
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = n;
	float l = h.r;
	float hebra = 0.5 + 0.5 * sin(UV.x * 97.0 + sin(UV.x * 41.0) * 3.0);
	float bajo = clamp(-UV2.x / max(largo, 0.05), 0.0, 1.0);
	float m = 0.0;
	if (mechas == 1) m = smoothstep(0.38, 0.92, bajo + (hebra - 0.5) * 0.30);
	else if (mechas == 2) m = smoothstep(0.62, 0.80, hebra) * smoothstep(0.02, 0.18, bajo) * 0.85;
	else if (mechas == 3) m = (1.0 - smoothstep(-0.055, -0.030, UV2.y)) * smoothstep(0.02, 0.10, -UV2.x);
	vec3 tinte = mix(color.rgb, color2.rgb, m);
	vec3 c = tinte * mix(0.35, mix(1.9, 1.02, smoothstep(0.05, 0.55, dot(tinte, vec3(0.3, 0.59, 0.11)))), l);
	ALBEDO = c * mix(0.45, 1.0, COLOR.r);
	// Banda de brillo que sigue las hebras.
	float v = 1.0 - abs(dot(n, normalize(VIEW)) - 0.72) * 3.2;
	EMISSION = (tinte * 0.5 * (1.0 - 0.8 * smoothstep(0.1, 0.5, tinte.g)) + 0.03) * pow(clamp(v, 0.0, 1.0), 2.0) * smoothstep(0.45, 0.95, l) * 0.35 * COLOR.r;
	ROUGHNESS = 0.55;
	SPECULAR = 0.25;
	ALPHA = h.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(hebras, 0));
}
