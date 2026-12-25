shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform bool use_palette = false;
uniform bool paper = false;
uniform float height;
varying vec3 world_normal;
varying vec3 world;
varying float vertical;
void vertex(){
	world_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vertical = VERTEX.y/max(height,.001);
	if (use_palette && OUTPUT_IS_SRGB) COLOR.rgb = pow(COLOR.rgb,vec3(1./2.2));
}
void fragment(){
	vec3 tint = use_palette ? COLOR.rgb : texture(base,UV).rgb;
	vec3 n = normalize(world_normal);
	vec3 to_lamp = vec3(-1.04,1.57,77.21)-world;
	float warm = max(dot(n,normalize(to_lamp)),0.)/(.58+dot(to_lamp,to_lamp));
	float diffuse = max(0.,dot(n,normalize(vec3(-.4,.8,.45))));
	vec3 lit = vec3(.76,.74,.72) + .25*diffuse + vec3(.35,.23,.07)*warm;
	lit *= mix(.76,1.,smoothstep(0.,.24,vertical));
	if (paper) lit *= .87;
	ALBEDO = tint*lit;
}
