// 두 번의 예광과 흑백 세 컷에 같은 네 갈래 광형을 쓴다.
float glint_shape(vec2 p) {
	vec2 q = abs(p);
	return q.x+q.y+9.*q.x*q.y;
}

float ink_seed(float i) {
	return fract(sin(i*78.233)*4375.5453);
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
