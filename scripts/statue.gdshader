shader_type spatial;
render_mode unshaded, cull_disabled;
global uniform float plaza_time;     // 광장이 멈추면 같이 멈추는 시계 (main.gd)
global uniform vec4 plaza_tint : source_color;     // 하늘의 빛깔 (park_props.set_light)
// 비둘기상: gold 0 화강암, 1 황금. 광장의 저폴리 물건처럼 면마다 한 색이다 (facet.gdshader와 같은 셈).
// 황금일 때는 햇빛을 되쏘는 면이 걸어갈 때마다 바뀌고, 반짝이는 띠가 훑고 지나간다.
uniform float gold : hint_range(0.,1.) = 0.;
uniform bool trim = false;           // 왕관과 메달. 돌일 때는 숨는다
varying vec3 at;

void vertex() {
	at = VERTEX;
	if (trim) { VERTEX *= step(.5,gold)*.999+.001; }
}

void fragment() {
	vec3 tone = pow(COLOR.rgb,vec3(1./2.2));
	vec3 sun = (VIEW_MATRIX*vec4(-.42,.80,.43,0.)).xyz;
	float lit = max(-.35,dot(NORMAL,sun));
	vec3 stone = tone*vec3(.83,.84,.835)*(.78+.32*lit);
	vec3 metal = trim ? tone*(.80+.30*lit) : mix(vec3(.70,.38,.05),vec3(1.,.80,.24),clamp(.30+.70*lit,0.,1.))*(.45+.62*tone.r);
	float metallic = trim ? step(.60,tone.r)*step(.50,tone.g) : 1.;      // 끈과 보석은 금이 아니다
	metal = mix(metal,vec3(1.,.96,.74),.75*metallic*smoothstep(.80,.98,dot(reflect(-VIEW,NORMAL),normalize(sun))));
	float sweep = fract(at.y*.55+at.x*.35-plaza_time*.22);
	metal += vec3(1.,.95,.7)*(step(abs(sweep-.5),.020)+step(abs(sweep-.555),.006))*.30;
	vec3 c = mix(stone,metal,gold);
	ALBEDO = (OUTPUT_IS_SRGB ? c : pow(clamp(c,vec3(0.),vec3(1.5)),vec3(2.2)))*plaza_tint.rgb;
}
