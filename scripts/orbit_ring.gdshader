shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float phase;
uniform float wave;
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
	float edge = 1.-smoothstep(.013,.018+aa,d-.009*surge);
	float marks = (1.-smoothstep(.009,.015+aa,abs(r-.41)))*ticks;
	float blade = abs(fract(a*6.)-.5);
	float pointer = (1.-smoothstep(.02,.02+aa,abs(r-.395-.50*blade)))*(1.-smoothstep(.09,.115,blade));
	float rail = (1.-smoothstep(.002,.004+aa,abs(r-.312)))*bars;
	// 통전하는 순간에는 분할된 레일을 따라 빛이 돌고, 잠기면 얇은 코어만 남는다.
	float spark = pow(.5+.5*cos(a*3.*TAU),5.)*surge;
	float halo = exp(-d*(32.-15.*surge))*(.75+.30*surge+.55*spark);
	float core = exp(-d*78.);
	vec3 color = mix(tint,vec3(1.),min(1.,.48*core+.61*pointer+.45*surge*edge+.50*spark));
	float opacity = clamp(edge+halo+marks+pointer+.88*rail,0.,1.);
	// 눈금은 점화 순간에 걷힌다. 밝은 압력선 뒤로 속이 빈 엷은 증기 띠가 따라간다.
	if(wave>0.){
		float flash = smoothstep(0.,.085,wave);
		// 충격파의 선두는 둥글게 유지하고, 안쪽의 얇은 응결운만 흐트러뜨린다.
		float theta = TAU*a;
		float curl = sin(17.*theta+wave*7.)+.60*sin(31.*theta-wave*14.);
		float wisp = sin(9.*theta+curl+wave*8.)+.42*sin(53.*theta-wave*19.);
		float sheen = .64+.30*cos(4.*theta+wave*6.)+.11*wisp;
		float h = mix(.016,.0019,sqrt(wave))*(.77+.36*sheen);
		float front = 1.-smoothstep(0.,h+aa,d);
		float behind = .348-r;
		float eddy = behind-.005*curl-.003*wisp;
		float fog = exp(-abs(eddy-.019)*(45.+34.*wave));
		float lip = exp(-abs(eddy-.039-.004*curl)*235.);
		float haze = exp(-d*61.);
		float ripple = .5+.5*cos(eddy*333.+theta*6.+wisp*2.);
		float shock = front*(.56+.36*sheen)+.45*haze;
		shock += sheen*(fog*(.34+.27*ripple)+.32*lip)*smoothstep(.0,.018,behind);
		vec3 vapor = mix(tint,vec3(.78,.94,1.),.24);
		vec3 pressure = mix(vapor,vec3(1.),front*.83+.16*haze);
		color = mix(color,pressure,flash);
		opacity = mix(opacity,min(1.,shock),flash);
	}
	ALBEDO = color;
	ALPHA = opacity*fade;
}
