shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform bool foliage = false;
uniform bool vehicle = false;

void fragment() {
	vec3 c = texture(paint,UV).rgb;
	if (!OUTPUT_IS_SRGB) { c = pow(c,vec3(1./2.2)); }
	if (foliage) {
		// Keep trunks and blossoms warm and match the leaves to the grass.
		float leaf = smoothstep(.01,.17,c.g-c.r);
		float light = dot(c,vec3(.27,.64,.09));
		c = mix(c,vec3(.105,.16,.09)+light*vec3(.72,.84,.40),leaf);
	}
	if (vehicle) {
		// Only the light bodywork receives the fleet colour.
		float coat = smoothstep(.5,.88,c.r);
		c *= mix(vec3(1.),pow(COLOR.rgb,vec3(1./2.2)),coat);
	}
	ALBEDO = (OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2)))*tint;
}
