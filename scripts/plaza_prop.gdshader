shader_type spatial;
render_mode unshaded, cull_disabled;
// 광장 소품에서 그림이 붙은 부품. 칠한 그대로 보이고, 하늘빛만 함께 받는다.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform bool vehicle = false;

void fragment() {
	vec3 c = texture(paint,UV).rgb;
	if (!OUTPUT_IS_SRGB) { c = pow(c,vec3(1./2.2)); }
	if (vehicle) {
		// Only the light bodywork receives the fleet colour.
		float coat = smoothstep(.5,.88,c.r);
		c *= mix(vec3(1.),pow(COLOR.rgb,vec3(1./2.2)),coat);
	}
	ALBEDO = (OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2)))*tint;
}
