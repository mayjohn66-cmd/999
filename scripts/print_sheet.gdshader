shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// 판에 붙인 그림 (입간판, 휘장, 덧댄 글자판)
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform float light = 1.;

void fragment() {
	vec4 t = texture(paint,UV);
	vec3 c = t.rgb*light;
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
	ALPHA_SCISSOR_THRESHOLD = .5;
	ALPHA = t.a;
}
