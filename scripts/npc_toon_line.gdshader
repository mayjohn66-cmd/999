shader_type spatial;
render_mode unshaded, shadows_disabled;
// 앞뒤를 뒤집은 외곽선 메쉬(Baker_Line)를 부풀린다. 멀리서도 끊기지 않게 굵기를 화면 픽셀로 붙잡는다.
// NORMAL = 부푸는 방향, UV = 선 색이 있는 텍스처 칸, UV2.x = 굵기 배율
#include "res://scripts/true_color.gdshaderinc"
uniform sampler2D art : source_color, filter_linear, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float width = 0.0019;                // 모델 기준 미터
uniform vec2 px = vec2(0.8, 3.0);            // 세로 720 화면에서의 최소 · 최대 픽셀

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	float lens = abs(PROJECTION_MATRIX[1][1]);  // 호환 렌더러는 화면을 뒤집어 그려서 음수로 들어온다
	float seen = width * length(MODEL_MATRIX[1].xyz) * lens * VIEWPORT_SIZE.y * 0.5 / max(clip.w, 0.01);
	vec2 limit = px * VIEWPORT_SIZE.y / 720.0;
	VERTEX += NORMAL * width * UV2.x * clamp(seen, limit.x, limit.y) / max(seen, 0.0001);
}

void fragment() {
	ALBEDO = true_color(texture(art, UV).rgb * tint);
}
