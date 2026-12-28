shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// 하늘을 덮은 비둘기 떼 (엔딩). 판 한 장에 높이가 다른 세 겹의 새를 그려, 모형으로 나는 새들의 뒤를 빽빽하게 채운다.
uniform float amount = 0.;                  // 0 아무도 없다 … 1 하늘이 다 찼다
uniform float clock = 0.;
uniform vec3 dusk : source_color = vec3(.23,.27,.38);
varying vec3 world;
varying vec3 center;

const vec3 COATS[8] = {vec3(.52,.57,.66),vec3(.27,.27,.31),vec3(.58,.41,.30),vec3(.32,.42,.57),vec3(.84,.80,.73),vec3(.88,.64,.24),vec3(.80,.67,.86),vec3(.92,.91,.89)};

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*.1031);
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	center = MODEL_MATRIX[3].xyz;
}

// 아래에서 올려다본 새까지의 거리. x 날개 쪽, y 나는 쪽(+). 몸 안이 음수
float bird(vec2 p, float flap) {
	float x = abs(p.x);
	float span = mix(.22,.48,flap);
	float u = x/span;
	float bent = max(0.,u-.40);                             // 손목에서 뒤로 꺾여 뾰족하게 끝난다
	float body = (length(vec2(p.x/.072,(p.y+.02)/.235))-1.)*.072;
	float head = length(p-vec2(0.,.225))-.054;
	float tail = max(x-(.030+.32*max(0.,-p.y-.20)),max(-p.y-.40,p.y+.15));
	float wing = max(x-span,max(p.y-(.115+.16*u-bent*(.35+.75*bent)),-.045+.02*u-bent*(.06+.39*bent)-p.y));
	return min(min(body,head),min(tail,wing));
}

// 한 겹: 구역마다 한 마리씩, 가운데를 중심으로 돌며 나는 새. rgb 색, a 가린 정도
vec4 layer(vec2 at, float size, float turn, float salt) {
	float a = -turn*clock;
	at = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*at;
	at /= size*(1.+1.5*pow(1.-amount,2.));                // 바깥에서 안쪽으로 몰려든다
	vec2 wide = fwidth(at);
	float soft = clamp(max(wide.x,wide.y)*.6,.004,.4);
	vec2 cell = floor(at-.5);
	vec4 best = vec4(0.);
	for (int k = 0; k < 4; k++) {
		vec2 id = cell+vec2(float(k&1),float(k>>1));
		float r = hash(id+salt);
		if (r > amount*1.1-.05) {
			continue;
		}
		float s = hash(id*1.7+salt+9.1);
		vec2 home = id+.5+.24*vec2(cos(r*88.),sin(s*77.));
		vec2 way = normalize(vec2(-home.y,home.x)+.35*length(home)*vec2(s-.5,r-.5));
		vec2 d = at-home;
		float far = bird(vec2(d.x*way.y-d.y*way.x,dot(d,way))/(.82+.3*s),.5+.5*sin(clock*(19.+5.*r)+s*40.));
		float on = 1.-smoothstep(-soft,soft,far);
		if (on > best.a) {
			vec3 coat = COATS[int(fract(r*37.7+s)*7.99)];
			best = vec4(coat*mix(.62,1.,smoothstep(-.015-soft,-.045-soft,far)),on);
		}
	}
	return best;
}

void fragment() {
	vec3 ray = world-CAMERA_POSITION_WORLD;
	vec2 slope = ray.xz/max(.05,ray.y);
	vec2 at = world.xz-center.xz;
	vec4 sum = vec4(0.);
	for (int k = 0; k < 3; k++) {
		float up = float(k);
		vec4 one = layer(at+slope*up*2.6,.95+.22*up,.34-.08*up,up*17.3);
		one.rgb = mix(one.rgb*.66,dusk,.30+.17*up);          // 높이 나는 겹일수록 그늘빛에 묻힌다
		sum.rgb += (1.-sum.a)*one.a*one.rgb;
		sum.a += (1.-sum.a)*one.a;
	}
	float rim = 1.-smoothstep(34.,58.,length(at));
	float haze = .34*amount*(1.-sum.a);                      // 그 너머에도 셀 수 없이 많다
	vec3 c = (sum.rgb+haze*dusk)/max(.001,sum.a+haze);
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
	ALPHA = (sum.a+haze)*rim*step(0.,ray.y);
}
