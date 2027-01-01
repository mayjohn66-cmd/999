shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// 시장님: 납품 그림을 그대로 보이고, 움직이는 눈동자와 눈꺼풀과 입만 그 위에 그린다.
// 얼굴의 자리는 UV2에 m로, 눈과 입의 구역은 점 색에 적혀 있다 (tools/rig_mayor.py).
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 gaze = vec2(0.);         // 눈동자가 쏠린 만큼 (m)
uniform float pupil = .0125;
uniform float lid = 0.;               // 0 뜬 눈, 1 감은 눈
uniform float mouth = 0.;             // 0 다문 입, 1 크게 벌린 입
uniform float wobble = 0.;            // 다문 입이 울먹이며 물결치는 정도
uniform float smile = 0.;             // 입꼬리가 0 처짐, 1 올라감
uniform float beat = 0.;
uniform float raise = 0.;             // 눈썹이 들린 정도
uniform mat4 to_head = mat4(1.);      // 몸의 자리를 머리 관절 기준의 처음 자리로 되돌린다

// 색은 모두 화면 값(sRGB)이다. 호환 렌더러는 그림도 그 값 그대로 읽는다
const vec3 LINE = vec3(.20,.075,.045);
const vec3 SKIN = vec3(.835,.565,.410);
const vec3 WHITE = vec3(.915,.905,.895);

varying vec4 zone;                    // 눈, 입 둘레, 눈썹, 눈썹과 눈알을 잇는 면
varying vec2 spot;                    // 지금 자세에서 얼굴의 어디인지 (m)

void vertex() {
	zone = COLOR;
	spot = (to_head*vec4(VERTEX,1.)).xy;
}

void fragment() {
	vec3 v = texture(art,UV).rgb;
	float soft = max(max(fwidth(UV2.x),fwidth(UV2.y))*.8,.0003);
	if (zone.a>.5) {
		// 눈썹이 들리면 눈알까지 잇는 면이 늘어난다. 눈 밖으로 나간 만큼은 눈꺼풀이다
		float out_of = length((spot-vec2(spot.x>0. ? .0795 : -.0795,1.4095))/vec2(.0545,.0455+.004*raise))-1.;
		float edge = soft/.045;
		vec3 eye = mix(WHITE,v,.25);
		vec3 lid_skin = SKIN*mix(1.,.70,zone.b*zone.b);
		vec3 drawn = mix(eye,lid_skin,smoothstep(-edge,edge,out_of));
		drawn = mix(drawn,LINE,1.-smoothstep(.020,.020+2.*edge,abs(out_of-.012)));
		v = mix(v,drawn,raise);
	}
	if (zone.r>.02 && UV2.y<2.) {
		vec2 home = spot.x>0. ? vec2(.0761,1.4098) : vec2(-.0779,1.4098);
		// 눈알은 빛깔이 없고 살은 빛깔이 있다
		float dim = min(v.r,min(v.g,v.b));
		float ball = smoothstep(.02,.10,zone.r)*(1.-smoothstep(.10,.18,max(v.r,max(v.g,v.b))-dim))*smoothstep(.30,.42,dim);
		float d = distance(spot,home+gaze);
		v = mix(v,vec3(.09,.10,.11),(1.-smoothstep(pupil-soft,pupil+soft,d))*ball);
		float x = (spot.x-home.x)/.052;
		float line = mix(1.462,1.380,lid)-(.5-lid)*.018*x*x;
		v = mix(v,SKIN,max(smoothstep(line-soft,line+soft,spot.y),smoothstep(.85,1.,lid))*ball);
		v = mix(v,LINE,(1.-smoothstep(.0012,.0012+2.*soft,abs(spot.y-line)))*ball*smoothstep(0.,.08,lid));
	}
	if (zone.g>.3 && UV2.y<2.) {
		float here = smoothstep(.3,.6,zone.g);
		float wide = mix(.0590,.0480,mouth);
		float t = UV2.x/wide;
		float arch = max(0.,1.-t*t);
		float upper = mix(1.2765,1.2870,smile)+mix(.0115,-.0105,smile)*arch+wobble*.0032*sin(UV2.x*200.+beat*24.);
		float lower = upper-mouth*.047*pow(arch,.55);
		float inside = smoothstep(-soft,soft,upper-UV2.y)*smoothstep(-soft,soft,UV2.y-lower)*step(abs(t),1.)*smoothstep(.0,.06,mouth);
		vec3 hole = mix(vec3(.36,.075,.075),vec3(.88,.40,.37),1.-smoothstep(.82,1.05,length((UV2-vec2(0.,1.2845-mouth*.050))/vec2(wide*.66,.0175))));
		hole = mix(hole,vec3(.97,.95,.90),smoothstep(-soft,soft,UV2.y-(upper-.0090))*smoothstep(.2,.45,mouth)*step(abs(t),.88));
		v = mix(v,hole,inside*here);
		float edge = min(abs(UV2.y-upper),mouth>.03 ? abs(UV2.y-lower) : 1.);
		float thick = .0010+.0009*arch;
		v = mix(v,LINE,(1.-smoothstep(thick,thick+2.*soft,edge))*(1.-smoothstep(1.,1.+soft/wide,abs(t)))*here);
	}
	v = clamp(v,0.,1.);
	ALBEDO = 1.08*(.56*v+.12*v*v*v*v);      // model_actor.gd와 같은 셈: 파일에서 보던 색이 광장에서도 그 색이다
}
