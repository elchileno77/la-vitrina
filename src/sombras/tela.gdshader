shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// UV: molde original de la prenda (costuras y pliegues). UV2: metros de tela, con la hebra a lo largo.
uniform sampler2D tela : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D trama : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D costura : filter_linear_mipmap_anisotropic;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool con_costura = false;
uniform bool con_relieve = false;
uniform float repeticion = 4.0;
uniform float rugosidad = 0.88;
uniform float metal = 0.0;
uniform float brillo_borde = 0.25;
uniform bool lentejuelas = false;
uniform vec3 tono_lentejuela : source_color = vec3(0.80, 0.09, 0.36);
uniform vec2 vuelo = vec2(0.0);  // Cuánto se corre cada pierna, para el ruedo de la falda y la capa.
uniform float holgura = 0.0;     // La capa sobre un vestido entero cae por fuera de la falda.

uniform float delante = 0.0;
// Capa: hombro, codo y punta de la mano de cada lado. La tela cae siempre por fuera de los brazos.
uniform bool abriga = false;
uniform vec3 brazos[6];
uniform float eje = 0.0;

float azar(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

vec3 abrigar(vec3 p) {
	int i = p.x > 0.0 == brazos[0].x > 0.0 ? 0 : 3;
	vec3 hombro = brazos[i]; vec3 codo = brazos[i + 1]; vec3 mano = brazos[i + 2];
	vec3 a = p.y > codo.y ? mix(codo, hombro, clamp((p.y - codo.y) / max(hombro.y - codo.y, 0.01), 0.0, 1.0)) : mix(mano, codo, clamp((p.y - mano.y) / max(codo.y - mano.y, 0.01), 0.0, 1.0));
	vec2 b = a.xz - vec2(0.0, eje); vec2 q = p.xz - vec2(0.0, eje);
	float lb = length(b); float lq = max(length(q), 0.001);
	// Contorno que envuelve el brazo: más holgado justo en su dirección y suave hacia los lados.
	float cerca = clamp(dot(b, q) / max(lb * lq, 0.001), 0.0, 1.0);
	float sigue = 1.0 - 0.45 * clamp((mano.y - p.y) / 0.45, 0.0, 1.0);  // Bajo la mano la tela vuelve a su caída.
	float quiere = (lb + 0.068) * mix(0.62, 1.0, smoothstep(0.35, 0.94, cerca));
	float falta = max(quiere - lq, 0.0) * smoothstep(0.20, 0.60, cerca) * sigue * (1.0 - smoothstep(hombro.y - 0.10, hombro.y + 0.01, p.y));
	p.xz += q / lq * falta;
	return p;
}

// Una capa de lentejuelas: discos planos en hileras trabadas, cada uno con su inclinación.
// Devuelve la inclinación (xy), el borde (z) y un azar propio (w).
vec4 escama(vec2 p) {
	for (int f = 1; f >= -1; f--) {
		float fila = floor(p.y) + float(f);
		float corre = mod(fila, 2.0) * 0.5;
		float col = floor(p.x - corre + 0.5);
		vec2 id = vec2(col, fila);
		vec2 d = vec2(p.x - corre - col, (p.y - fila - 0.5) * 0.72);
		float r = length(d);
		if (r < 0.60) return vec4((azar(id) - 0.5) * 0.62 + d.x * 0.30, (azar(id + 41.0) - 0.5) * 0.62 + d.y * 0.30 + 0.10, smoothstep(0.47, 0.60, r), azar(id + 7.0));
	}
	return vec4(0.0, 0.0, 1.0, 0.0);
}

// Estudio imaginario: paneles de luz arriba y a los lados sobre un fondo oscuro.
float estudio(vec3 r) {
	float l = 0.10 + 0.22 * smoothstep(-0.2, 0.9, r.y);
	l += 1.7 * smoothstep(0.93, 0.985, dot(r, vec3(0.41, 0.62, 0.67)));
	l += 1.1 * smoothstep(0.92, 0.985, dot(r, vec3(-0.66, 0.35, 0.66)));
	l += 0.9 * smoothstep(0.94, 0.99, dot(r, vec3(0.05, 0.10, 0.993)));
	l += 0.8 * smoothstep(0.90, 0.98, dot(r, vec3(0.90, -0.10, 0.42)));
	return l;
}

void vertex() {
	float cae = holgura * (1.0 - smoothstep(0.85, 1.32, VERTEX.y));
	VERTEX.z -= cae * (1.0 - smoothstep(-0.04, 0.08, VERTEX.z));
	VERTEX.x += cae * 0.6 * clamp(VERTEX.x / 0.12, -1.0, 1.0);
	if (abriga) VERTEX = abrigar(VERTEX);
	float w = clamp((0.95 - VERTEX.y) / 0.85, 0.0, 1.0);
	VERTEX.z += mix(vuelo.y, vuelo.x, smoothstep(-0.13, 0.13, VERTEX.x)) * w * 0.8;
	// La capa va por encima de lo que lleva justo detrás, solo en profundidad y por su lado de afuera.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	vec4 cerca = PROJECTION_MATRIX * vec4(v.xyz - normalize(v.xyz) * delante * smoothstep(0.0, 0.3, dot(normalize(MODELVIEW_NORMAL_MATRIX * NORMAL), -normalize(v.xyz))), 1.0);
	POSITION.z = cerca.z / cerca.w * POSITION.w;
}

vec3 inclinar(vec3 n, vec3 p, vec2 uv, vec3 m) {
	vec3 px = dFdx(p); vec3 py = dFdy(p); vec2 ux = dFdx(uv); vec2 uy = dFdy(uv);
	vec3 a = cross(py, n); vec3 b = cross(n, px);
	vec3 t = a * ux.x + b * uy.x; vec3 s = a * ux.y + b * uy.y;
	float k = inversesqrt(max(max(dot(t, t), dot(s, s)), 1e-12));
	return normalize(t * k * m.x + s * k * m.y + n * m.z);
}

void fragment() {
	vec2 u = UV2 * repeticion;
	vec3 c = texture(tela, u).rgb;
	if (con_costura) c *= mix(1.0, max(texture(costura, UV).r * 2.0, 0.72), 0.85);
	// Por fuera la sombra propia es suave; si no, mancha las telas claras.
	float sombra = FRONT_FACING ? mix(0.72, 1.0, smoothstep(0.3, 1.0, COLOR.r)) : COLOR.r;
	vec3 n = normalize(NORMAL);
	if (con_relieve) { vec3 r = texture(relieve, UV).xyz * 2.0 - 1.0; n = inclinar(n, VERTEX, UV, vec3(r.xy, max(r.z, 0.2))); }
	vec3 m = texture(trama, u).xyz * 2.0 - 1.0;
	vec3 liso = n;
	if (!lentejuelas) n = inclinar(n, VERTEX, u, vec3(m.xy, max(m.z, 0.2)));
	NORMAL = n;
	float borde = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = c * sombra * (1.0 + borde * brillo_borde) * (FRONT_FACING ? 1.0 : 0.45);
	ROUGHNESS = rugosidad;
	METALLIC = metal;
	SPECULAR = 0.35;
	if (lentejuelas) {
		// 5 mm cada una. De lejos no caben en un píxel: se juntan de a dos, de a cuatro… y el destello no titila.
		vec2 metros = UV2 * vec2(200.0, 278.0);
		float grano = max(length(dFdx(metros)), length(dFdy(metros)));
		float nivel = max(log2(grano * 2.6), 0.0);
		float k0 = floor(nivel);
		vec4 e0 = escama(metros / exp2(k0));
		vec4 e1 = escama(metros / exp2(k0 + 1.0) + 13.0);
		float pasa = smoothstep(0.25, 0.75, nivel - k0);
		vec3 v = normalize(VIEW);
		vec3 n0 = inclinar(liso, VERTEX, UV2, normalize(vec3(e0.xy, 1.0)));
		vec3 n1 = inclinar(liso, VERTEX, UV2, normalize(vec3(e1.xy, 1.0)));
		float luz = mix(estudio(reflect(-v, n0)), estudio(reflect(-v, n1)), pasa);
		float lejos = smoothstep(0.0, 1.4, nivel);
		float filo = e0.z * (1.0 - lejos);
		float suerte = mix(e0.w, e1.w, pasa);
		vec3 t = tono_lentejuela * mix(0.80, 1.20, suerte) * sombra * (FRONT_FACING ? 1.0 : 0.35);
		NORMAL = normalize(mix(n0, n1, pasa));
		ALBEDO = t * (1.0 - 0.60 * filo);
		METALLIC = 0.55;
		ROUGHNESS = 0.34;
		SPECULAR = 0.5;
		// El destello fuerte tira a blanco, como un espejito.
		EMISSION = (t * luz * 0.85 + mix(t, vec3(1.0, 0.90, 0.92), 0.65) * max(luz - 0.95, 0.0) * 0.75) * (1.0 - 0.75 * filo) * (FRONT_FACING ? 1.0 : 0.25);
	}
}
