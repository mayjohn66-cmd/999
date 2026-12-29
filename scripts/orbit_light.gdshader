shader_type canvas_item;
render_mode blend_add, unshaded;

// 투영된 발사구와 빵 양 끝을 따라가는 광원. 좌표 단위는 화면 높이.
uniform vec2 sensor;
uniform vec2 muzzle;
uniform vec2 tail;
uniform vec2 nose;
uniform float charge;
uniform float fire;
uniform float clock;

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
	float burst = smoothstep(-.028,.005,fire)*(1.-smoothstep(.008,.17,fire));
	float power = charge * (.75+.1*sin(clock*19.))*(1.-.68*smoothstep(-.25,-.12,fire))+burst;
	float r = length(p);
	vec3 ice = vec3(.19,.76,1.);
	vec3 gold = vec3(1.,.50,.075);
	vec3 c = ice * (exp(-13.*r)*.76 + exp(-48.*r)) * power;
	float streak = exp(-abs(p.y)*255. - abs(p.x)*6.);
	c += vec3(.74,.94,1.) * streak * power;
	// 흩어진 전하가 좁혀져 작은 황금빛 점으로 잠시 남았다가 터진다.
	if (fire > -.88 && fire < 0.) {
		float windup = smoothstep(-.88,-.23,fire);
		float lock = smoothstep(-.32,-.22,fire);
		float intensity = windup*(1.-smoothstep(-.13,-.045,fire));
		vec2 v = p/max(.01,length((tail-nose)*aspect));
		float radius = length(v);
		float core = exp(-radius*mix(4.2,15.,lock));
		float star = exp(-abs(v.x)*145.-abs(v.y)*8.)+exp(-abs(v.y)*175.-abs(v.x)*4.5);
		c += mix(ice,gold,lock)*intensity*(core*(.55+.85*lock)+star*lock*.78);
	}
	// 조준 확정. 실물 렌즈의 중심에서만 가느다란 광선이 뻗는다.
	if (clock < 1.55) {
		vec2 lens = (UV-sensor)*aspect;
		float focus = smoothstep(1.10,1.28,clock)*(1.-smoothstep(1.30,1.53,clock));
		float shine = exp(-length(lens)*25.)+exp(-abs(lens.y)*365.-abs(lens.x)*6.);
		c += focus*vec3(1.,.71,.29)*shine;
	}
	if (fire > 0.) {
		float u = clamp(fire/.32,0.,1.);
		float wave = abs(r - .65*u*(2.-u));
		c += mix(ice, gold, .42) * (exp(-wave*125.) + .38*exp(-wave*29.)) * (1.-u);
		c += vec3(1.,.86,.54)*exp(-r*7.)*burst;
		vec2 axis = (tail-nose)*aspect;
		float size = max(length(axis),.001);
		vec2 dir = axis/size;
		vec2 q = (UV-tail)*aspect/size;
		float y = dot(q,dir);
		float x = dot(q,vec2(-dir.y,dir.x));
		float jet = smoothstep(0.,.17,fire);
		if(fire<.35){
			float gap = dot((muzzle-tail)*aspect,dir)/size;
			jet *= 1.-smoothstep(gap-.09,gap+.01,y);
		}
		float heat = smoothstep(.42,1.04,fire);
		if (y > -.12) {
			float v = max(y,0.);
			float eddy = sin(19.*v-30.*fire)+.53*sin(37.*v-46.*fire+16.*x);
			float width = max(.025,.17-.073*v+.017*eddy);
			float d = abs(x+.009*v*eddy)/width;
			float fade = smoothstep(-.12,.025,y)*(1.-smoothstep(.22,1.95,y));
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
	COLOR = vec4(c,1.);
}
