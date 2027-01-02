shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// 실제 구체의 표면에 대륙, 얕은 바다와 밤 쪽 도시 불빛을 그린다.
uniform float clock;
uniform float dim;
varying vec3 local_normal;

void vertex() {
	local_normal = NORMAL;
}

float hash(vec2 p){
	vec3 q = fract(p.xyx*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float noise(vec2 p){
	vec2 a = floor(p), b = fract(p);
	b = b*b*(3.-2.*b);
	return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),mix(hash(a+vec2(0,1)),hash(a+1.),b.x),b.y);
}

void fragment() {
	vec3 n = normalize(local_normal);
	// 카메라에 보이는 북반구를 평면에 투영해 극점이나 자오선의 이음매를 없앤다.
	vec2 p = n.xz*7.5+vec2(3.2+.11*clock,-1.8);
	float terrain = noise(p)+.41*noise(p*2.5)+.18*noise(p*7.)+.09*noise(p*16.);
	float land = smoothstep(.85,.89,terrain);
	float day = smoothstep(-.33,.30,dot(n,normalize(vec3(-1.,.52,.13))));
	vec3 sea = mix(vec3(.016,.09,.36),vec3(.03,.58,.81),smoothstep(.28,.91,terrain));
	vec3 ground = mix(vec3(.15,.51,.40),vec3(.64,.77,.43),smoothstep(.87,1.38,terrain));
	vec3 c = mix(sea,ground,land);
	vec2 drift = p*vec2(2.4,4.2)+vec2(.17*clock,13.);
	drift += .51*vec2(noise(drift*.65),noise(drift*.73+7.));
	float vapor = noise(drift)+.51*noise(drift*2.4)+.21*noise(drift*6.3)+.09*noise(drift*13.2);
	float cloud = smoothstep(.99,1.19,vapor);
	c = mix(c,vec3(.57,.77,.90),smoothstep(.77,1.09,vapor)*.56);
	c = mix(c,vec3(.91,.98,1.),cloud*.98);
	vec3 night = vec3(.018,.052,.18)+c*vec3(.08,.19,.31);
	float village = smoothstep(.87,.99,noise(p*98.))*smoothstep(.45,.79,noise(p*11.));
	night += vec3(1.,.67,.23)*land*(1.-cloud)*village;
	c = mix(night,c,day);
	float rim = max(dot(normalize(NORMAL),VIEW),0.);
	c = mix(c,vec3(.21,.69,.98),exp(-rim*5.15));
	c += vec3(.70,.95,1.)*exp(-rim*14.);
	ALBEDO = c*(1.-dim);
}
