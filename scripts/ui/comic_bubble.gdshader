shader_type canvas_item;
// 말풍선: 모서리가 둥근 상자에 꼬리를 붙이고 먹선을 두른다. 뒤로 딱 떨어지는 먹 그림자가 있다.
render_mode unshaded;
uniform vec2 area = vec2(500.0, 200.0);
uniform vec4 box = vec4(12.0, 12.0, 400.0, 90.0);      // 왼쪽 위와 크기
uniform vec2 root_a = vec2(90.0, 98.0);                // 꼬리의 뿌리 둘과 끝
uniform vec2 root_b = vec2(124.0, 98.0);
uniform vec2 tip = vec2(140.0, 130.0);
uniform vec2 drop = vec2(8.0, 9.0);
const float LINE = 4.0;
const float ROUND = 24.0;
const vec3 INK = vec3(0.055, 0.055, 0.071);

float edge(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

float cross_(vec2 a, vec2 b) {
	return a.x * b.y - a.y * b.x;
}

float shape(vec2 p) {
	vec2 q = abs(p - box.xy - box.zw * 0.5) - box.zw * 0.5 + ROUND;
	float round_ = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - ROUND;
	float tail = min(edge(p, root_a, root_b), min(edge(p, root_b, tip), edge(p, tip, root_a)));
	float a = cross_(root_b - root_a, p - root_a), b = cross_(tip - root_b, p - root_b), c = cross_(root_a - tip, p - tip);
	if ((a >= 0.0 && b >= 0.0 && c >= 0.0) || (a <= 0.0 && b <= 0.0 && c <= 0.0)) {
		tail = -tail;
	}
	return min(round_, tail);
}

void fragment() {
	vec2 p = UV * area;
	float e = max(fwidth(p.x), fwidth(p.y)) * 0.6;
	float body = shape(p);
	float shade = shape(p - drop);
	vec4 ink = vec4(INK, smoothstep(e, -e, shade));
	ink = mix(ink, vec4(INK, 1.0), smoothstep(e, -e, body));
	COLOR = mix(ink, vec4(1.0), smoothstep(-LINE + e, -LINE - e, body));
}
