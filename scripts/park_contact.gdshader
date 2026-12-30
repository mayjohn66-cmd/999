shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform vec2 span;
uniform vec2 feet;
varying float height;
void vertex() {
	height = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 xy = (UV-.5)*span;
	vec2 p = abs(xy);
	float base = 1.0-smoothstep(.05,1.0,length((UV-.5)*2.0));
	float contact = .27*base;
	if (feet.x>0.) {
		bool car = feet.y>.5;
		vec2 radius = car ? vec2(.23,.32) : vec2(.18,.16);
		vec2 d = (p-feet)/radius;
		contact = (car ? .38 : .23)*base + .42*(1.-smoothstep(.05,1.,dot(d,d)));
	} else {
		contact += .20*base*base;
	}
	ALBEDO = vec3(.052,.046,.045);
	ALPHA = contact * (1. - .72 * smoothstep(0., .44, height));
}
