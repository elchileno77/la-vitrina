shader_type spatial;
// Pasarela lustrada: refleja a la modelo con una segunda cámara puesta bajo el piso.
uniform vec3 color : source_color = vec3(0.5);
uniform sampler2D espejo : source_color, filter_linear, repeat_disable;
uniform float refleja = 0.0;
varying vec3 lugar;

float azar(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float ondula(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1, 0)), f.x), mix(azar(i + vec2(0, 1)), azar(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { lugar = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float roce = ondula(lugar.xz * 9.0) * 0.6 + ondula(lugar.xz * vec2(60.0, 14.0)) * 0.4;
	float arriba = smoothstep(0.6, 0.9, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = color * 0.62 * mix(0.90, 1.04, roce);
	ROUGHNESS = mix(0.24, 0.46, roce);
	SPECULAR = 0.45;
	float canto = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + (roce - 0.5) * vec2(0.004, 0.010);
	// El reflejo se difumina, como en un piso encerado.
	vec3 r = texture(espejo, uv).rgb * 0.4;
	for (int i = 0; i < 4; i++) {
		float a = float(i) * 1.5708 + 0.785;
		r += texture(espejo, uv + vec2(cos(a), sin(a) * 1.6) * 0.0038).rgb * 0.15;
	}
	EMISSION = r * refleja * arriba * mix(0.42, 1.0, canto);
}
