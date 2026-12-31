shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 origin;
uniform float power;
uniform float age;

float seed(float k) {
	return fract(sin(k*41.765+13.42)*4512.617);
}

// 서로 다른 길이의 펜선. 바람이 지나가면서 화면 바깥으로 뽑혀 나간다.
float dash(float angle, float r, float count, float delay) {
	float a = angle*count;
	float k = floor(a);
	float t = (age+delay)*3.6-seed(k)*.34;
	float from = .16+.35*seed(k+13.)+.62*t;
	float s = (r-from)/(.27+seed(k+17.)*.64);
	float width = (.045+.13*seed(k+4.))*clamp(2.*s,0.,1.);
	float edge = 1.-smoothstep(width,width+.045,abs(fract(a)-.5));
	return edge*smoothstep(0.,.08,s)*(1.-smoothstep(.7,1.,s));
}

void fragment() {
	vec2 v = SCREEN_UV-origin;
	vec2 p = v*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	float r = length(p);
	float a = atan(p.y,p.x+.00001)/TAU+.5;
	float w = smoothstep(.12,.61,r)*power;
	// 광장과 손에만 짧은 굴절을 준다. 중앙 시야와 그 위에 그려질 HUD는 그대로 유지한다.
	float pulse = 1.-smoothstep(.0,.24,abs(r-.25-age*2.5));
	vec2 shift = v*(.014+.038*pulse)*w;
	vec2 uv = SCREEN_UV-shift;
	// 가장자리도 한 줄로 이어지게 짧은 구간을 가중 평균한다.
	vec2 step_uv = shift*.10;
	vec3 rgb = texture(scene,uv).rgb*.40;
	rgb += (texture(scene,uv-step_uv).rgb+texture(scene,uv+step_uv).rgb)*.21;
	rgb += (texture(scene,uv-step_uv*2.).rgb+texture(scene,uv+step_uv*2.).rgb)*.09;
	float bright = dash(a,r,59.,0.);
	float fine = dash(1.-a,r,101.,.078);
	float ink = dash(a,r,37.,-.057);
	rgb *= 1.-(.095+.30*ink)*w;
	rgb = mix(rgb,vec3(1.,.97,.76),w*(.80*bright+.37*fine));
	COLOR = vec4(rgb,1.);
}
