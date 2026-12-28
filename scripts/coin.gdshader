shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, shadows_disabled;
global uniform float plaza_time;     // 광장이 멈추면 같이 멈추는 시계 (main.gd)
// 동전과 지폐. 정점 색은 선형 값이고, 빛 한 줄기가 가끔 훑고 지나간다.
varying vec3 paint;
varying vec3 spot;

void vertex() {
	paint = COLOR.rgb;
	spot = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	float facing = clamp(dot(NORMAL,VIEW),0.0,1.0);
	float sweep = fract((spot.x+spot.y*1.7+spot.z*.6)*.9-plaza_time*.42);
	float glint = smoothstep(.0,.05,sweep)*(1.0-smoothstep(.05,.14,sweep));
	ALBEDO = paint*(.86+.14*facing);
	EMISSION = paint*(.16+.55*glint)+vec3(.10)*pow(facing,6.0);
	ROUGHNESS = 1.0;
}
