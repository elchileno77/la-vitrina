shader_type spatial;
render_mode diffuse_lambert_wrap;
uniform sampler2D piel : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D maquillaje;  // R labios, G sombra de ojos, B rubor
uniform sampler2D detalle;     // R uñas, G delineado, B cuero cabelludo
uniform vec4 labios : source_color = vec4(0.0);
uniform float acabado = 0.5;    // 0 mate, 1 brillo
uniform vec4 sombra : source_color = vec4(0.0);
uniform vec4 rubor : source_color = vec4(0.0);
uniform vec4 unas : source_color = vec4(0.0);
uniform float delineado = 0.0;
uniform float claridad = 1.0;
uniform vec4 cabello : source_color = vec4(0.05, 0.03, 0.02, 1.0);

instance uniform float tope = 9.0;  // Más arriba de esta altura no se dibuja.
varying float altura;

void vertex() {
	altura = VERTEX.y;
}

void fragment() {
	if (altura > tope) discard;
	vec3 c = texture(piel, UV).rgb * claridad;
	vec3 q = texture(maquillaje, UV).rgb;
	vec3 d = texture(detalle, UV).rgb;
	float luz = dot(c, vec3(0.3, 0.59, 0.11));
	// El color se apoya en la luz de la piel para que se sigan viendo poros y pliegues.
	c = mix(c, labios.rgb * (0.55 + luz * 1.1), smoothstep(0.15, 0.75, q.r) * labios.a);
	c = mix(c, sombra.rgb * (0.5 + luz), q.g * sombra.a);
	c = mix(c, c * rubor.rgb * 1.7, q.b * rubor.a);
	c = mix(c, vec3(0.012, 0.008, 0.010), clamp(d.g * 1.2, 0.0, 1.0) * delineado);
	c = mix(c, unas.rgb, smoothstep(0.3, 0.6, d.r) * unas.a);
	c = mix(c, cabello.rgb * 0.8, d.b * cabello.a);
	float s = COLOR.r;
	// La luz que atraviesa la piel tiñe de rojo las zonas en sombra.
	ALBEDO = c * vec3(mix(0.55, 1.0, s), mix(0.38, 1.0, s), mix(0.34, 1.0, s));
	float b = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * vec3(0.16, 0.06, 0.04) * b;
	ROUGHNESS = mix(mix(0.52, mix(0.75, 0.10, acabado), smoothstep(0.15, 0.75, q.r) * max(labios.a, acabado * 0.7)), 0.18, smoothstep(0.3, 0.6, d.r) * unas.a);
	SPECULAR = mix(0.42, mix(0.2, 0.75, acabado), smoothstep(0.15, 0.75, q.r));
}
