shader_type spatial;
// Suelo: dos escalas giradas mezcladas por ruido para que no se note la repetición, y charcos.
uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D macro_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tiles = 0.4;
uniform float bump = 1.0;
uniform float puddles = 0.0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 a = wp.xz * tiles;
	vec2 b = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * wp.xz * tiles * 0.31;
	float m = texture(macro_tex, wp.xz * 0.019).r;
	float m2 = texture(macro_tex, wp.zx * 0.0047 + 0.3).r;
	float k = smoothstep(0.35, 0.65, m) * 0.55 + 0.2;
	vec3 c = mix(texture(albedo_tex, a).rgb, texture(albedo_tex, b).rgb, k) * tint;
	c *= 0.72 + 0.55 * m2;
	float w = smoothstep(1.0 - puddles, 1.0 - puddles + 0.07, m * 0.65 + m2 * 0.35);
	vec3 o = texture(orm_tex, a).rgb;
	ALBEDO = c * mix(1.0, 0.42, w);
	AO = o.r;
	ROUGHNESS = mix(o.g, 0.09, w);
	SPECULAR = mix(0.4, 0.18, w);
	NORMAL_MAP = mix(texture(normal_tex, a).xyz, vec3(0.5, 0.5, 1.0), w);
	NORMAL_MAP_DEPTH = bump * (1.0 - smoothstep(30.0, 140.0, length(VERTEX)) * 0.7);
}
