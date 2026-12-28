shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
global uniform float plaza_time;     // 광장이 멈추면 같이 멈추는 시계 (main.gd)
// 축제 깃발. 줄에 매달린 위쪽은 그대로, 아래로 갈수록 바람에 들린다. INSTANCE_CUSTOM.x = 저마다의 박자
varying float lift;

void vertex() {
	float h = -VERTEX.y;
	float ph = INSTANCE_CUSTOM.x*6.283;
	lift = sin(plaza_time*2.7+ph)*.6+sin(plaza_time*4.3+ph*1.7)*.4;
	VERTEX.z += h*(.22*lift+.16);
	VERTEX.y += h*.05*abs(lift);
}

void fragment() {
	vec3 c = COLOR.rgb*(.95+.07*lift);
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
}
