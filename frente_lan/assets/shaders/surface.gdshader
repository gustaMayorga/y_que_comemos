shader_type spatial;
// Material fotográfico proyectado por cara en metros reales: una muestra por textura
// (el triplanar común usa tres), para que también corra en teléfonos modestos.
uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D macro_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tiles = 0.5; // repeticiones por metro
uniform float bump = 1.0;
uniform float metal = 0.0;
uniform float grime = 0.45;
varying vec3 wp;
varying float wall;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 a = abs(n);
	if (a.y > a.x && a.y > a.z) {
		UV = p.xz; TANGENT = vec3(1.0, 0.0, 0.0); BINORMAL = vec3(0.0, 0.0, -1.0); wall = 0.0;
	} else if (a.x > a.z) {
		UV = vec2(-p.z * sign(n.x), -p.y); TANGENT = vec3(0.0, 0.0, -sign(n.x)); BINORMAL = vec3(0.0, 1.0, 0.0); wall = 1.0;
	} else {
		UV = vec2(p.x * sign(n.z), -p.y); TANGENT = vec3(sign(n.z), 0.0, 0.0); BINORMAL = vec3(0.0, 1.0, 0.0); wall = 1.0;
	}
	UV *= tiles;
	wp = p;
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * tint;
	vec3 o = texture(orm_tex, UV).rgb;
	float m = texture(macro_tex, UV / tiles * 0.06).r;
	// suciedad que sube desde el piso y chorrea por las paredes
	float low = 1.0 - smoothstep(0.0, 0.5 + m * 1.3, wp.y);
	c *= mix(1.0, 0.62 + 0.55 * m, grime);
	c *= 1.0 - low * wall * grime * 0.75;
	ALBEDO = c;
	AO = o.r;
	ROUGHNESS = clamp(o.g + low * wall * 0.15, 0.0, 1.0);
	METALLIC = metal * o.g;
	SPECULAR = 0.4;
	NORMAL_MAP = texture(normal_tex, UV).xyz;
	NORMAL_MAP_DEPTH = bump;
}
