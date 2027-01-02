// 두 번의 예광과 흑백 세 컷에 같은 네 갈래 광형을 쓴다.
float glint_shape(vec2 p) {
	vec2 q = abs(p);
	return q.x+q.y+9.*q.x*q.y;
}

float ink_seed(float i) {
	return fract(sin(i*78.233)*4375.5453);
}

// 검은 여백에 핀 하나를 먼저 찍고, 두 번째 박자에 가로 빛살과 작은 별이 바깥으로 튄다.
float contact_sparks(vec2 p, float tick, float px) {
	float big = step(-.5,tick);
	float t = fract(tick*2.);
	float open = smoothstep(0.,.24,t)*(1.-smoothstep(.36,.98,t));
	float angle = mix(.34,-.065,big)+.13*(1.-open);
	vec2 q = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*p;
	float d = glint_shape(q*vec2(.96,1.16)) - mix(.29,.53,big)*open;
	float streak = abs(q.y)+.022*abs(q.x);
	float slit = (1.-smoothstep(.011*open,.011*open+px,streak))*(1.-smoothstep(.42,.92,abs(q.x)));
	float halo = (1.-smoothstep(.03,.57,length(p)))*open*.28;
	for (int i=0; i<8; i++) {
		float k = float(i)+big*8.;
		float a = float(i)*2.40+big*.54;
		float u = clamp((t-.13*ink_seed(k+2.))/.86,0.,1.);
		float r = (.22+.51*ink_seed(k+8.))*mix(.78,1.,big);
		vec2 at = vec2(cos(a),sin(a)*.66)*r*(1.-.73*pow(1.-u,3.));
		float life = smoothstep(0.,.23,u)*(1.-smoothstep(.3,.91,u));
		float size = (.038+.083*ink_seed(k+1.))*life;
		d = min(d,glint_shape((p-at)*vec2(1.24,.91))-size+.025*(1.-life));
	}
	float pin = 1.-smoothstep(-px,px,d);
	return max(halo,max(slit*big,pin))*smoothstep(0.,.07,open);
}

// 중간 그림을 보간하지 않고 컷마다 날의 각도와 길이를 갈아 끼운다.
float burst_edge(vec2 p, float slam) {
	vec2 q = p*vec2(1.,1.24);
	float a = atan(q.y,q.x+.000001)/TAU+.5;
	float ray = a*mix(12.,17.,slam)+.28;
	float id = floor(ray)+slam*36.;
	float tip = 1.-abs(fract(ray)-.5)*2.;
	float flare = .20+.07*ink_seed(id+5.)+pow(tip,2.8)*(.29+.4*ink_seed(id));
	float side = .97-abs(q.y+q.x*.064)*14.;
	return length(q)-max(flare,side);
}
