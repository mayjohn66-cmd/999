shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 tint : source_color = vec3(1.);
// 각 발의 중심 xz, 지면 높이, 구멍 반경. 취소/복구 시 반경이 0이다.
uniform vec4 pit0 = vec4(0.);
uniform vec4 pit1 = vec4(0.);
uniform vec4 pit2 = vec4(0.);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

bool cut_floor(vec4 pit) {
	vec2 d = world.xz - pit.xy;
	return world.y <= pit.z + .038 && dot(d,d) < pit.w * pit.w;
}

void fragment() {
	if ((pit0.w>0. && cut_floor(pit0)) || (pit1.w>0. && cut_floor(pit1)) || (pit2.w>0. && cut_floor(pit2))) {
		discard;
	}
	ALBEDO = (OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(1./2.2)) : COLOR.rgb) * tint;
}
