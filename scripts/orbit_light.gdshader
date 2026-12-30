shader_type canvas_item;
render_mode blend_add, unshaded;

// 투영된 발사구와 빵 양 끝을 따라가는 광원. 좌표 단위는 화면 높이.
uniform vec2 sensor;
uniform vec2 muzzle;
uniform vec2 tail;
uniform vec2 nose;
uniform float charge;
uniform float fire;
uniform float deploy;
uniform float chase;
uniform float descent;
uniform bool entry;

// 서로 다른 길이의 궤적이 진행축 바깥으로 빠르게 스친다.
float streamers(vec2 p, float travel){
	float lane = floor(p.x);
	float skew = fract(sin(lane*48.7)*1843.48);
	float x = abs(fract(p.x)-.18-.64*skew);
	float edge = 1.-smoothstep(.0,.037+.013*skew,x);
	float trail = fract(p.y-travel*(.83+.32*skew)+skew*7.);
	return edge*pow(trail,4.)*(.22+.64*skew);
}

void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.);
	vec2 p = (UV - muzzle) * aspect;
	float burst = step(0.,fire)*(1.-smoothstep(.009,.14,fire));
	float power = smoothstep(.05,.85,charge)*(.74+.10*sin(charge*25.));
	power *= (1.-.67*smoothstep(.85,1.,charge))*(1.-smoothstep(0.,.075,fire));
	power += burst;
	float r = length(p);
	vec3 ice = vec3(.19,.76,1.);
	vec3 gold = vec3(1.,.50,.075);
	vec3 c = ice * (exp(-13.*r)*.76 + exp(-48.*r)) * power;
	float streak = exp(-abs(p.y)*255. - abs(p.x)*6.);
	c += vec3(.74,.94,1.) * streak * power;
	// 흩어진 전하가 좁혀져 작은 황금빛 점으로 잠시 남았다가 터진다.
	if (charge > .29 && fire < 0.) {
		float windup = smoothstep(.29,.89,charge);
		float lock = smoothstep(.82,1.,charge);
		float intensity = windup*(1.-.43*lock);
		vec2 v = p/max(.01,length((tail-nose)*aspect));
		float radius = length(v);
		float core = exp(-radius*mix(4.2,15.,lock));
		float star = exp(-abs(v.x)*145.-abs(v.y)*8.)+exp(-abs(v.y)*175.-abs(v.x)*4.5);
		c += mix(ice,gold,lock)*intensity*(core*(.55+.85*lock)+star*lock*.78);
	}
	// 조준 확정. 실물 렌즈의 중심에서만 가느다란 광선이 뻗는다.
	if (deploy < 1.) {
		vec2 lens = (UV-sensor)*aspect;
		float focus = smoothstep(.76,.90,deploy)*(1.-smoothstep(.91,1.,deploy));
		float shine = exp(-length(lens)*25.)+exp(-abs(lens.y)*365.-abs(lens.x)*6.);
		c += focus*vec3(1.,.71,.29)*shine;
	}
	if (fire >= 0. && descent < .12) {
		// 빵은 먼저 화면을 벗어나고, 발사관과 그 아래에 짧은 불빛만 남긴다.
		float u = clamp(fire/.19,0.,1.);
		float wave = abs(r - .67*u*(2.-u));
		c += mix(ice,gold,.42)*(exp(-wave*125.)+.38*exp(-wave*29.))*(1.-u);
		c += vec3(1.,.86,.54)*exp(-r*7.)*burst;
		// 잔광은 발사관에서 먼저 걷히고, 화면 아래로 짧게 빠져나간다.
		float along = clamp(p.y,0.,1.);
		float fade = 1.-smoothstep(.025+.047*along,.107+.080*along,fire);
		float line = smoothstep(-.05,.0,p.y)*fade;
		float width = .003+.021*burst;
		c += line*(vec3(1.,.96,.76)*exp(-abs(p.x)/width)*2.4+gold*exp(-abs(p.x)*14.)*.76);
		float slip = sin(3.14159*chase);
		c += slip*(ice*.33+vec3(.64,.47,.06))*streamers((UV-.5)*aspect*vec2(36.,1.1),fire*9.);
	}
	if (descent > 0. && !entry) {
		vec2 axis = (tail-nose)*aspect;
		float size = max(length(axis),.001);
		vec2 dir = axis/size;
		vec2 q = (UV-tail)*aspect/size;
		float y = dot(q,dir);
		float x = dot(q,vec2(-dir.y,dir.x));
		float jet = .64+.36*smoothstep(.025,.14,descent);
		float heat = smoothstep(.54,.81,descent);
		// 대기층에 닿아 압축파가 양옆으로 번지고 뒤쪽에 얇은 충격운이 흐른다.
		float cross_time = clamp((descent-.70)/.30,0.,1.);
		if (cross_time>0. && cross_time<1.) {
			vec2 edge = vec2(x,(y+1.-.82*cross_time)*3.);
			float d = abs(length(edge)-(.12+1.7*cross_time));
			float shock = sin(3.14159*cross_time);
			float plume = exp(-d*4.8)*(1.-smoothstep(-.09,.44,edge.y));
			float vapor = .51+.18*sin(37.*edge.x+fire*31.)+.23*sin(17.*edge.y-21.*fire);
			c += shock*vec3(.54,.86,1.)*(.74*exp(-d*21.)+.33*exp(-d*4.)+.76*vapor*plume);
		}
		if (y > -.12) {
			float v = max(y,0.);
			float eddy = sin(19.*v-30.*fire)+.53*sin(37.*v-46.*fire+16.*x);
			float width = max(.025,.17-.073*v+.017*eddy)+heat*.035*min(v,1.);
			float d = abs(x+.009*v*eddy)/width;
			float fade = smoothstep(-.12,.025,y)*(1.-smoothstep(.25,2.6,y));
			c += jet*fade*(gold*exp(-d*1.7)*1.54 + vec3(1.,.92,.63)*exp(-d*d*6.) + ice*.62*exp(-abs(d-1.)*6.));
		}
		// 대기권에 닿을 때 빵 앞의 곡면부터 가열한다.
		if(heat>0.){
			float h = y+1.035;
			float rim = abs(length(vec2(x,min(h-.135,0.)))-.15-.115*max(h,0.));
			c += heat*(1.-smoothstep(.06,1.28,h))*(gold*exp(-rim*11.)+vec3(1.,.88,.46)*exp(-rim*72.));
			float air = abs(x)-.19-.27*max(h,0.)-.013*sin(14.*h-53.*fire);
			float shock = smoothstep(-.025,.17,h)*(1.-smoothstep(.2,1.45,h));
			c += heat*shock*vec3(.54,.81,1.)*(.36*exp(-145.*abs(air))+.23*exp(-11.*abs(air)));
			vec2 wind = vec2(x*size/(1.+.18*h),h*size);
			float rays = streamers(wind*vec2(39.,1.55),fire*5.3);
			c += vec3(.62,.92,1.)*rays*heat*smoothstep(.12,.54,abs(wind.x));
		}
	}
	// 측면 추적에서는 빵 앞의 압축된 공기와 윤곽만 밝힌다. 연기와 불꽃은 빵 뒤에 남는다.
	if (entry) {
		vec2 axis = (tail-nose)*aspect;
		float size = max(length(axis),.001);
		vec2 dir = axis/size;
		vec2 q = (UV-nose)*aspect;
		float along = dot(q,dir)/size;
		float across = dot(q,vec2(-dir.y,dir.x))/size;
		float d = length(vec2(along,across));
		float flicker = .93+.065*sin(57.*fire)+.045*sin(86.*fire);
		float rim = abs(length(vec2(across,min(along-.14,0.)))-.148-.048*max(along,0.));
		float hot = exp(-rim*56.)*(1.-smoothstep(.30,1.3,along));
		c += flicker*(vec3(1.,.89,.42)*hot+vec3(1.,.68,.15)*exp(-d*3.5)*.72);
		c += vec3(1.,1.,.87)*exp(-d*d*36.)*1.86;
		float core = exp(-abs(across)*5.5)*smoothstep(.65,1.,along)*(1.-smoothstep(1.1,2.8,along));
		c += vec3(1.,.70,.39)*core*.76;
		c += vec3(1.,.92,.62)*(.125*exp(-length(q)*12.)+.33*exp(-abs(q.y)*380.-abs(q.x)*12.));
		float bow = abs(abs(across)-.16-.19*along-.012*sin(along*17.-fire*52.));
		c += vec3(.63,.89,1.)*.67*exp(-bow*78.)*smoothstep(.02,.3,along)*(1.-smoothstep(.42,1.95,along));
	}
	COLOR = vec4(c,1.);
}
