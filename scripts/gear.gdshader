shader_type spatial;
render_mode unshaded, cull_disabled;
// 손 도구와 자동 살포기: 칠해진 그림을 그대로 보이고, 면이 향한 쪽에 따라 살짝만 그늘을 준다.
// in_hand면 빛이 화면을 따라온다 (1인칭 손과 같은 빛). 아니면 광장의 해를 따른다.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform bool plain = false;         // 그림 대신 점에 적힌 색을 쓴다 (빵 드론)
uniform bool in_hand = false;
uniform float flash = 0.;            // 쏘는 순간 잠깐 밝아진다
uniform vec4 lamp = vec4(0.);        // 앞면(−Z)에서 불이 들어오는 자리: 가운데 x · y, 절반 크기 x · y
uniform float glow = 0.;             // 그 불의 밝기

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec3 c = plain ? COLOR.rgb : texture(paint,UV).rgb;
	if (!OUTPUT_IS_SRGB && !plain) { c = pow(c,vec3(1./2.2)); }
	vec3 sun = in_hand ? normalize(vec3(-.31,.72,.61)) : normalize((VIEW_MATRIX*vec4(.42,.80,.43,0.)).xyz);
	float soft = smoothstep(-.6,.8,dot(NORMAL,sun));
	c *= mix(.78,1.04,soft)+flash*.35;
	if (lamp.z>0. && spot.z<0.) {
		vec2 off = abs(spot.xy-lamp.xy)/lamp.zw;
		c += vec3(1.,.80,.40)*glow*(1.-smoothstep(.80,1.40,length(max(off-vec2(.35),vec2(0.)))+.35));
	}
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(clamp(c,vec3(0.),vec3(1.5)),vec3(2.2));
}
