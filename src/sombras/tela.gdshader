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
uniform float chispa = 0.0;
uniform vec2 vuelo = vec2(0.0);  // Cuánto se corre cada pierna, para el ruedo de la falda y la capa.
uniform float holgura = 0.0;     // La capa sobre un vestido entero cae por fuera de la falda.

uniform float delante = 0.0;

void vertex() {
	float cae = holgura * (1.0 - smoothstep(0.85, 1.32, VERTEX.y));
	VERTEX.z -= cae * (1.0 - smoothstep(-0.04, 0.08, VERTEX.z));
	VERTEX.x += cae * 0.6 * clamp(VERTEX.x / 0.12, -1.0, 1.0);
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
	n = inclinar(n, VERTEX, u, vec3(m.xy, max(m.z, 0.2)));
	NORMAL = n;
	float borde = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = c * sombra * (1.0 + borde * brillo_borde) * (FRONT_FACING ? 1.0 : 0.45);
	ROUGHNESS = rugosidad;
	METALLIC = metal;
	SPECULAR = 0.35;
	float g = fract(sin(dot(floor(u * 32.0), vec2(12.9898, 78.233))) * 43758.5453 + dot(VIEW, n) * 3.0);
	EMISSION = c * chispa * smoothstep(0.93, 1.0, g);
}
