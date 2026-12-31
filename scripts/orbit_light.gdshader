shader_type canvas_item;
render_mode blend_add, unshaded;
uniform float view_aspect = 1.777778;

// 투영된 발사구와 빵 양 끝을 따라가는 광원. 좌표 단위는 화면 높이.
uniform vec2 sensor;
uniform vec2 muzzle;
uniform vec2 tail;
uniform vec2 nose;
uniform float charge;
uniform float fire;
uniform float reacquire;
uniform float deploy;
uniform bool entry;

void fragment() {
	vec2 aspect = vec2(view_aspect, 1.);
	vec2 p = (UV - muzzle) * aspect;
	float burst = step(0.,fire)*(1.-smoothstep(.009,.14,fire));
	float power = smoothstep(.05,.88,charge)*(.64+.075*sin((charge-.105)*TAU/.245));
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
	if (fire >= 0. && fire < .19) {
		// 빵은 먼저 화면을 벗어나고, 발사관과 그 아래에 짧은 불빛만 남긴다.
		c += vec3(1.,.86,.54)*exp(-r*7.)*burst;
		// 잔광은 발사관에서 먼저 걷히고, 화면 아래로 짧게 빠져나간다.
		float along = clamp(p.y,0.,1.);
		float fade = 1.-smoothstep(.025+.047*along,.107+.080*along,fire);
		float line = smoothstep(-.05,.0,p.y)*fade;
		float width = .003+.014*burst;
		c += line*(vec3(1.,.96,.76)*exp(-abs(p.x)/width)*2.4+gold*exp(-abs(p.x)*17.)*.60);
	}
	// 발사대에서 멀어지는 바게트의 뒤끝에만 짧은 불씨를 두어 방향을 잇는다.
	if (reacquire>0. && !entry) {
		vec2 v = (UV-tail)*aspect;
		vec2 dir = normalize((tail-nose)*aspect+vec2(0.,-.00001));
		float s = max(0.,dot(v,dir));
		float plume = length(v-dir*s*.89);
		c += reacquire*(vec3(1.,.48,.05)*1.25*exp(-plume*125.)+
			vec3(1.,.91,.59)*1.7*exp(-plume*300.)+vec3(.56,.23,.05)*exp(-length(v)*27.));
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
		c += vec3(1.,1.,.87)*exp(-d*d*42.)*1.55;
		float core = exp(-abs(across)*5.5)*smoothstep(.65,1.,along)*(1.-smoothstep(1.1,2.8,along));
		c += vec3(1.,.70,.39)*core*.76;
		c += vec3(1.,.92,.62)*(.125*exp(-length(q)*12.)+.33*exp(-abs(q.y)*380.-abs(q.x)*12.));
		float bow = abs(abs(across)-.16-.19*along-.012*sin(along*17.-fire*52.));
		c += vec3(.63,.89,1.)*.67*exp(-bow*78.)*smoothstep(.02,.3,along)*(1.-smoothstep(.42,1.95,along));
	}
	COLOR = vec4(c,1.);
}
