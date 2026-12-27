shader_type spatial;
render_mode specular_disabled;
// Ojo con profundidad: borde oscuro del iris, sombra del párpado, reflejo de la córnea y mirada que se mueve.
uniform sampler2D ojos : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 mirada = vec2(0.0);  // Cuánto se corre el iris en el molde.
varying vec3 arriba;

float azar(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float ondula(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1, 0)), f.x), mix(azar(i + vec2(0, 1)), azar(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	arriba = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	// Los dos ojos del molde: centro y radio del iris.
	vec2 centro = distance(UV, vec2(0.293, 0.702)) < distance(UV, vec2(0.707, 0.296)) ? vec2(0.293, 0.702) : vec2(0.707, 0.296);
	vec2 p = UV - mirada - centro;
	float d = length(p) / 0.113;
	vec3 c = texture(ojos, centro + p).rgb;
	float iris = 1.0 - smoothstep(0.86, 1.08, d);  // El borde del iris se funde con el blanco.
	// El iris real es menos saturado y más oscuro arriba, donde lo tapa la córnea.
	c.gb = mix(c.gb, max(c.gb, c.r * vec2(0.52, 0.26)), iris);  // El café salía rojo.
	c = mix(c, min(mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.70) * mix(0.75, 1.55, smoothstep(-0.7, 0.8, p.y / 0.113)), vec3(0.42)), iris);
	// Fibras del iris: rayos finos que nacen de la pupila, con un collar más claro alrededor.
	float gira = atan(p.y, p.x);
	float fibra = ondula(vec2(gira * 14.0 + 50.0, d * 3.0)) * 0.6 + ondula(vec2(gira * 31.0 + 120.0, d * 5.0)) * 0.4;
	float corona = smoothstep(0.34, 0.46, d);
	c *= mix(1.0, mix(0.55, 1.50, fibra) * mix(1.25, 0.95, smoothstep(0.45, 0.80, d)), iris * corona);
	c = mix(c, vec3(0.006), iris * (1.0 - smoothstep(0.30, 0.37, d)));  // Pupila.
	c *= 1.0 - 0.50 * smoothstep(0.66, 1.00, d) * (1.0 - smoothstep(1.0, 1.22, d));
	c = mix(c, c * vec3(0.82, 0.76, 0.75), smoothstep(1.1, 2.2, d));
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 u = normalize(arriba);
	float techo = smoothstep(0.02, 0.42, dot(n, u));  // Sombra del párpado y las pestañas.
	c *= mix(1.0, 0.55, techo);
	// Venitas y tono tibio hacia las comisuras.
	c = mix(c, c * vec3(1.0, 0.86, 0.82), (1.0 - iris) * smoothstep(1.5, 2.8, d) * 0.7);
	ALBEDO = c * mix(vec3(0.86, 0.81, 0.79), vec3(1.0), iris);
	ROUGHNESS = 1.0;
	// Dos reflejos: la ventana de arriba y uno débil de rebote.
	vec3 r = reflect(-v, n);
	float a = smoothstep(0.965, 0.997, dot(r, normalize(vec3(-0.38, 0.42, 0.82))));
	float b = smoothstep(0.93, 0.99, dot(r, normalize(vec3(0.42, -0.30, 0.85)))) * 0.10;
	// La lágrima brilla justo sobre el párpado de abajo.
	float lagrima = smoothstep(0.30, 0.46, -dot(n, u)) * (1.0 - smoothstep(0.50, 0.62, -dot(n, u))) * 0.10;
	EMISSION = vec3(1.0, 0.97, 0.93) * (a * 0.85 + b + lagrima) + c * mix(0.03, 0.10, iris);
}
