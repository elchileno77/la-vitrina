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
uniform vec3 tono = vec3(1.0);
uniform float terso = 0.0;  // Quita las manchas anchas de la foto de la cara y deja poros y pliegues finos.
uniform vec4 cabello : source_color = vec4(0.05, 0.03, 0.02, 1.0);

uniform float tope = 9.0;  // Más arriba de esta altura no se dibuja.
varying float altura;

void vertex() {
	altura = VERTEX.y;
}

void fragment() {
	if (altura > tope) discard;
	vec3 c = texture(piel, UV).rgb;
	if (terso > 0.0) {
		vec3 bajo = textureLod(piel, UV, 4.5).rgb;
		vec3 media = vec3(0.118, 0.046, 0.026);
		float zona = smoothstep(0.76, 0.80, UV.x) * (1.0 - smoothstep(0.93, 0.97, UV.x)) * smoothstep(0.36, 0.41, UV.y) * (1.0 - smoothstep(0.62, 0.67, UV.y));
		c *= mix(vec3(1.0), clamp(media / max(bajo, vec3(0.004)), 0.6, 1.7), zona * terso);
	}
	c *= claridad * tono;
	vec3 q = texture(maquillaje, UV).rgb;
	// R guarda la distancia al borde del labio (0,5 = borde): el contorno sale parejo de cerca y de lejos.
	q.r = smoothstep(0.47, 0.60, q.r);
	vec3 d = texture(detalle, UV).rgb;
	float luz = dot(c, vec3(0.3, 0.59, 0.11));
	// El color se apoya en la luz de la piel para que se sigan viendo poros y pliegues.
	c = mix(c, labios.rgb * (0.42 + luz * 0.80), q.r * labios.a * 0.82);
	c = mix(c, sombra.rgb * (0.5 + luz), q.g * sombra.a * 0.75);
	c = mix(c, c * mix(vec3(1.0), rubor.rgb, 0.55) * 1.22, q.b * rubor.a * 0.55);
	c = mix(c, vec3(0.012, 0.008, 0.010), clamp(d.g * 1.2, 0.0, 1.0) * delineado);
	c = mix(c, unas.rgb, smoothstep(0.3, 0.6, d.r) * unas.a);
	c = mix(c, cabello.rgb * 0.8, d.b * cabello.a);
	float s = COLOR.r;
	// La luz que atraviesa la piel tiñe de rojo las zonas en sombra.
	ALBEDO = c * vec3(mix(0.55, 1.0, s), mix(0.38, 1.0, s), mix(0.34, 1.0, s));
	float b = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * vec3(0.16, 0.06, 0.04) * b;
	ROUGHNESS = mix(mix(0.52, mix(0.75, 0.10, acabado), q.r * max(labios.a, acabado * 0.7)), 0.18, smoothstep(0.3, 0.6, d.r) * unas.a);
	SPECULAR = mix(0.42, mix(0.2, 0.75, acabado), q.r);
}
