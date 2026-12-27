shader_type spatial;
render_mode cull_disabled;  // Si algo queda abierto se ve piel por dentro, nunca el otro lado.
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
uniform sampler2D rostro : filter_linear_mipmap;   // Lo pinta tools/rostro.py: cuánto aclara (0,5 = igual) y dónde manda.
uniform sampler2D afeites : filter_linear_mipmap;  // R delineado, G sombra, B rubor, A labios
uniform vec3 base_cara = vec3(0.5, 0.35, 0.25);
uniform sampler2D cejas : filter_linear_mipmap_anisotropic;    // Un modelo de ceja por canal.
uniform vec4 ceja = vec4(0.0);
uniform vec4 tinta_ceja : source_color = vec4(0.1, 0.06, 0.04, 1.0);
uniform float pecas = 0.0;
uniform float con_rostro = 1.0;
uniform vec4 cabello : source_color = vec4(0.05, 0.03, 0.02, 1.0);

uniform float tope = 9.0;    // Más arriba de esta altura va bajo la ropa: se adelgaza un poco en vez de borrarse.
uniform float atras = 0.0;
uniform float hunde = 0.0;   // Cuánto se adelgaza, en metros.
varying float altura;
uniform float parpadeo = 0.0;  // 1 = ojos cerrados. CUSTOM0 trae cuánto baja cada punto del párpado.
uniform vec4 giro = vec4(0.0, 0.0, 0.0, 1.0);  // Giro de la cabeza.
varying vec3 cielo;
varying float aceite;
varying float boca;

