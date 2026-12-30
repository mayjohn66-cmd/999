shader_type canvas_item;
render_mode unshaded;
uniform float clock;
uniform float breach;
uniform bool entry;
uniform float progress;
uniform vec2 nose;
uniform vec2 tail;
uniform vec2 rail;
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

vec3 orbit(vec2 p){
	float push = crane;
	// 발사 순간에도 별과 지평선은 장전이 끝난 구도에 남는다.
	vec2 st = p-vec2(.085*push,.21*push);
	vec2 q = p-vec2(.19-.13*push,2.16+.20*push+.04*closeup);
	float d = length(q)-2.;
	vec3 c;
	if(d<0.){
		c = surface(q,-d);
		c = mix(c,vec3(.48,.83,1.),exp(d*10.));
	}else{
		float dust = stars(st,43.)+stars(st*1.19+.38,16.);
		c = mix(vec3(.008,.018,.079),vec3(.04,.122,.29),p.y+.5);
		c += vec3(.27,.25,.65)*.12*noise(st*4.)+vec3(.76,.88,1.)*dust;
		c += vec3(.064,.45,1.)*(.53*exp(-d*8.)+.5*exp(-d*39.));
	}
	c += vec3(.64,.92,1.)*exp(-abs(d)*142.);
	// 포구의 잔광이 사라진 뒤 멀리 대기층에 번지는 섬광으로 다음 컷을 잇는다.
	if(breach>0.){
		vec2 air = vec2(p.x,d*3.5);
		float wave = abs(length(air)-.48*breach);
		float front = exp(-wave*115.)+.47*exp(-wave*24.);
		float shine = exp(-length(air)*8.)+exp(-abs(d)*196.-abs(p.x)*5.);
		c += sin(PI*breach)*front*vec3(.43,.81,1.);
		c += breach*shine*vec3(1.,.86,.58);
	}
	// 광원은 패널 옆 수평선에서 떠오르고 대기권 진입 전에 사라진다.
	vec2 sun = p-vec2(-.53+.085*push,.29+.21*push);
	float radius = length(sun);
	float dawn = (1.-closeup)*(1.-smoothstep(.28,.39,push));
	c += dawn*(vec3(1.,.51,.13)*(.61*exp(-radius*5.)+exp(-radius*20.))
		+vec3(1.,.95,.77)*(1.-smoothstep(.031,.051,radius)+.62*exp(-abs(sun.y)*260.-abs(sun.x)*5.)));
	float vignette = smoothstep(.24,1.1,length(p));
	float dim = charge;
	return c*(1.-.34*vignette-.27*dim);
}

// 측면 쇼트. 먼 구름은 수평선에 눌리고 가까운 구름은 렌즈를 더 빨리 스친다.
float vapor(vec2 q) {
	mat2 turn = mat2(vec2(1.73,1.27),vec2(-1.27,1.73));
	float n = .52*noise(q);
	q = turn*q;
	n += .26*noise(q);
	q = turn*q;
	n += .14*noise(q);
	return n+.08*noise(turn*q);
}

vec3 clouds(vec3 sea, vec2 uv, float depth, float speed){
	// 같은 구름에서 광원 쪽 모서리와 그 아래의 푸른 그림자를 따로 잡는다.
	vec2 q = uv*vec2(3.5,5.8)/(depth+.21)+vec2(speed,12.);
	q += .66*vec2(noise(q*.81),noise(q*.7+12.));
	float bulk = vapor(q);
	float wisp = vapor(q*5.3);
	float height = bulk+.36*(wisp-.5);
	float cover = smoothstep(.46,.70,height);
	float shade = smoothstep(.47,.72,vapor(q+vec2(-.04,.095)));
	float rim = clamp(.38+3.5*(height-shade*.20-.37),0.,1.);
	vec3 cloud = mix(vec3(.32,.44,.72),vec3(.93,.966,1.),rim);
	return mix(sea*(1.-.40*shade),cloud,cover);
}

