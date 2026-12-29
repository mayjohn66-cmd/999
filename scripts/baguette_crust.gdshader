shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D skin : source_color, filter_linear_mipmap;
void fragment() {
	float a = TAU*(UV.y-.5);
	float shade = .92+.08*cos(a)+.095*sin(a);
	ALBEDO = texture(skin,UV).rgb*shade;
}
