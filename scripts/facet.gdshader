shader_type spatial;
render_mode unshaded, cull_disabled;
// 움직이는 저폴리 물건(자동 살포기)의 단색. 광장 소품은 불러올 때 그늘을 점 색에 구워 두지만 이것들은 돌고 휘두르므로,
// 면이 보는 쪽에 따라 같은 셈(scripts/low_poly.gd)으로 그때그때 그늘을 준다. 점 색의 a가 0이면 그늘을 받지 않는다.
global uniform vec4 plaza_tint : source_color;     // 하늘의 빛깔 (park_props.set_light)
uniform bool indoors = false;        // 폰의 상품 사진처럼 하늘빛을 받지 않는 자리
uniform vec4 lamp = vec4(0.);        // 앞면(−Z)에서 불이 들어오는 자리: 가운데 x · y, 절반 크기 x · y
uniform float glow = 0.;             // 그 불의 밝기

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec3 c = pow(COLOR.rgb,vec3(1./2.2));
	vec3 sun = (VIEW_MATRIX*vec4(-.42,.80,.43,0.)).xyz;
	c *= mix(1.,.80+.30*max(-.35,dot(NORMAL,sun)),COLOR.a);
	if (lamp.z>0. && spot.z<0.) {
		vec2 off = abs(spot.xy-lamp.xy)/lamp.zw;
		c += vec3(1.,.80,.40)*glow*(1.-smoothstep(.80,1.40,length(max(off-vec2(.35),vec2(0.)))+.35));
	}
	ALBEDO = (OUTPUT_IS_SRGB ? c : pow(clamp(c,vec3(0.),vec3(1.5)),vec3(2.2)))*(indoors ? vec3(1.) : plaza_tint.rgb);
}
