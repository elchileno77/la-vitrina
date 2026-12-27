shader_type spatial;
// La luz se calcula abajo, en light(): se cuela por la piel y brilla en dos capas.
uniform sampler2D piel : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D maquillaje;  // R labios, G sombra de ojos, B rubor
uniform sampler2D detalle;     // R uñas, G delineado, B cuero cabelludo
uniform vec4 labios : source_color = vec4(0.0);
uniform float acabado = 0.5;    // 0 mate, 1 brillo
uniform vec4 sombra : source_color = vec4(0.0);
uniform vec4 rubor : source_color = vec4(0.0);
uniform vec4 unas : source_color = vec4(0.0);
uniform float delineado = 0.0;
uniform sampler2D poros : filter_linear_mipmap_anisotropic, repeat_enable;  // R y G inclinación, B hondura, A brillo
uniform float claridad = 1.0;
uniform vec3 tono = vec3(1.0);
uniform float relieve = 0.46;
uniform float terso = 0.0;  // Quita las manchas anchas de la foto de la cara y deja poros y pliegues finos.
uniform vec4 cabello : source_color = vec4(0.05, 0.03, 0.02, 1.0);

uniform float tope = 9.0;  // Más arriba de esta altura no se dibuja.
varying float altura;
uniform float parpadeo = 0.0;  // 1 = ojos cerrados. CUSTOM0 trae cuánto baja cada punto del párpado.
uniform vec4 giro = vec4(0.0, 0.0, 0.0, 1.0);  // Giro de la cabeza.
varying vec3 cielo;
varying float aceite;
varying float boca;

void vertex() {
	altura = VERTEX.y;
	cielo = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	if (parpadeo > 0.0) {
		vec3 d = CUSTOM0.xyz;
		d += 2.0 * cross(giro.xyz, cross(giro.xyz, d) + giro.w * d);
		VERTEX += d * parpadeo;
	}
}

float azar(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1, 0)), f.x), mix(azar(i + vec2(0, 1)), azar(i + vec2(1, 1)), f.x), f.y);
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
	vec3 q0 = texture(maquillaje, UV).rgb;
	// La piel viva no es de un solo color: manchas suaves, sangre en las mejillas y poros.
	float m1 = ruido(UV * 46.0) - 0.5;
	float m2 = ruido(UV * 150.0 + 7.0) - 0.5;
	c *= vec3(1.0) + vec3(0.07, 0.11, 0.11) * m1 + vec3(0.05, 0.07, 0.08) * m2;
	c *= mix(vec3(1.0), vec3(1.05, 0.86, 0.85), q0.b * 0.55);
	vec3 q = texture(maquillaje, UV).rgb;
	// R guarda la distancia al borde del labio (0,5 = borde): el contorno sale parejo de cerca y de lejos.
	q.r = smoothstep(0.47, 0.60, q.r);
	vec3 d = texture(detalle, UV).rgb;
	float luz = dot(c, vec3(0.3, 0.59, 0.11));
	// El color se apoya en la luz de la piel para que se sigan viendo poros y pliegues.
	c = mix(c, labios.rgb * (0.42 + luz * 0.80), q.r * labios.a * 0.82);
	c = mix(c, sombra.rgb * (0.5 + luz), q.g * sombra.a * 0.75);
	c = mix(c, c * mix(vec3(1.0), rubor.rgb, 0.45) * 1.16, q.b * rubor.a * 0.38);
	c = mix(c, vec3(0.012, 0.008, 0.010), clamp(d.g * 1.2, 0.0, 1.0) * delineado);
	c = mix(c, unas.rgb, smoothstep(0.3, 0.6, d.r) * unas.a);
	c = mix(c, cabello.rgb * 0.8, d.b * cabello.a);
	float s = COLOR.r;
	vec3 n = normalize(NORMAL);
	// Microrrelieve a escala real. Se cruza consigo mismo en otro tamaño para que no se note que se repite.
	vec4 p1 = texture(poros, UV * 15.0);
	vec4 p2 = texture(poros, UV.yx * 9.3 + 0.37);
	float zona = mix(1.0, 0.65, q0.b);
	vec2 g = ((p1.rg - 0.5) + (p2.gr - 0.5) * 0.7) * mix(zona, 0.35, q.r);
	vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX); vec2 ux = dFdx(UV); vec2 uy = dFdy(UV);
	vec3 a = cross(py, n); vec3 b2 = cross(n, px);
	vec3 t = a * ux.x + b2 * uy.x; vec3 bt = a * ux.y + b2 * uy.y;
	n = normalize(n + (t * g.x + bt * g.y) * inversesqrt(max(max(dot(t, t), dot(bt, bt)), 1e-16)) * relieve);
	NORMAL = n;
	float hondo = mix(p1.b, p2.b, 0.4);
	// En el fondo del poro hay menos luz y más sangre.
	c *= mix(vec3(0.80, 0.70, 0.67), vec3(1.04), mix(hondo, 1.0, q.r * 0.6));
	aceite = clamp(p1.a * 1.3 + p2.a * 0.5 - 0.12 + 0.2 * m1, 0.0, 1.4) * mix(1.0, 0.55, q0.b);
	aceite *= mix(0.5, 1.0, smoothstep(0.02, 0.22, dot(c, vec3(0.3, 0.59, 0.11))));  // En piel oscura el mismo brillo se ve como mancha.
	boca = q.r;
	// En lo hundido la luz rebota en la propia piel y sale rojiza.
	ALBEDO = c * vec3(mix(0.62, 1.0, s), mix(0.46, 1.0, s), mix(0.42, 1.0, s));
	// El ambiente llega más de arriba que de abajo: sin esto la cara queda plana.
	AO = s * mix(0.42, 1.0, smoothstep(-0.9, 0.8, dot(n, normalize(cielo))));
	float b = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * vec3(0.10, 0.05, 0.04) * b;
	ROUGHNESS = mix(mix(0.52, mix(0.75, 0.10, acabado), q.r * max(labios.a, acabado * 0.7)), 0.18, smoothstep(0.3, 0.6, d.r) * unas.a);
	SPECULAR = mix(0.42, mix(0.2, 0.75, acabado), q.r);
}

float lobulo(float nh, float r) {
	float a = r * r; a *= a;
	float d = nh * nh * (a - 1.0) + 1.0;
	return a / (3.14159 * d * d);
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	// La luz da la vuelta en el borde de la sombra, y el rojo llega más lejos.
	vec3 w = vec3(0.34, 0.15, 0.09);
	vec3 dif = clamp((vec3(nl) + w) / ((1.0 + w) * (1.0 + w)), 0.0, 1.0);
	DIFFUSE_LIGHT += dif * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float fr = 0.028 + 0.972 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
	float piel_b = (lobulo(nh, 0.58) * 0.75 + lobulo(nh, 0.36) * 0.25 * aceite) * max(aceite, 0.0);
	float labio_b = lobulo(nh, mix(0.62, 0.24, acabado)) * mix(0.6, 1.3, acabado);
	SPECULAR_LIGHT += mix(piel_b, labio_b, boca) * fr * 0.25 * clamp(nl, 0.0, 1.0) * 4.0 * ATTENUATION * LIGHT_COLOR / PI;
}