void vertex() {
	altura = VERTEX.y;
	VERTEX -= NORMAL * hunde * smoothstep(tope - 0.02, tope + 0.05, altura);
	cielo = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	if (parpadeo > 0.0) {
		vec3 d = CUSTOM0.xyz;
		d += 2.0 * cross(giro.xyz, cross(giro.xyz, d) + giro.w * d);
		VERTEX += d * parpadeo;
	}
	// Un paso atrás solo en profundidad: la falda siempre tapa lo que lleva debajo.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	vec4 lejos = PROJECTION_MATRIX * vec4(v.xyz + normalize(v.xyz) * atras * smoothstep(tope - 0.06, tope + 0.02, altura), 1.0);
	POSITION.z = lejos.z / lejos.w * POSITION.w;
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
	vec3 c = texture(piel, UV).rgb;
	// La cara lleva su propia pintura: tono parejo y rasgos dibujados. De la foto quedan solo las pecas.
	vec2 ur = (UV - vec2(0.745, 0.385)) / 0.24;
	bool en = ur.x > 0.0 && ur.x < 1.0 && ur.y > 0.0 && ur.y < 1.0;
	vec4 ro = en ? textureLod(rostro, ur, clamp(log2(max(length(dFdx(ur)), length(dFdy(ur))) * 1024.0) - 0.4, 0.0, 8.0)) : vec4(0.0);
	float w_cara = ro.a * con_rostro;
	vec3 lunar = clamp(c / max(textureLod(piel, UV, 3.5).rgb, vec3(0.004)), 0.4, 1.3);
	// Cuerpo entero con el mismo color base: de la foto queda el detalle, no su tono, que cambia de una parte a otra.
	vec3 lejos = textureLod(piel, UV, 5.0).rgb;
	vec3 foto = c;
	c = base_cara * mix(vec3(1.0), clamp(c / max(lejos, vec3(0.01)), 0.55, 1.35), 0.45) * mix(vec3(1.0), clamp(lejos / base_cara, 0.8, 1.2), 0.06);
	c = mix(c, foto * 0.22, smoothstep(1.7, 2.2, foto.r / max(foto.g, 0.01)));  // Por dentro de la boca: rojo y casi sin luz.
	c = mix(c, base_cara * ro.rgb * 2.0 * mix(vec3(1.0), lunar, pecas), w_cara);
	c *= claridad * tono;
	vec3 q0 = texture(maquillaje, UV).rgb * vec3(1.0, 1.0, 1.0 - w_cara);
	// La piel viva no es de un solo color: manchas suaves, sangre en las mejillas y poros.
	float m1 = ruido(UV * 46.0) - 0.5;
	float m2 = ruido(UV * 150.0 + 7.0) - 0.5;
	c *= vec3(1.0) + (vec3(0.07, 0.11, 0.11) * m1 + vec3(0.05, 0.07, 0.08) * m2) * mix(1.0, 0.45, w_cara);
	c *= mix(vec3(1.0), vec3(1.05, 0.86, 0.85), q0.b * 0.55);
	vec3 q = texture(maquillaje, UV).rgb;
	// R guarda la distancia al borde del labio (0,5 = borde): el contorno sale parejo de cerca y de lejos.
	q.r = smoothstep(0.47, 0.60, q.r);
	vec3 d = texture(detalle, UV).rgb;
	if (en) {
		vec4 af = textureLod(afeites, ur, clamp(log2(max(length(dFdx(ur)), length(dFdy(ur))) * 1024.0) - 0.4, 0.0, 8.0));
		q.r = mix(q.r, smoothstep(0.47, 0.54, af.a), w_cara); q.g = mix(q.g, af.g, w_cara); q.b = mix(q.b, af.b, w_cara); d.g = mix(d.g, af.r, w_cara);
	}
	float luz = dot(c, vec3(0.3, 0.59, 0.11));
	// El color se apoya en la luz de la piel para que se sigan viendo poros y pliegues.
	c = mix(c, labios.rgb * (0.42 + luz * 0.80), q.r * labios.a * 0.82);
	c = mix(c, sombra.rgb * (0.5 + luz), q.g * sombra.a * 0.42);
	c = mix(c, c * mix(vec3(1.0), rubor.rgb, 0.45) * 1.16, q.b * rubor.a * 0.30);
	vec2 uc = (vec2(1.0 - ur.y, ur.x) - vec2(0.14, 0.27)) / vec2(0.62, 0.14);
	if (en) c = mix(c, tinta_ceja.rgb * mix(0.8, 1.2, ro.g), dot(texture(cejas, uc), ceja) * w_cara * float(uc.x > 0.0 && uc.x < 1.0 && uc.y > 0.0 && uc.y < 1.0));
	c = mix(c, vec3(0.012, 0.008, 0.010), clamp(d.g * 1.2, 0.0, 1.0) * delineado);
	c = mix(c, unas.rgb, smoothstep(0.3, 0.6, d.r) * unas.a);
	c = mix(c, cabello.rgb * 0.8, d.b * cabello.a);
	// Junto al pelo: sombra suave y pelitos de la raíz, para que no parezca peluca.
	float raiz = COLOR.g * float(en);
	c *= mix(vec3(1.0), vec3(0.62, 0.48, 0.43), smoothstep(0.10, 0.85, raiz) * mix(0.18, 0.55, step(0.1, cabello.a)));
	float pelito = smoothstep(0.55, 0.85, ruido(vec2(ur.y * 420.0 + ruido(ur * 40.0) * 5.0, ur.x * 26.0)));
	c = mix(c, cabello.rgb * 0.7, float(en) * pelito * smoothstep(0.34, 0.80, raiz) * 0.46 * cabello.a);
	float s = COLOR.r;
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	// Microrrelieve a escala real. Se cruza consigo mismo en otro tamaño para que no se note que se repite.
	vec4 p1 = texture(poros, UV * 15.0);
	vec4 p2 = texture(poros, UV.yx * 9.3 + 0.37);
	float zona = mix(1.0, 0.65, q0.b);
	vec2 g = ((p1.rg - 0.5) + (p2.gr - 0.5) * 0.7) * mix(zona, 0.35, q.r) * mix(0.42, 0.85, w_cara);
	vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX); vec2 ux = dFdx(UV); vec2 uy = dFdy(UV);
	vec3 a = cross(py, n); vec3 b2 = cross(n, px);
	vec3 t = a * ux.x + b2 * uy.x; vec3 bt = a * ux.y + b2 * uy.y;
	n = normalize(n + (t * g.x + bt * g.y) * inversesqrt(max(max(dot(t, t), dot(bt, bt)), 1e-16)) * relieve);
	NORMAL = n;
	float hondo = mix(p1.b, p2.b, 0.4);
	// En el fondo del poro hay menos luz y más sangre.
	c *= mix(vec3(0.88, 0.80, 0.78), vec3(1.01), mix(hondo, 1.0, max(q.r * 0.6, 0.72)));
	aceite = clamp(mix(0.62, p1.a * 1.1 + p2.a * 0.4, 0.35), 0.0, 1.4) * mix(1.0, 0.55, q0.b);
	aceite *= mix(1.0, clamp(0.75 + (dot(textureLod(rostro, ur, 5.0).rgb, vec3(0.333)) - 0.47) * 7.0, 0.55, 1.7), w_cara);
	aceite *= mix(0.5, 1.0, smoothstep(0.02, 0.22, dot(c, vec3(0.3, 0.59, 0.11))));  // En piel oscura el mismo brillo se ve como mancha.
	boca = q.r;
	// En lo hundido la luz rebota en la propia piel y sale rojiza.
	ALBEDO = c * vec3(mix(0.62, 1.0, s), mix(0.46, 1.0, s), mix(0.42, 1.0, s));
	// El ambiente llega más de arriba que de abajo: sin esto la cara queda plana.
	AO = s * mix(0.42, 1.0, smoothstep(-0.9, 0.8, dot(n, normalize(cielo))));
	float b = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// Pelusa: en el borde la piel toma luz del ambiente y no se corta como plástico.
	EMISSION = c * vec3(0.10, 0.05, 0.04) * b + vec3(0.050, 0.042, 0.040) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * s;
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
	vec3 w = vec3(0.30, 0.18, 0.13);
	vec3 dif = clamp((vec3(nl) + w) / ((1.0 + w) * (1.0 + w)), 0.0, 1.0);
	DIFFUSE_LIGHT += dif * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float fr = 0.028 + 0.972 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
	float piel_b = (lobulo(nh, 0.56) * 0.85 + lobulo(nh, 0.34) * 0.42 * aceite) * max(aceite, 0.0);
	float labio_b = lobulo(nh, mix(0.62, 0.24, acabado)) * mix(0.6, 1.3, acabado);
	SPECULAR_LIGHT += mix(piel_b, labio_b, boca) * fr * 0.25 * clamp(nl, 0.0, 1.0) * 4.0 * ATTENUATION * LIGHT_COLOR / PI;
}
