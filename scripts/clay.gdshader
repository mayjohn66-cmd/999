shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;
// 도감 동물의 무광 점토. 색과 접힌 곳의 그늘은 정점 색에 들어 있다 (tools/build_collectors.py).
// 광장은 하늘빛과 햇빛을 더하면 1보다 밝고 톤매핑이 중간 색을 끌어올린다. 그만큼 낮춰야 칠한 색 그대로 보인다.
const float PLAZA_LIGHT = .64;

void fragment() {
	float edge = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
	ALBEDO = COLOR.rgb*PLAZA_LIGHT*(1.+.12*smoothstep(.55,1.,edge));
	ROUGHNESS = .55;
}
