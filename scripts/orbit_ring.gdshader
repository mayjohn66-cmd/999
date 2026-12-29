shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float phase;
uniform float fade;
uniform vec3 tint : source_color;

void fragment(){
	vec2 p = UV-.5;
	float r = length(p);
	float a = atan(p.y,p.x+.00001)/TAU + phase;
	float d = abs(r-.348);
	float aa = max(fwidth(r),.001);
	float ticks = smoothstep(.38,.48,abs(fract(a*24.)-.5));
	float bars = smoothstep(.17,.20,abs(fract(a*6.)-.5));
	float edge = 1.-smoothstep(.010,.012+aa,d);
	float marks = (1.-smoothstep(.008,.012+aa,abs(r-.39)))*ticks;
	float rail = (1.-smoothstep(.002,.004+aa,abs(r-.312)))*bars;
	ALBEDO = mix(tint,vec3(1.),.42*edge);
	ALPHA = clamp(edge+.75*exp(-d*34.)+.96*marks+.88*rail,0.,1.)*fade;
}
