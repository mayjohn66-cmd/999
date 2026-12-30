shader_type canvas_item;
render_mode unshaded;
uniform float clock;
uniform float fall;
uniform float descent;
uniform float closeup;
uniform float crane;
uniform float charge;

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

float stars(vec2 p, float density){
	vec2 grid = p*density;
	float n = hash(floor(grid));
	vec2 q = fract(grid)-.5+.55*(fract(n*vec2(21.,156.))-.5);
	float size = .035+.048*pow(n,14.);
	return step(.82,n)*(1.-smoothstep(.0,size,length(q)))*(.26+.53*pow(n,17.));
}

// 입체처럼 휘어 보이는 해안선, 구름층과 밤 쪽의 도시 불빛.
vec3 surface(vec2 q, float depth){
	vec2 p = vec2(atan(q.x,-q.y)*6.+clock*.052,sqrt(depth)*4.);
	vec2 drift = p*vec2(2.1,3.5)+vec2(.17*clock,13.);
	float terrain = noise(p)+.41*noise(p*2.5)+.18*noise(p*7.)+.09*noise(p*16.);
	float land = smoothstep(.87,.90,terrain);
	float day = 1.-smoothstep(-.02,.93,q.x+.26*depth);
	vec3 sea = mix(vec3(.015,.14,.37),vec3(.025,.53,.77),smoothstep(.27,.92,terrain));
	vec3 ground = mix(vec3(.13,.54,.52),vec3(.48,.71,.48),smoothstep(.9,1.34,terrain));
	vec3 c = mix(sea,ground,land);
	float vapor = noise(drift)+.51*noise(drift*2.4)+.21*noise(drift*6.3)+.09*noise(drift*13.2);
	float cloud = smoothstep(.94,1.15,vapor);
	c = mix(c,vec3(.58,.79,.92),smoothstep(.80,1.04,vapor)*.44);
	c = mix(c,vec3(.88,.97,1.),cloud*.96);
	vec3 night = vec3(.018,.052,.18)+c*vec3(.075,.17,.26);
	float village = smoothstep(.86,.99,noise(p*98.))*smoothstep(.45,.79,noise(p*11.));
	night += vec3(1.,.67,.23)*land*(1.-cloud)*village;
	return mix(night,c,day);
}

void fragment(){
	vec2 p = (UV-.5)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	float push = crane;
	vec2 st = p+vec2(-.085*push,.68*fall-.21*push);
	// 카메라가 내려가면 지평선도 아래로 물러난다. 추적할 때만 아래의 지구가 시야에 들어온다.
	float zoom = 1.-.72*fall*fall;
	vec2 q = (p-vec2(.19-.13*push,.16+.20*push+.04*closeup-1.24*fall))*zoom-vec2(0.,2.);
	float d = length(q)-2.;
	vec3 c;
	if(d<0.){
		c = surface(q,-d);
		c = mix(c,vec3(.48,.83,1.),exp(d*10.));
		c = mix(c,vec3(.05,.27,.56),fall*.54);
	}else{
		float dust = stars(st,43.)+stars(st*1.19+.38,16.);
		c = mix(vec3(.008,.018,.079),vec3(.04,.122,.29),UV.y);
		c += vec3(.27,.25,.65)*.12*noise(st*4.)+vec3(.76,.88,1.)*dust;
		c += vec3(.064,.45,1.)*(.53*exp(-d*8.)+.5*exp(-d*39.));
	}
	// 지평선을 스치는 얇은 푸른 대기층. 진입한 뒤에는 상공의 구름 사이로 지난다.
	float entry = smoothstep(.12,.31,fall)*(1.-smoothstep(.40,.77,fall));
	c += vec3(.21,.60,.88)*entry*exp(-abs(d)*14.);
	c += vec3(.64,.92,1.)*exp(-abs(d)*(142.-entry*90.));
	// 광원은 패널 옆 수평선에서 떠오르고 대기권 진입 전에 사라진다.
	vec2 sun = p-vec2(-.53+.085*push,.29+.21*push-.68*fall);
	float radius = length(sun);
	float dawn = (1.-closeup)*(1.-smoothstep(.28,.39,push));
	c += dawn*(vec3(1.,.51,.13)*(.61*exp(-radius*5.)+exp(-radius*20.))
		+vec3(1.,.95,.77)*(1.-smoothstep(.031,.051,radius)+.62*exp(-abs(sun.y)*260.-abs(sun.x)*5.)));
	// 지표 가까운 구름은 뒤로, 높은 구름은 옆으로 퍼져 렌즈를 통과한다.
	if(fall>.26){
		float rush = smoothstep(.26,1.,fall);
		vec2 path = p-vec2(0.,.19);
		vec2 cloud = path*vec2(4.1,3.7)*(1.23-.86*rush)+vec2(15.83,1.9*fall);
		float v = noise(cloud)+.46*noise(cloud*2.55)+.18*noise(cloud*6.6);
		float edge = smoothstep(.06,.58,length(path*vec2(1.,.32)));
		float mist = smoothstep(.58,1.06,v)*smoothstep(.20,.68,length(path)+.38*rush)*(.16+.84*edge);
		c = mix(c,vec3(.53,.76,.95)+vec3(.39,.22,.05)*smoothstep(.78,1.14,v),mist*rush);
		// 고도가 낮아질 때 가까운 구름은 더 빠르게 위로 스친다. 중앙에는 빵이 지날 길을 남긴다.
		float pass = smoothstep(.60,1.,descent);
		vec2 wisps = vec2(path.x*3.8,path.y*1.85+2.8*pass);
		float billow = noise(wisps+7.)+.50*noise(wisps*2.6)+.22*noise(wisps*6.4);
		float near_cloud = smoothstep(.78,1.26,billow)*smoothstep(.10,.62,abs(p.x)+.13*pass);
		c = mix(c,vec3(.76,.88,.98)+vec3(.22,.12,.02)*smoothstep(.92,1.26,billow),near_cloud*pass);
	}
	float vignette = smoothstep(.24,1.1,length(p));
	float dim = charge;
	COLOR = vec4(c*(1.-.34*vignette-.27*dim),1.);
}
