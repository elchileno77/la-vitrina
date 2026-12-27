shader_type spatial;
render_mode specular_disabled;
// Ojo con profundidad: borde oscuro del iris, sombra del párpado, reflejo de la córnea y mirada que se mueve.
uniform sampler2D ojos : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 mirada = vec2(0.0);  // Cuánto se corre el iris en el molde.
varying vec3 arriba;

void vertex() {
	arriba = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	// Los dos ojos del molde: centro y radio del iris.
	vec2 centro = distance(UV, vec2(0.293, 0.702)) < distance(UV, vec2(0.707, 0.296)) ? vec2(0.293, 0.702) : vec2(0.707, 0.296);
	vec2 p = UV - mirada - centro;
	float d = length(p) / 0.113;
	vec3 c = texture(ojos, centro + p).rgb;
	float iris = 1.0 - smoothstep(0.92, 1.04, d);
	// El iris real es menos saturado y más oscuro arriba, donde lo tapa la córnea.
	c.gb = mix(c.gb, max(c.gb, c.r * vec2(0.52, 0.26)), iris);  // El café salía rojo.
	c = mix(c, min(mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.70) * mix(0.75, 1.55, smoothstep(-0.7, 0.8, p.y / 0.113)), vec3(0.42)), iris);
	c *= 1.0 - 0.75 * smoothstep(0.72, 0.98, d) * (1.0 - smoothstep(1.0, 1.16, d));
	c = mix(c, c * vec3(0.82, 0.76, 0.75), smoothstep(1.1, 2.2, d));
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 u = normalize(arriba);
	float techo = smoothstep(0.02, 0.42, dot(n, u));  // Sombra del párpado y las pestañas.
	c *= mix(1.0, 0.55, techo);
	ALBEDO = c * mix(vec3(0.80, 0.75, 0.73), vec3(0.92), iris);
	ROUGHNESS = 1.0;
	// Dos reflejos: la ventana de arriba y uno débil de rebote.
	vec3 r = reflect(-v, n);
	float a = smoothstep(0.965, 0.997, dot(r, normalize(vec3(-0.38, 0.42, 0.82))));
	float b = smoothstep(0.93, 0.99, dot(r, normalize(vec3(0.42, -0.30, 0.85)))) * 0.10;
	EMISSION = vec3(1.0, 0.97, 0.93) * (a * 0.75 + b) + c * 0.04;
}
