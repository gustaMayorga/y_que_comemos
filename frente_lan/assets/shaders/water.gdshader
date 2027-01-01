shader_type spatial;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.02, 0.05, 0.06);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; TANGENT = vec3(1.0, 0.0, 0.0); BINORMAL = vec3(0.0, 0.0, -1.0); }
void fragment() {
	vec3 a = texture(normal_tex, wp.xz * 0.05 + vec2(TIME * 0.012, TIME * 0.006)).xyz;
	vec3 b = texture(normal_tex, wp.zx * 0.017 - vec2(TIME * 0.006, TIME * 0.009)).xyz;
	ALBEDO = tint;
	ROUGHNESS = 0.07;
	SPECULAR = 0.6;
	NORMAL_MAP = (a + b) * 0.5;
	NORMAL_MAP_DEPTH = 0.9 * (1.0 - smoothstep(40.0, 350.0, length(VERTEX)) * 0.8);
}
