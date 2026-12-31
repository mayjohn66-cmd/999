shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// 바깥쪽은 소품과 동시에 부딪치는 압력선, 뒤쪽은 그 위로 일어나는 찢어진 바람.
uniform float age;
uniform float power;
uniform float size;
varying float height;
varying float azimuth;

void vertex() {
	float h = VERTEX.y+.5;
	height = h;
	azimuth = UV.x*TAU;
	float a = azimuth;
	float ridges = .58+.24*sin(a*7.+.9)+.18*cos(a*11.-1.);
	float fold = .22+.78*pow(abs(sin(5.*a+.47*sin(a*7.)+age*2.)),4.);
	float lift = (1.-exp(-age*23.))*exp(-age*2.8);
	float crest = (1.1+3.65*ridges+2.1*fold)*lift*size;
	// 풍압이 정면으로 밀려간 뒤 얇은 꼬리가 바깥쪽으로 접힌다.
	float radius = 1.-(.56+.15*ridges)*h+.32*h*h*h;
	VERTEX.xz *= radius;
	VERTEX.y = .085+crest*(.11*h+.89*h*h)+.13*sin(8.*a+age*8.)*h;
}

void fragment() {
	float h = height;
	float a = azimuth;
	float w = clamp(fwidth(h)*.65,.003,.055);
	float delta = .043*sin(a*8.-age*7.)+.021*cos(a*17.+age*5.);
	// 지면에 붙어 퍼지는 두 겹의 밝은 테두리.
	float front = 1.-smoothstep(.078-w,.078+w,h);
	float arc = abs(h-.163-delta*.42);
	float echo = (1.-smoothstep(.017,.017+w,arc))*smoothstep(-.56,.4,sin(a*11.+age*5.));
	// 바람결은 위치를 바꾸지 않고 길게 늘어나며 부서진다.
	float curl = sin(a*6.+.8*sin(a*5.)+age*2.4);
	float sweep = abs(h-(.45+.16*curl+delta));
	float blade = (.009+.059*max(0.,sin(a*9.+.72+age*3.)))*smoothstep(-.72,.22,cos(a*5.+age*4.));
	float slash = (1.-smoothstep(blade,blade+w,sweep))*smoothstep(0.,.012,blade);
	float point = pow(max(0.,cos(a*16.+.7*sin(a*9.)-h*1.7)),5.);
	float torn = 1.-smoothstep(.36+.62*point-w,.36+.62*point+w,h);
	float vertical = torn*smoothstep(.34,.49,h)*smoothstep(.3,.89,point)*(1.-smoothstep(.67,.98,h));
	float white = max(max(front,echo),max(slash,vertical));
	float edge = 1.-smoothstep(.11,.11+w,h);
	float wash = (1.-smoothstep(.05,.59,h))*.42;
	vec3 gold = vec3(1.,.54,.045);
	ALBEDO = mix(gold,vec3(1.,.98,.82),white);
	EMISSION = vec3(.54,.34,.13)*white;
	ALPHA = max(max(.82*edge,white),wash)*power;
}
