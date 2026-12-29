shader_type canvas_item;
render_mode blend_add, unshaded;

// 투영된 발사구와 빵 양 끝을 따라가는 광원. 좌표 단위는 화면 높이.
uniform vec2 muzzle;
uniform vec2 tail;
uniform vec2 nose;
uniform float charge;
uniform float fire;
uniform float clock;

void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.);
	vec2 p = (UV - muzzle) * aspect;
	float burst = 1. - smoothstep(0., .24, abs(fire));
	float power = charge * (.65 + .15 * sin(clock * 36.)) + burst;
	float r = length(p);
	vec3 ice = vec3(.19,.76,1.);
	vec3 gold = vec3(1.,.50,.075);
	vec3 c = ice * (exp(-13.*r)*.76 + exp(-48.*r)) * power;
	float streak = exp(-abs(p.y)*255. - abs(p.x)*6.);
	c += vec3(.74,.94,1.) * streak * power;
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
		float gap = dot((muzzle-tail)*aspect,dir)/size;
		float jet = smoothstep(0.,.17,fire)*(1.-smoothstep(gap-.09,gap+.01,y));
		float heat = smoothstep(.22,.71,fire);
		if (y > -.12) {
			float v = max(y,0.);
			float eddy = sin(19.*v-30.*fire)+.53*sin(37.*v-46.*fire+16.*x);
			float width = max(.025,.17-.073*v+.017*eddy);
			float d = abs(x+.009*v*eddy)/width;
			float fade = smoothstep(-.12,.025,y)*(1.-smoothstep(.22,1.95,y));
			c += jet*fade*(gold*exp(-d*1.3)*1.9 + vec3(1.,.92,.63)*exp(-d*d*6.) + ice*.42*exp(-abs(d-1.)*6.));
		}
		// 대기권에 닿을 때 빵 앞의 곡면부터 가열한다.
		float h = y+1.04;
		float rim = abs(length(vec2(x,min(h-.19,0.)))-.21-.12*max(h,0.));
		c += heat*(1.-smoothstep(.06,1.28,h))*(gold*exp(-rim*11.)+vec3(1.,.88,.46)*exp(-rim*72.));
	}
	COLOR = vec4(c,1.);
}
