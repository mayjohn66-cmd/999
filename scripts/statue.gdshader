shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;
// 비둘기상: gold 0 화강암, 1 황금. 황금일 때는 반짝이는 띠가 훑고 지나간다.
uniform float gold : hint_range(0.,1.) = 0.;
uniform bool trim = false;           // 왕관과 메달. 돌일 때는 숨는다
varying vec3 at;

float grain(vec3 p) {
	return fract(sin(dot(floor(p*46.),vec3(12.98,78.23,37.72)))*43758.5453);
}

void vertex() {
	at = VERTEX;
	if (trim) { VERTEX *= step(.5,gold)*.999+.001; }
}

void fragment() {
	float up = clamp(dot(NORMAL,VIEW),0.,1.);
	vec3 tone = COLOR.rgb;
	float light = dot(tone,vec3(.33));
	vec3 stone = vec3(.66,.69,.72)*light*(.93+.12*grain(at));
	vec3 ramp = mix(vec3(.62,.33,.05),vec3(1.,.72,.16),smoothstep(.05,.65,up));
	ramp = mix(ramp,vec3(1.,.93,.58),smoothstep(.72,.98,up));
	vec3 metal = trim ? tone*mix(.72,1.12,up) : ramp*(.45+.55*light);
	float sweep = fract((at.y*.55+at.x*.35-TIME*.22));
	metal += vec3(1.,.95,.7)*smoothstep(.03,0.,abs(sweep-.5))*.45;
	ALBEDO = mix(stone,metal*.80,gold)*(trim ? .80 : .88);
	EMISSION = metal*.10*gold;
	ROUGHNESS = .6;
}
