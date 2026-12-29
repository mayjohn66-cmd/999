shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float phase;
uniform float fade;
uniform float surge;
uniform vec3 tint : source_color;

void fragment(){
	vec2 p = UV-.5;
	float r = length(p);
	float a = atan(p.y,p.x+.00001)/TAU + phase;
	float d = abs(r-.348);
	float aa = max(fwidth(r),.001);
	float ticks = smoothstep(.38,.48,abs(fract(a*24.)-.5));
	float bars = smoothstep(.17,.20,abs(fract(a*6.)-.5));
	float edge = 1.-smoothstep(.012,.015+aa,d-.006*surge);
	float marks = (1.-smoothstep(.009,.015+aa,abs(r-.41)))*ticks;
	float blade = abs(fract(a*6.)-.5);
	float pointer = (1.-smoothstep(.02,.02+aa,abs(r-.395-.50*blade)))*(1.-smoothstep(.09,.115,blade));
	float rail = (1.-smoothstep(.002,.004+aa,abs(r-.312)))*bars;
	ALBEDO = mix(tint,vec3(1.),.24*edge+.61*pointer+.55*surge*edge);
	ALPHA = clamp(edge+(.68+surge*.36)*exp(-d*(37.-19.*surge))+marks+pointer+.88*rail,0.,1.)*fade;
}
