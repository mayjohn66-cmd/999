shader_type spatial;
render_mode specular_disabled, diffuse_burley;
// 쥐·고양이 도우미의 털 (v5.5). 원본 그림의 밝기를 세 가지 색으로 바꿔 칠해서,
// 같은 모델로도 종류마다 다른 동물이 된다. 눈·코·귀 안쪽처럼 분홍이거나 까만 곳은 그대로 둔다.
// Compatibility 렌더러는 색을 감마 값 그대로 다루므로 밝기 기준도 감마 값이다.
// CUSTOM0에는 뼈가 움직이기 전의 자리가 들어 있어 무늬가 몸에 붙어 다닌다.
const float PLAZA_LIGHT = .80;                // 햇빛을 바로 받는 등이 하얗게 날아가지 않게 (clay.gdshader와 같은 까닭)

uniform sampler2D art : source_color, filter_linear_mipmap;
uniform vec3 stripe : source_color = vec3(.3);
uniform vec3 base : source_color = vec3(.6);
uniform vec3 belly : source_color = vec3(1.);
uniform vec3 patch_a : source_color = vec3(.9,.5,.2);
uniform vec3 patch_b : source_color = vec3(.15);
uniform vec4 range = vec4(.58,.69,.74,.84);   // 줄무늬가 끝나는 밝기 2개, 배가 시작하는 밝기 2개
uniform float recolor : hint_range(0,1) = 1.;
uniform int mark = 0;                         // 0 없음 · 1 삼색 · 2 너구리 · 3 햄스터
varying vec3 rest;

void vertex() {
	rest = CUSTOM0.xyz;
}

float blob(vec3 p, vec3 at, vec3 size) {
	return 1.-smoothstep(.82,1.12,length((p-at)/size));
}

void fragment() {
	vec3 o = texture(art,UV).rgb;
	float l = dot(o,vec3(.2126,.7152,.0722));
	float pink = smoothstep(.255,.32,(o.r-o.g)/max(o.r,.01));
	float keep = max(pink,1.-smoothstep(.17,.28,l));
	vec3 c = mix(stripe,base,smoothstep(range.x,range.y,l));
	c = mix(c,belly,smoothstep(range.z,range.w,l));
	// 원본의 붓 자국을 조금 남긴다.
	c *= mix(1.,clamp(l/.67,.72,1.2),.35);
	if (mark == 1) {
		float w = .03*sin(rest.x*37.+rest.z*23.)+.02*sin(rest.y*41.);
		vec3 p = rest+vec3(w);
		float a = max(max(blob(p,vec3(-.16,.56,.12),vec3(.17,.17,.15)),blob(p,vec3(.10,.70,-.40),vec3(.13,.16,.12))),blob(p,vec3(.02,.92,.46),vec3(.16,.13,.16)));
		a = max(a,blob(p,vec3(.19,.36,.36),vec3(.12,.17,.14)));
		float b = max(max(blob(p,vec3(.15,.55,-.02),vec3(.15,.19,.13)),blob(p,vec3(-.21,.72,-.36),vec3(.11,.14,.11))),blob(p,vec3(-.05,.62,.40),vec3(.15,.13,.12)));
		vec3 coat = mix(belly,patch_a,a);
		c = mix(coat,patch_b,b*(1.-a*.4))*clamp(l/.70,.80,1.08);
	} else if (mark == 2) {
		// 너구리는 줄무늬 없이 등만 짙다
		c = mix(base,belly,smoothstep(range.z,range.w,l))*mix(1.,clamp(l/.67,.72,1.2),.45);
		c = mix(c,stripe,.62*smoothstep(.42,.70,rest.y+.05*sin(rest.z*31.+rest.x*17.))*(1.-smoothstep(.30,.42,-rest.z)));
		float legs = smoothstep(.27,.12,rest.y);
		float ring = smoothstep(-.12,.22,sin(length(rest-vec3(-.02,.50,.36))*25.));
		float tail = smoothstep(.36,.46,rest.z)*smoothstep(.50,.62,rest.y);
		c = mix(c,stripe,max(legs,tail*ring)*.92);
		float eye = max(blob(rest,vec3(-.175,.585,-.47),vec3(.085,.062,.13)),blob(rest,vec3(.035,.595,-.51),vec3(.085,.062,.13)));
		float brow = max(blob(rest,vec3(-.175,.672,-.45),vec3(.085,.035,.12)),blob(rest,vec3(.05,.682,-.49),vec3(.085,.035,.12)));
		c = mix(c,belly,brow);
		c = mix(c,patch_b,eye);
	} else if (mark == 3) {
		float cheek = max(blob(rest,vec3(-.25,.50,-.45),vec3(.13,.12,.16)),blob(rest,vec3(.16,.51,-.51),vec3(.13,.12,.16)));
		float under = smoothstep(.34,.20,rest.y+.10*abs(rest.x+.05)*sin(rest.z*9.));
		c = mix(c,belly,max(cheek,under));
		c = mix(c,patch_a,blob(rest,vec3(-.02,.80,.05),vec3(.075,.16,.62))*.75);
	}
	ALBEDO = mix(o,c,recolor*(1.-keep))*PLAZA_LIGHT;
	ROUGHNESS = 1.;
}
