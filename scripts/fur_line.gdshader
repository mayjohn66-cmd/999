shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// 새들과 같은 굵기의 짙은 외곽선
uniform vec3 ink : source_color = vec3(.17,.13,.16);
uniform float width = .0075;
uniform bool stub_tail = false;      // 꼬리를 접은 햄스터: 꼬리 자리의 선은 몸속에 감춘다

void vertex() {
	vec3 rest = CUSTOM0.xyz;
	bool tail = (rest.z > .50 && rest.y < .25) || (rest.x < -.33 && rest.y < .21 && rest.z > -.21);
	VERTEX = stub_tail && tail ? vec3(0.,.34,.1) : VERTEX+NORMAL*width;
}

void fragment() {
	ALBEDO = ink;
}
