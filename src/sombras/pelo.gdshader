shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
uniform sampler2D hebras : filter_linear_mipmap_anisotropic;
uniform vec4 color : source_color = vec4(0.2, 0.1, 0.05, 1.0);
uniform vec4 color2 : source_color = vec4(0.6, 0.4, 0.2, 1.0);
uniform int mechas = 0;        // 0 sin mechas, 1 balayage, 2 rayitos, 3 mechón frontal
uniform float largo = 0.4;     // Desde la coronilla hasta la punta, en metros.
uniform float corte = 9.0;     // Alto desde el que se esconde, medido desde la coronilla.
uniform float caida = 0.0;     // Inclinación del corte hacia la nuca.
uniform vec2 vaiven = vec2(0.0);  // Cuánto se corren las puntas al caminar: de lado y hacia atrás, en metros.
uniform float rizo = 0.0;       // Afro: 0 peinado común; de 0 a 1, cuán afuera está esta capa de rulos.
uniform bool capas = false;     // Corte en capas: mechones escalonados, más cortos junto a la cara.
uniform bool suelto = false;   // Segunda capa: pelos sueltos apenas separados del peinado.

varying vec3 hilo;    // Hacia dónde corre la hebra, en la vista.
varying float corre;  // Cada mechón brilla un poco más arriba o más abajo.
varying vec3 matiz;
varying float hebra_luz;  // El brillo prende hebras, no parches.

float azar(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float ondula(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1, 0)), f.x), mix(azar(i + vec2(0, 1)), azar(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	// La línea del pelo baja un poco sobre la frente, que venía muy despejada.
	float atras = 1.0 - UV2.y;
	float frente = (1.0 - smoothstep(-0.06, -0.01, atras)) * (1.0 - smoothstep(-0.05, -0.015, UV2.x)) * smoothstep(-0.17, -0.11, UV2.x);
	VERTEX.y -= 0.007 * frente;
	VERTEX += NORMAL * 0.0035 * frente;
	float cuelga = smoothstep(0.22, 0.75, -UV2.x);
	VERTEX.xz += vaiven * cuelga * (0.75 + 0.5 * ondula(UV * 6.0));
	// En la frente y las patillas el afro nace pegado a la piel y recién después toma volumen.
	float nace = smoothstep(0.0, 0.055, atras + 0.045) ;
	if (rizo > 0.0) VERTEX += NORMAL * (rizo * mix(0.005, 0.024, nace) - 0.004);
	else if (suelto) VERTEX += NORMAL * (0.0010 + 0.0030 * ondula(UV * 23.0));
}

// Rulos: anillos chicos repartidos sin orden; devuelve cuán cerca está la hebra.
float rulos(vec2 p, float giro) {
	float cerca = 0.0;
	vec2 i = floor(p);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = i + vec2(float(x), float(y));
		vec2 centro = c + 0.5 + 0.38 * vec2(azar(c) - 0.5, azar(c + 17.0) - 0.5) * 2.0;
		vec2 d = p - centro;
		float radio = mix(0.34, 0.58, azar(c + 5.0));
		float hueco = 0.5 + 0.5 * sin(atan(d.y, d.x) + azar(c + 9.0) * 6.28 + giro);
		cerca = max(cerca, (1.0 - smoothstep(0.05, 0.17, abs(length(d) - radio))) * mix(0.55, 1.0, hueco));
	}
	return cerca;
}

