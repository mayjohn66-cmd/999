shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
global uniform float plaza_time;     // 광장이 멈추면 같이 멈추는 시계 (main.gd)
// 그림을 입힌 천. 위쪽에 매달려 아래로 갈수록 흔들린다. roll 0이면 봉에 말려 있고 1이면 다 펼친 모양.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform float sway = .06;
uniform float pace = 1.4;
uniform float roll : hint_range(0.,1.) = 1.;
uniform float tall = 1.;
varying float fold;

void vertex() {
	float down = UV.y*roll;
	VERTEX.y = -down*tall;
	fold = sin(down*7.-plaza_time*pace*2.1+UV.x*2.2);
	VERTEX.z += (fold*sway+sin(plaza_time*pace*.7+down*2.)*sway*.8)*down*roll;
	VERTEX.x += sin(plaza_time*pace*.9+down*2.6)*sway*.5*down*roll;
}

void fragment() {
	vec4 t = texture(paint,vec2(UV.x,UV.y*roll));
	vec3 c = t.rgb*(.955+.045*fold);
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
	ALPHA_SCISSOR_THRESHOLD = .5;
	ALPHA = t.a;
}
