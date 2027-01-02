shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 궤도 바게트의 황금 과녁. 떨어질 때가 가까울수록 밝은 고리가 가운데로 조여든다(close).
// 바게트가 꽂히고 나면(burst) 과녁은 사라지고 바닥이 갈라진 자국만 단면 바깥에 남는다.
global uniform float plaza_time;
uniform float open = 1.;
uniform float close = 0.;
uniform float power = 1.;
uniform float burst = 0.;
uniform bool relay = false;
uniform float warning = 0.;
uniform vec3 gold : source_color = vec3(1., .72, .05);
uniform vec3 deep : source_color = vec3(.80, .36, .02);
uniform vec3 light : source_color = vec3(1., .97, .78);
uniform vec3 dirt : source_color = vec3(.36, .24, .15);

float band(float r, float at, float w, float px) {
	return smoothstep(at - w - px, at - w, r) * (1. - smoothstep(at + w, at + w + px, r));
}

float dash(float a, float n, float fill, float turn) {
	float s = fract(a / TAU * n + turn);
	return smoothstep(0., .05, s) * (1. - smoothstep(fill, fill + .05, s));
}

// 눈금과 고리. grow만큼 굵게 그리면 테두리가 된다.
float lines(vec2 p, float r, float a, float px, float grow) {
	float out_ = band(r, .955, .020 + grow, px);
	out_ = max(out_, band(r, .815, .038 + grow, px) * dash(a, 30., .58 + grow * 8., plaza_time * 1.1));
	out_ = max(out_, band(r, .640, .011 + grow, px));
	out_ = max(out_, band(r, .470, .040 + grow, px) * dash(a, 12., .56 + grow * 3., -plaza_time * 1.4));
	out_ = max(out_, band(r, .285, .013 + grow, px));
	vec2 q = abs(p);
	float cross_ = min(q.x, q.y);
	out_ = max(out_, (1. - smoothstep(.010 + grow, .010 + grow + px, cross_)) * step(.155, r) * (1. - step(.40 + grow, r)));
	// 바깥에서 가운데를 가리키는 세모 넷
	float sector = mod(a + PI * .25, PI * .5) - PI * .25;
	vec2 k = vec2(abs(sin(sector)) * r, cos(sector) * r);
	float tip = .665 - .02 * sin(plaza_time * 9.);
	float tri = step(tip - grow, k.y) * step(k.y, tip + .105 + grow) * step(k.x, (k.y - tip) * .62 + grow * 1.6);
	return max(out_, tri);
}

void fragment() {
	vec2 p = UV * 2. - 1.;
	float r = length(p);
	float a = atan(p.y, p.x);
	if (burst > 0.) {
		// 단면을 덮지 않는 가는 균열. 타일 경계에서 방향을 꺾고 바깥으로 갈수록 가늘어진다.
		float px = max(.001,fwidth(r));
		float s = a/TAU*15. + .5;
		float cell = floor(s);
		float seed = sin(cell*7.1);
		float end_r = (.59+.19*seed) * mix(.39,1.,burst);
		float along = r/max(.01,end_r);
		float turn = abs(fract(r*6.8+cell*.32)-.5)*.53-.13;
		float line = fract(s)-.5+turn*seed;
		float width = mix(.021,.001,clamp(along,0.,1.));
		float fork = abs(line-.84*(r-.41))*r*.419;
		float branch = (1.-smoothstep(.0,width*.62+px,fork))*smoothstep(.39,.47,r);
		float main_line = 1.-smoothstep(width,width+px,abs(line)*r*.419);
		float rim = 1.-smoothstep(.28,.44,r);
		float crack = max(branch,main_line)*(1.-smoothstep(end_r-.07,end_r,r));
		ALBEDO = dirt;
		ALPHA = max(.88*crack,.32*rim)*smoothstep(.20,.26,r)*power;
	} else if (relay) {
		// 가느다란 거리계만 두었다가 상공 진입 시 사선 띠와 안쪽을 향하는 네 화살표를 펼친다.
		float size = max(.001,open*mix(.34,.93,warning));
		vec2 q = p/size;
		r = length(q);
		float px = max(.003,fwidth(r)*.85);
		float spin = plaza_time*.22;
		float pulse = warning*(.5+.5*sin(plaza_time*13.));
		float rim = band(r,.970,.015,px);
		float stripes = band(r,.88,.053,px)*dash(a,32.,.48,spin+r*.78);
		float reticle = band(r,.60,.022,px)*dash(a,4.,.44,-spin);
		float pip = 1.-smoothstep(.058,.075+px,r);
		float inner = band(r,.19,.020,px);
		vec2 k = vec2(max(abs(q.x),abs(q.y)),min(abs(q.x),abs(q.y)));
		float tip = mix(.42,.61,warning)-pulse*.075;
		float arrow = (1.-smoothstep(.035,.04+px,abs(k.x-tip-k.y*.78)))*(1.-smoothstep(.09,.11+px,k.y));
		float core = max(max(pip,inner),max(arrow,reticle));
		float ring = max(rim,stripes*warning);
		float glow = 1.-smoothstep(.81,1.05,r);
		ALBEDO = mix(vec3(.94,.086,.036),vec3(1.,.27,.049),warning*pulse);
		ALBEDO = mix(ALBEDO,vec3(1.,.79,.19),max(arrow,stripes*warning));
		ALBEDO = mix(ALBEDO,light,pip);
		ALPHA = max(max(ring,core),glow*(.07+warning*.10+pulse*.10))*power;
	} else {
		vec2 q = p / max(open, .001);
		r = length(q);
		float px = fwidth(r) * 1.3;
		float line = lines(q, r, a, px, 0.);
		float rim = lines(q, r, a, px, .014);
		float at = mix(1.02, .10, close * close);
		float close_ring = band(r, at, .020, px * 2.) ;
		float heart = 1. - smoothstep(.115, .115 + px, r);
		float inside = 1. - smoothstep(.975, .975 + px, r);
		float glow = (.20 + .10 * sin(plaza_time * 12.) + .26 * close + .25 * smoothstep(.5, 1., r)) * inside;
		vec3 color = mix(gold, light, max(close_ring, heart * (.45 + .45 * sin(plaza_time * 16.))));
		color = mix(color, deep, clamp(rim - max(line, max(close_ring, heart)), 0., 1.) * .85);
		ALBEDO = color;
		ALPHA = clamp(max(max(line, heart), max(close_ring, max(rim * .8, glow))), 0., 1.) * power;
	}
}