vec3 atmosphere(vec2 p){
	float u = progress;
	float dive = smoothstep(.12,.89,u);
	float travel = .58*u+.17*dive;
	float horizon = .022+.14*p.x+.056*p.x*p.x-.136*u-.28*dive;
	float depth = p.y-horizon;
	vec2 sun = vec2(.25-.21*u-.16*dive,-.235-.174*u-.32*dive);
	vec2 flare = p-sun;
	float r = length(flare);
	vec3 c;
	if(depth<0.){
		vec2 st = p+vec2(.17*u,.136*u+.28*dive);
		c = mix(vec3(.024,.041,.137),vec3(.089,.24,.54),exp(depth*4.3));
		c += vec3(.21,.29,.40)*exp(depth*12.);
		c += vec3(.75,.84,1.)*(stars(st,52.)+.6*stars(st*1.2,24.))*smoothstep(.1,.45,-depth);
	}else{
		vec2 uv = vec2(p.x,.62-depth);
		vec2 water = uv*vec2(9.,22.)/(depth+.51)+vec2(1.6*travel,13.);
		float wave = noise(water*4.3)+.52*noise(water*11.3)+.20*noise(water*24.);
		float glint = abs(flare.x+.15*p.y+.072*(wave-.86))/(.083+.23*depth);
		c = mix(vec3(.025,.093,.24),vec3(.09,.32,.49),vapor(water*.36));
		c += vec3(1.,.82,.55)*exp(-glint*glint*1.6)*(.20+1.43*pow(wave*.63,3.));
		c = clouds(c,uv,depth,travel*4.8);
		vec2 mist = uv*vec2(1.9,2.9)/(depth+.18)+vec2(8.*travel,5.8);
		float fog = smoothstep(.50,.78,vapor(mist)+.26*(noise(mist*17.)-.5));
		c = mix(c,vec3(.68,.78,.98),.51*fog);
	}
	// 역광을 받는 얇은 대기층, 바다에 길게 맺히는 햇빛.
	float haze = exp(-abs(depth)*(depth>0.?5.2:12.));
	c = mix(c,vec3(.48,.70,1.),.90*haze);
	c += vec3(.17,.23,.32)*exp(-abs(depth+.038)*34.);
	c += vec3(1.,.88,.70)*(.13*exp(-r*4.)+.68*exp(-r*16.)+1.08*exp(-r*50.));
	c += vec3(1.,.98,.74)*(1.-smoothstep(.011,.031,r)+.10*exp(-abs(flare.x)*280.-r*9.));
	c += vec3(.30,.44,.84)*exp(-length(p+sun*.33)*21.)*.45;
	c += vec3(.15,.11,.06)*exp(-abs(flare.y)*342.-abs(flare.x)*11.);
	c += vec3(.042,.033,.016)*exp(-abs(r-.075)*130.);
	// 마지막에 카메라 앞을 비껴 지나가는 구름층. 지표보다 빠르게 위로 흐른다.
	if(u>.68){
		float rush = (u-.68)/.32;
		vec2 q = p+vec2(1.02,.61)*rush-vec2(.45,.43);
		vec2 path = vec2(.54*q.x-.87*q.y,.87*q.x+.54*q.y);
		float billow = vapor(path*vec2(5.,2.6)+vec2(2.16,15.2));
		float thin = noise(path*vec2(23.,10.));
		float opacity = smoothstep(.49,.81,billow+.22*(thin-.5))*smoothstep(.0,.80,rush);
		c = mix(c,mix(vec3(.58,.73,.94),vec3(.98,.98,1.),billow),.72*opacity*smoothstep(-.08,.28,depth));
	}
	return c*(1.-.28*smoothstep(.47,1.18,length(p)));
}


// 선단부터 꼬리까지 실제로 투영된 축을 따라 백열 → 불길 → 재와 연기로 식는다.
vec3 wake(vec3 sky, vec2 pixel, vec2 axis, vec2 aspect){
	float size = max(.001,length(axis));
	vec2 dir = axis/size;
	float s = dot(pixel,dir);
	float side = dot(pixel,vec2(-dir.y,dir.x));
	if(s<0. || abs(side)>.23) return sky;
	float heat = 1.-smoothstep(.07,.78,s);
	// 빵이 앞질러 나간 거리만큼 연기 무늬가 함께 끌려가지 않도록 보정한다.
	float lead = dot((rail-nose)*aspect,dir);
	float drift = 1.45*progress+lead;
	float age = smoothstep(.06,1.15,s);
	float width = .010+.009*heat+.035*age+.051*size;
	// 연기의 소용돌이는 발사체보다 늦게 밀려난다.
	vec2 uv = vec2(s-drift,side)*vec2(19.,26.);
	float gust = noise(vec2(uv.x*.36,4.))-.5;
	float y = side+gust*width*(.064+.48*age);
	float n = vapor(uv+vec2(0.,.36*s));
	float curls = vapor(uv*2.16+vec2(.2*progress,2.));
	float radius = .72+1.04*(n-.4)+.51*(curls-.45);
	float edge = radius-abs(y)/width;
	float smoke = smoothstep(-.27,.24,edge)*smoothstep(.10,.40,s);
	float light = clamp(.30+.35*y/width+.9*(curls-.46)+.52*(n-.46),0.,1.);
	vec3 ash = mix(vec3(.068,.071,.12),vec3(.70,.71,.77),light);
	ash = mix(ash,vec3(.97,.55,.22),heat*.72);
	vec3 c = mix(sky,ash,smoke*.98);
	// 선단의 백색 심지와 그 양옆으로 갈라지는 얇은 증기 줄기.
	float hot = 1.-smoothstep(.17,.51+.34*n,s);
	float flame = exp(-abs(y)/width*(1.4+.48*sin(uv.x*1.27)));
	float body = smoothstep(-.17,.32,edge)*hot;
	float fleck = smoothstep(.49,.79,curls)*heat;
	vec3 orange = vec3(1.,.37,.026);
	vec3 gold = vec3(1.,.83,.34);
	c = mix(c,mix(orange,gold,clamp(.32*heat+.86*fleck+.7*flame*flame,0.,1.)),body);
	c += (orange*.45+gold*fleck)*heat*flame;
	float filament = exp(-abs(y)*195.)+.41*exp(-abs(y)*59.);
	c += vec3(1.,.89,.72)*filament*(1.-smoothstep(.065,.48,s));
	float slip = exp(-abs(abs(side)-.13*size-.031*s-.002*sin(uv.x*1.6))*435.);
	c += vec3(.64,.82,1.)*.57*slip*(1.-smoothstep(.08,.64,s));
	return mix(sky,c,smoothstep(0.,.95*size,s)*(1.-smoothstep(.16,.23,abs(side))));
}

void fragment(){
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	vec2 p = (UV-.5)*aspect;
	vec3 c;
	if(entry){
		c = wake(atmosphere(p),(UV-nose)*aspect,(tail-nose)*aspect,aspect);
	}else{
		c = orbit(p);
	}
	COLOR = vec4(c,1.);
}
