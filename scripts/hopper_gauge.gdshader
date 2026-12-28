shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
// 살포기 머리 위의 빵통 게이지: 짙은 테를 두른 둥근 막대. part만큼 주황에서 금빛으로 차고, 얼마 안 남으면 붉게 깜빡인다.
global uniform float plaza_time;
uniform float part : hint_range(0.0, 1.0) = 1.0;
uniform float show : hint_range(0.0, 1.0) = 1.0;
const vec2 HALF = vec2(0.33, 0.065);       // 막대의 절반 크기(m). plaza_feeders.gd의 GAUGE와 같다

void vertex() {
	mat4 at = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = at;
}

float pill(vec2 p, vec2 half_size) {
	float r = half_size.y;
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * HALF * vec2(1.0, -1.0);
	float aa = max(fwidth(p.y), 0.0005);
	float body = 1.0 - smoothstep(-aa, aa, pill(p, HALF - 0.004));
	vec2 room = HALF - 0.021;
	float well = 1.0 - smoothstep(-aa, aa, pill(p, room));
	float edge = mix(-room.x, room.x, part);
	float fill = well * (1.0 - smoothstep(-aa, aa, p.x - edge)) * step(0.004, part);
	float low = 1.0 - smoothstep(0.22, 0.34, part);
	vec3 warm = mix(vec3(1.0, 0.52, 0.10), vec3(1.0, 0.84, 0.28), smoothstep(-room.x, room.x, p.x));
	vec3 red = vec3(1.0, 0.30, 0.22) * (0.80 + 0.20 * sin(plaza_time * 7.0));
	vec3 full = mix(warm, red, low);
	full += 0.16 * smoothstep(0.004, 0.022, p.y);            // 위쪽 윤기
	vec3 empty = mix(vec3(0.20, 0.22, 0.27), vec3(0.62, 0.15, 0.13), step(part, 0.004) * (0.55 + 0.45 * sin(plaza_time * 7.0)));
	vec3 color = mix(vec3(0.055, 0.055, 0.07), empty, well);
	ALBEDO = mix(color, full, fill);
	ALPHA = body * show * mix(0.92, 1.0, fill);
}
