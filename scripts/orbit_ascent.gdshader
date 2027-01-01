shader_type canvas_item;
render_mode unshaded;

// 광장과 궤도를 잇는 구름층. 카메라가 관통하는 순간이 0초다.
uniform float crossing = .41;
uniform float view_aspect = 1.777778;

float hash(vec2 p) {
	vec3 v = fract(p.xyx*vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

float noise(vec2 p) {
	vec2 a = floor(p), f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(a),hash(a+vec2(1,0)),f.x),mix(hash(a+vec2(0,1)),hash(a+1.),f.x),f.y);
}

float billows(vec2 p) {
	mat2 turn = mat2(vec2(1.67,1.24),vec2(-1.24,1.67));
	float n = .56*noise(p);
	p = turn*p;
	n += .26*noise(p);
	p = turn*p;
	return n+.12*noise(p)+.06*noise(turn*p);
}

void fragment() {
	float t = crossing;
	vec2 p = (UV-.5)*vec2(view_aspect,1.);
	float edge = smoothstep(.14,.57,abs(UV.x-.5));
	float speed = smoothstep(-.49,-.215,t)*(1.-smoothstep(.025,.392,t));
	vec3 c = vec3(0.);
	float opacity = 1.;
	if (t<0.) {
		c = texture(TEXTURE,UV).rgb;
		// 지붕과 나무가 화면 가장자리를 지날 때만 짧은 수직 잔상.
		vec2 step_uv = vec2(-.005*p.x,.014)*speed*edge;
		c = c*.50+.28*texture(TEXTURE,UV+step_uv).rgb+.15*texture(TEXTURE,UV+step_uv*2.).rgb
			+.07*texture(TEXTURE,UV+step_uv*3.).rgb;
	}
	if (t>-.32) {
		// 앞쪽 구름은 렌즈 옆으로 벌어지며 먼 구름보다 먼저 화면 아래로 흘러간다.
		vec2 drift = vec2(0.,t);
		vec2 q = p*vec2(2.4,3.1)-7.*drift+4.3;
		vec2 front = (p+vec2(0.,.26))*vec2(3.2,3.8)*exp(-3.8*t)-14.*drift+vec2(3.,11.);
		float bulk = billows(q);
		float detail = billows(front);
		float near_edge = detail+.22*abs(p.x)+.08*p.y;
		float ridge = smoothstep(.48,.58,near_edge);
		float shade = smoothstep(-.15,.17,bulk-billows(q+vec2(-.05,.18)));
		float rim = smoothstep(-.12,.22,detail-billows(front+vec2(.08,.24)));
		float height = p.y+.68*(bulk-.5)+.35*(detail-.5);
		float enter = smoothstep(-.15,.15,5.7*(t+.14)-height);
		float leave = smoothstep(-.13,.16,5.1*(t-.165)-height);
		float opaque = 1.-smoothstep(.012,.10,abs(t));
		float fog = max(opaque,enter*(1.-leave));
		fog *= smoothstep(-.32,-.245,t)*(1.-smoothstep(.31,.41,t));
		vec3 blue = mix(vec3(.43,.65,.82),vec3(.066,.30,.66),smoothstep(-.105,.21,t));
		vec3 mist = mix(blue,vec3(.92,.967,1.),smoothstep(.23,.72,bulk)*(.47+.45*shade));
		vec3 wisps = mix(vec3(.60,.75,.87),vec3(1.,.993,.97),.17+.69*rim+.14*detail);
		mist = mix(mist,wisps,ridge);
		mist += vec3(.18,.15,.085)*exp(-length(p+vec2(.49,.16))*2.8);
		if (t<0.) {
			c = mix(c,mist,fog);
		} else {
			c = mist;
			opacity = fog;
		}
	}
	// 드문 바람 결은 중심을 비우고 위쪽 소실점으로 모인다.
	vec2 col = vec2(p.x/(1.+.17*p.y),p.y-5.6*t)*vec2(87.,1.12);
	float seed = hash(floor(col));
	float line = (1.-smoothstep(.025,.19,abs(fract(col.x)-.5)))*pow(sin(PI*fract(col.y)),4.);
	float air = speed*edge*line*smoothstep(.70,.99,seed)*.52;
	COLOR = vec4(mix(c,vec3(.87,.96,1.),air),opacity);
}
