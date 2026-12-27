shader_type spatial;
render_mode unshaded, shadows_disabled;
// Telón de la portada: resplandor cálido detrás de las modelos, focos desde arriba y polvo dorado flotando.

float azar(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

float foco(vec2 p, float x, float giro, float ancho) {
	vec2 q = p - vec2(x, 1.08);
	float a = atan(q.x, -q.y) - giro;
	return exp(-a * a / (ancho * ancho)) * smoothstep(1.35, 0.1, length(q));
}

float polvo(vec2 p, float n, float t) {
	p = p * n + vec2(sin(t * 0.13) * 0.4, -t * 0.10);
	vec2 i = floor(p);
	vec2 c = fract(p) - 0.5 - (vec2(azar(i), azar(i + 7.7)) - 0.5) * 0.6;
	float r = 0.05 + 0.13 * azar(i + 3.1);
	return smoothstep(r, r * 0.35, length(c)) * step(0.62, azar(i + 1.3)) * (0.45 + 0.55 * sin(t * (0.5 + azar(i)) + 6.28 * azar(i + 5.0)));
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);  // x de -1 a 1, y de 0 abajo a 1 arriba
	vec3 c = mix(vec3(0.030, 0.010, 0.040), vec3(0.070, 0.022, 0.085), smoothstep(0.0, 0.9, p.y));
	c += vec3(0.42, 0.17, 0.16) * exp(-dot((p - vec2(0.0, 0.52)) * vec2(1.7, 2.3), (p - vec2(0.0, 0.52)) * vec2(1.7, 2.3)));
	float t = TIME;
	float f = foco(p, -0.55, 0.42 + sin(t * 0.21) * 0.05, 0.10) + foco(p, 0.55, -0.42 + sin(t * 0.17 + 1.0) * 0.05, 0.10) + foco(p, 0.0, sin(t * 0.13) * 0.06, 0.13) * 0.8;
	c += vec3(0.34, 0.23, 0.17) * f;
	c += vec3(0.95, 0.62, 0.28) * (polvo(p, 9.0, t) * 0.30 + polvo(p + 3.0, 5.0, t * 0.7) * 0.14) * smoothstep(0.05, 0.5, p.y);
	c += (azar(FRAGCOORD.xy) - 0.5) * 0.006;  // Sin esto el degradado se ve a franjas.
	ALBEDO = max(c, 0.0);
}
