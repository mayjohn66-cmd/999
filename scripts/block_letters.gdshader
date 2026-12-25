shader_type spatial;
render_mode unshaded, shadows_disabled;
// 간판의 볼록한 글자. 옆면만 어둡게 해서 두께가 보인다.
uniform vec3 tone = vec3(.13,.19,.28);
varying float side;

void vertex() {
	side = NORMAL.z>.5 ? 1. : (NORMAL.y>.4 ? 1.35 : .62);
}

void fragment() {
	vec3 c = tone*side;
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
}
