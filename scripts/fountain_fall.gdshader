shader_type spatial;
render_mode unshaded, cull_disabled;
global uniform float plaza_time;     // 광장이 멈추면 같이 멈추는 시계 (main.gd)
// 떨어지는 물. COLOR.r은 0 접시에서 넘친 물(UV.x 둘레, UV.y 떨어진 만큼), 1 꼭대기의 물줄기(UV.x 너비, UV.y 나온 뒤 간 만큼).
uniform vec3 tint : source_color = vec3(1.0);

float dice(float n) { return fract(sin(n*127.1)*43758.5453); }

varying float jet_phase;
void vertex() {
	jet_phase = 0.;
	if (COLOR.r > .5) {
		float jet = floor(mod(atan(VERTEX.z,VERTEX.x)/TAU,1.)*8.);
		jet_phase = jet*.375;
		float u = UV.y;
		// 물이 이동하는 시간만큼 위상차를 주고 노즐과 착수점은 고정한다.
		float clock = plaza_time-u*.72;
		VERTEX.y += 4.*u*(1.-u)*(.065*sin(clock*2.3+jet_phase*TAU)+.022*sin(clock*4.1));
	}
}
void fragment() {
	vec3 c;
	if (COLOR.r < .5) {
		float lane = UV.x*46.;
		float id = floor(lane);
		float run = fract(UV.y*.9-plaza_time*(1.15+.5*dice(id))+dice(id+7.));
		float gap = abs(fract(lane)-.5);
		float thin = mix(.52,.20+.22*dice(id+3.),smoothstep(.12,.75,UV.y));
		float cut = .62+.3*dice(id+11.);            // 줄기는 띄엄띄엄 끊기고, 끊긴 끝은 물방울처럼 둥글다
		thin *= mix(1.,sqrt(clamp(min(run,cut-run)*11.,0.,1.)),step(.22,UV.y));
		if (gap > thin) { discard; }
		c = mix(vec3(.60,.86,.94),vec3(.95,.99,1.),(1.-smoothstep(.0,.35,gap/max(thin,.001)-.45))*step(.35,dice(id+5.)));
		c = mix(c,vec3(.98,1.,1.),1.-smoothstep(.05,.16,UV.y));
	} else {
		float run = fract(UV.y*3.2-plaza_time*2.6+jet_phase);
		float edge = abs(UV.x-.5)*2.;
		float body = 1.-.55*smoothstep(.45,1.,run)*smoothstep(.25,.9,UV.y);
		body *= mix(1.,sqrt(clamp(min(run,.80-run)*8.,0.,1.)),step(.66,UV.y));
		if (edge > body) { discard; }
		c = mix(vec3(.97,1.,1.),vec3(.64,.88,.95),smoothstep(.25,.85,edge)*.9);
	}
	ALBEDO = (OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2)))*tint;
}