void fragment() {
	if (rizo > 0.0) {
		float r1 = rulos(UV * 62.0, rizo * 5.0);
		float r2 = rulos(UV * 97.0 + 31.0, -rizo * 4.0);
		float r = max(r1, r2 * 0.85);
		float bulto = ondula(UV * 21.0);
		ALPHA = rizo < 0.05 ? 1.0 : r * smoothstep(rizo - 0.35, rizo + 0.10, bulto * 0.9 + 0.35);
		ALPHA_SCISSOR_THRESHOLD = 0.42;
		ALPHA_ANTIALIASING_EDGE = 0.3;
		ALPHA_TEXTURE_COORDINATE = UV * 1024.0;
		vec3 base = max(color.rgb, vec3(0.022, 0.017, 0.014));
		if (mechas > 0) base = mix(base, color2.rgb, smoothstep(0.45, 1.0, rizo) * 0.55);
		ALBEDO = base * mix(0.24, 0.92, rizo) * mix(0.50, 1.20, r) * mix(0.85, 1.1, bulto);
		matiz = base; hilo = normalize(cross(NORMAL, vec3(0.3, 1.0, 0.2))); corre = r - 0.5; hebra_luz = r * rizo * 0.30;
		ROUGHNESS = 0.8; SPECULAR = 0.1;
	} else {
	vec4 h = texture(hebras, UV);
	float atras = 1.0 - UV2.y;  // glTF da vuelta la V: así vuelve a ser metros hacia la nuca.
	if (UV2.x > corte + caida * atras - (suelto ? 0.012 : 0.0)) discard;
	// Los paquetes viejos traen solo gris: hebra vertical y sin detalle.
	bool gris = abs(h.r - h.g) + abs(h.r - h.b) < 0.008;
	float detalle = gris ? 0.5 : h.g;
	float ang = gris ? 0.0 : (h.b - 0.5) * PI;
	vec2 cruza = vec2(cos(ang), sin(ang));   // En el molde: a través de la hebra.
	vec2 sigue = vec2(-cruza.y, cruza.x);    // Y a lo largo.
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX); vec2 ux = dFdx(UV); vec2 uy = dFdy(UV);
	vec3 a1 = cross(py, n); vec3 b1 = cross(n, px);
	vec3 t = a1 * ux.x + b1 * uy.x;
	vec3 bt = a1 * ux.y + b1 * uy.y;
	float inv = inversesqrt(max(max(dot(t, t), dot(bt, bt)), 1e-16));
	vec3 lado = (t * cruza.x + bt * cruza.y) * inv;
	hilo = t * sigue.x + bt * sigue.y;
	hilo *= inversesqrt(max(dot(hilo, hilo), 1e-16));
	// Relieve de cada hebra y mechones más anchos.
	vec2 paso = cruza * 1.4 / vec2(textureSize(hebras, 0));
	float rel = gris ? 0.0 : texture(hebras, UV + paso).g - texture(hebras, UV - paso).g;
	// Los mechones salen de la foto: tono de cerca contra tono de lejos.
	float mechon = clamp((textureLod(hebras, UV, 3.0).r - textureLod(hebras, UV, 6.0).r) * 2.2, -0.5, 0.5);
	n = normalize(n - lado * rel * 1.00 + lado * mechon * 0.40);
	NORMAL = n;
	corre = mechon * 0.16 + (detalle - 0.5) * 0.46;
	hebra_luz = gris ? 0.6 : smoothstep(0.30, 0.78, detalle) * mix(0.55, 1.25, clamp(0.5 + mechon * 1.6, 0.0, 1.0)) * mix(0.35, 1.0, COLOR.r);
	float hebra = 0.5 + 0.5 * sin(UV.x * 97.0 + sin(UV.x * 41.0) * 3.0);
	float bajo = clamp(-UV2.x / max(largo, 0.05), 0.0, 1.0);
	float m = 0.0;
	if (mechas == 1) m = smoothstep(0.38, 0.92, bajo + (hebra - 0.5) * 0.30);
	else if (mechas == 2) m = smoothstep(0.62, 0.80, hebra) * smoothstep(0.02, 0.18, bajo) * 0.85;
	else if (mechas == 3) m = (1.0 - smoothstep(-0.055, -0.030, atras)) * smoothstep(0.02, 0.10, -UV2.x);
	vec3 tinte = mix(color.rgb, color2.rgb, m);
	// La raíz es más oscura, la punta más clara y cada mechón tiene su propio tono.
	tinte *= mix(0.62, 1.16, smoothstep(0.0, 0.60, bajo)) * (1.0 + mechon * 0.62);
	tinte = max(tinte, vec3(0.020, 0.016, 0.014));  // Ni el pelo más negro es un hoyo.
	vec3 c = tinte * 1.12 * mix(0.35, mix(1.8, 1.02, smoothstep(0.05, 0.55, dot(tinte, vec3(0.3, 0.59, 0.11)))), h.r);
	// En el pelo claro la luz atraviesa la hebra: menos contraste, sin rayas oscuras.
	float claro = smoothstep(0.10, 0.45, dot(tinte, vec3(0.3, 0.59, 0.11)));
	c = mix(c, tinte * mix(0.72, 1.12, h.r), claro * 0.55);
	c *= mix(mix(0.58, 0.78, claro), mix(1.46, 1.20, claro), detalle);
	// Entre mechón y mechón se ve el fondo.
	c *= mix(0.76, 1.0, smoothstep(-0.28, 0.02, mechon));
	ALBEDO = c * mix(0.42, 1.0, COLOR.r);
	matiz = tinte;
	AO = COLOR.r;
	ROUGHNESS = 0.6;
	SPECULAR = 0.2;
	float corta = h.a;
	if (capas) {
		float mecha = ondula(vec2(UV.x * 46.0, 3.0)) * 0.7 + ondula(vec2(UV.x * 19.0, 8.0)) * 0.3;
		float hasta = mix(0.235, 0.47, smoothstep(-0.03, 0.13, atras)) + (mecha - 0.5) * 0.17;
		corta -= smoothstep(hasta - 0.055, hasta, -UV2.x) * mix(0.45, 1.3, ondula(vec2(UV.x * 210.0, 1.0)));
		if (-UV2.x > hasta + 0.004) corta = 0.0;
	}
	if (suelto) {
		// Solo quedan unas pocas hebras, cortadas a distinto largo.
		corta *= smoothstep(0.66, 0.76, detalle) * step(0.42, ondula(UV * 17.0));
		// De lejos un pelo suelto se vuelve una fila de puntos: ahí no se dibuja.
		vec2 grano = fwidth(UV) * vec2(textureSize(hebras, 0));
		corta *= 1.0 - smoothstep(1.3, 2.0, max(grano.x, grano.y));
	} else {
		// La punta no termina en línea recta.
		corta -= smoothstep(0.80, 1.0, bajo) * 0.55 * ondula(vec2(UV.x * 160.0, 1.0));
	}
	ALPHA = corta;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(hebras, 0));
	}
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += clamp((nl + 0.30) / 1.69, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	// Brillo a lo largo de la hebra: uno blanco y fino, otro ancho del color del pelo.
	vec3 h = normalize(LIGHT + VIEW);
	float s1 = dot(normalize(hilo + NORMAL * (corre + 0.06)), h);
	float s2 = dot(normalize(hilo + NORMAL * (corre - 0.14)), h);
	float b1 = pow(max(1.0 - s1 * s1, 0.0), 70.0);
	float b2 = pow(max(1.0 - s2 * s2, 0.0), 18.0);
	SPECULAR_LIGHT += (mix(vec3(0.05), matiz * 0.5 + 0.03, 0.55) * b1 * 2.1 + (matiz * 0.55 + 0.008) * b2) * hebra_luz * clamp(nl * 1.6 + 0.2, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
}
