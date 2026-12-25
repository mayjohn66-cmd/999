shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, world_vertex_coords;

uniform float floor_height = 0.171;
uniform float march = -1.0;
uniform bool flock = false; // the instance itself stands on the floor (any height)
varying float strength;

void vertex() {
	// One extra quad on the same instance. This uses the bird's transform,
	// including its scale, without a second set of CPU-side matrices.
	vec3 center = MODEL_MATRIX[3].xyz;
	float ground = flock ? center.y + .011 : floor_height;
	float height = flock ? INSTANCE_CUSTOM.w*2.2 : max(0.0,center.y - floor_height);
	float lift = max(0.0,march - .25*COLOR.a); // the same seed that lifts the bird
	strength = (1.0-smoothstep(.0,2.2,height))*(1.0-smoothstep(0.,.33,lift));
	vec2 local = VERTEX.xz-center.xz;
	VERTEX.xz = center.xz + local*(.70+.30*strength);
	VERTEX.y = ground;
}

void fragment(){
	float r = length(UV*2.-1.);
	float feather = (1.-smoothstep(.24,1.,r))*.27 + (1.-smoothstep(.04,.47,r))*.20;
	ALBEDO = OUTPUT_IS_SRGB ? vec3(.22,.14,.14) : vec3(.036,.014,.014);
	ALPHA = strength*feather;
}
