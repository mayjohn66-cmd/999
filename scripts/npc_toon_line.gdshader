shader_type spatial;
render_mode unshaded, shadows_disabled;
// 앞뒤를 뒤집은 외곽선 메쉬(Baker_Line)를 부풀린다. 멀리서도 끊기지 않게 굵기를 화면 픽셀로 붙잡는다.
// NORMAL = 부푸는 방향, UV = 선 색이 있는 텍스처 칸, UV2.x = 굵기 배율, UV2.y = 머리카락의 먹선이면 양쪽을 합친 배율(양수),
// 외곽선이면 0 ~ -1 = 멀리서 덜 굵어지는 정도(입과 눈처럼 오목한 곳은 굵어지면 선이 뒤집혀 비친다), -2 = 굵어지되 뒤로 물리는 받침선
#include "res://scripts/true_color.gdshaderinc"
uniform sampler2D art : source_color, filter_linear, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float width = 0.0023;                // 모델 기준 미터. 미리보기와 같은 굵기
uniform vec2 px = vec2(0.9, 5.0);            // 세로 720 화면에서의 최소 · 최대 픽셀
uniform float back = 0.003;                  // 가닥 가운데를 받치는 외곽선을 물리는 거리. 모델 기준 미터
uniform vec2 thin = vec2(0.75, 0.24);        // 먹선은 자리마다 굵기가 다르다: x 픽셀보다 가늘면 끊겨 보이므로 받치고, 제 굵기가 y에도 못 미치면 지운다

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	float lens = abs(PROJECTION_MATRIX[1][1]);  // 호환 렌더러는 화면을 뒤집어 그려서 음수로 들어온다
	float seen = width * length(MODEL_MATRIX[1].xyz) * lens * VIEWPORT_SIZE.y * 0.5 / max(clip.w, 0.01);
	float unit = VIEWPORT_SIZE.y / 720.0;
	float calm = UV2.y < -1.5 ? 0.0 : min(UV2.y, 0.0);
	float grow = clamp(seen, px.x * unit * (1.0 + calm), px.y * unit) / max(seen, 0.0001);
	float ink = UV2.y * seen;
	if (UV2.y > 0.0) grow = max(1.0, thin.x * unit / max(ink, 0.0001)) * smoothstep(thin.y * unit * 0.6, thin.y * unit * 1.4, ink);
	VERTEX += NORMAL * width * UV2.x * grow;
	// 굵어진 먹선이 둥근 머리에 파묻히지 않게 그만큼 카메라 쪽으로 당긴다
	vec3 eye = normalize((CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) * mat3(MODEL_MATRIX));
	if (UV2.y > 0.0 && grow > 1.0) VERTEX += eye * width * UV2.y * (grow - 1.0) * 0.7;
	// 가닥 가운데를 받치는 외곽선은 반대로 조금 물린다: 바로 밑의 겉면과 맞닿을 듯한 자리에서 점선처럼 새지 않고, 뒤가 트인 윤곽에만 남는다
	VERTEX -= eye * back * smoothstep(0.4, 1.0, -UV2.y);
}

void fragment() {
	ALBEDO = true_color(texture(art, UV).rgb * tint);
}
