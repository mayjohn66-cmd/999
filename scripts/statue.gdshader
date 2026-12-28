shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;
global uniform float plaza_time;     // 광장이 멈추면 같이 멈추는 시계 (main.gd)
// 비둘기상: gold 0 화강암, 1 황금. 황금일 때는 반짝이는 띠가 훑고 지나간다.
uniform float gold : hint_range(0.,1.) = 0.;
uniform bool trim = false;           // 왕관과 메달. 돌일 때는 숨는다
varying vec3 at;

float hash(vec3 p) {
	return fract(sin(dot(p,vec3(12.98,78.23,37.72)))*43758.5453);
}

// 칸 사이를 부드럽게 이은 얼룩. 돌결이 네모나게 끊기지 않는다.
float cloud(vec3 p) {
	vec3 c = floor(p);
	vec3 f = fract(p);
	f = f*f*(3.-2.*f);
	vec2 k = vec2(0.,1.);
	return mix(mix(mix(hash(c),hash(c+k.yxx),f.x),mix(hash(c+k.xyx),hash(c+k.yyx),f.x),f.y),
		mix(mix(hash(c+k.xxy),hash(c+k.yxy),f.x),mix(hash(c+k.xyy),hash(c+k.yyy),f.x),f.y),f.z);
}

void vertex() {
	at = VERTEX;
	if (trim) { VERTEX *= step(.5,gold)*.999+.001; }
}

void fragment() {
	float up = clamp(dot(NORMAL,VIEW),0.,1.);
	vec3 tone = COLOR.rgb;
	float light = dot(tone,vec3(.33));
	float fleck = cloud(at*74.);
	vec3 stone = vec3(.66,.69,.72)*light*(.94+.10*cloud(at*7.)+.05*fleck-.13*smoothstep(.76,.88,fleck));
	vec3 ramp = mix(vec3(.62,.33,.05),vec3(1.,.72,.16),smoothstep(.05,.65,up));
	ramp = mix(ramp,vec3(1.,.93,.58),smoothstep(.72,.98,up));
	vec3 metal = trim ? tone*mix(.72,1.12,up) : ramp*(.45+.55*light);
	float sweep = fract((at.y*.55+at.x*.35-plaza_time*.22));
	metal += vec3(1.,.95,.7)*smoothstep(.03,0.,abs(sweep-.5))*.45;
	ALBEDO = mix(stone,metal*.86,gold)*(trim ? 1. : 1.14);
	EMISSION = metal*.10*gold;
	ROUGHNESS = .6;
}
