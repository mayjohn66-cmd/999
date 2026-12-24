shader_type spatial;
render_mode unshaded, shadows_disabled;
// tools/npc_baker 미리보기의 툰 셰이딩. 정점 값은 거기서 "게임 툰 셰이더용"으로 내보낸 GLB에 들어 있다.
// COLOR.rgb = 그늘에서 곱할 색, UV2.x = 그늘이 지기 쉬운 정도
// art의 알파 = 늘 그늘인 자리(kit/cast.js). 1이면 밝은 데, 0.5면 그늘. 불투명한 텍스처에는 없다
#include "res://scripts/true_color.gdshaderinc"
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 sun = vec3(-0.35, 0.67, 0.66);  // 해가 있는 쪽. main.gd의 _sun 각도와 같다
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 shade;
varying vec3 dir;
varying float bias;

void vertex() {
	shade = COLOR.rgb;
	bias = UV2.x;
	dir = MODEL_NORMAL_MATRIX * NORMAL;
}

// 경계 한 줄만 화면 픽셀 폭만큼 부드럽게
float band(float edge, float x) {
	float w = max(fwidth(x) * 0.8, 0.004);
	return smoothstep(edge - w, edge + w, x);
}

void fragment() {
	float h = dot(normalize(dir), normalize(sun)) * 0.5 + 0.5 - bias;
	vec3 deep = shade * pow(mix(vec3(1.0), pow(shade, vec3(2.2)), 0.45), vec3(1.0 / 2.2));
	vec4 paint = texture(art, UV);
	float lit = min(band(0.52, h), band(0.5, paint.a * 2.0 - 1.0));
	vec3 light = mix(mix(deep, shade, band(0.27, h)), vec3(1.0), lit);
	ALBEDO = true_color(paint.rgb * light * tint);
}
