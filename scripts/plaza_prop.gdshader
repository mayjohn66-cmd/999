shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform bool foliage = false;
uniform bool vehicle = false;
uniform bool tree = false;
uniform bool wood = false;
uniform bool bin = false;
varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	vec3 c = texture(paint,UV).rgb;
	if (!OUTPUT_IS_SRGB) { c = pow(c,vec3(1./2.2)); }
	if (foliage) {
		// Keep trunks and blossoms warm and match the leaves to the grass.
		float leaf = smoothstep(.01,.17,c.g-c.r);
		float light = dot(c,vec3(.27,.64,.09));
		c = mix(c,vec3(.105,.16,.09)+light*vec3(.72,.84,.40),leaf);
	}
	if (tree) {
		// Replace dark texture seams along the crown, retaining bark below it.
		float canopy = smoothstep(.50,.72,height);
		float shade = smoothstep(.43,.94,height);
		vec3 leaf = mix(vec3(.33,.49,.22),vec3(.529,.698,.318),shade);
		c = mix(c,leaf,canopy*(1.-smoothstep(.20,.58,c.g)));
		c = mix(c, c*vec3(.89,.96,1.02),canopy);
	}
	if (wood) {
		float slat = smoothstep(.07,.32,c.r-c.b);
		c = mix(c,c*vec3(.84,.89,1.05)+vec3(.01,.0,.065),slat);
	}
	if (bin) {
		float lid = smoothstep(.04,.29,c.b-c.r);
		vec3 body = mix(vec3(.57,.62,.60),vec3(.81,.83,.78),smoothstep(.48,1.,c.g));
		c = mix(body,vec3(.19,.37,.4)*(.52+.47*c.b),lid);
	}
	if (vehicle) {
		// Only the light bodywork receives the fleet colour.
		float coat = smoothstep(.5,.88,c.r);
		c *= mix(vec3(1.),pow(COLOR.rgb,vec3(1./2.2)),coat);
	}
	ALBEDO = (OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2)))*tint;
}
