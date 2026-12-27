shader_type spatial;
render_mode cull_back, specular_disabled;
// Público en penumbra. Quien quedaría entre la cámara y la modelo no se dibuja.
uniform vec3 modelo = vec3(0.0);
varying float cuerpo;
varying float suerte;
varying float pelo;
void vertex() {
	pelo = smoothstep(-0.05, 0.02, -VERTEX.z + (VERTEX.y - 0.985) * 0.9) * step(0.84, VERTEX.y);
	vec3 aqui = MODEL_MATRIX[3].xyz;
	vec3 ojo = INV_VIEW_MATRIX[3].xyz;
	vec2 l = modelo.xz - ojo.xz;
	float t = clamp(dot(aqui.xz - ojo.xz, l) / max(dot(l, l), 0.01), 0.0, 1.0);
	if (distance(aqui.xz, ojo.xz + l * t) < 0.75) VERTEX = vec3(0.0);
	suerte = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	VERTEX.x += sin(TIME * (0.4 + suerte * 0.5) + suerte * 40.0) * 0.012 * max(VERTEX.y, 0.0);
	cuerpo = smoothstep(0.80, 0.84, VERTEX.y);
}
void fragment() {
	vec3 ropa = mix(vec3(0.050, 0.032, 0.080), vec3(0.085, 0.040, 0.070), suerte) + 0.035 * COLOR.rgb * COLOR.rgb;
	ALBEDO = mix(ropa, mix(vec3(0.16, 0.10, 0.09), vec3(0.030, 0.020, 0.022), pelo), cuerpo);
	ROUGHNESS = 0.9;
	EMISSION = vec3(0.24, 0.10, 0.15) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5) * 0.9 + ALBEDO * 0.10;
}
