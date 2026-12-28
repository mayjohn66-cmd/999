shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 하늘에서 떨어지는 바게트를 감싸는 황금 불꽃. UV.y는 0이 코, 1이 꼬리 끝. 바게트가 보이게 가운데는 비친다.
global uniform float plaza_time;
uniform float power = 1.;
uniform vec3 hot : source_color = vec3(1., .97, .74);
uniform vec3 gold : source_color = vec3(1., .78, .16);
uniform vec3 ember : source_color = vec3(1., .46, .10);

void fragment() {
	float v = UV.y;
	float a = UV.x * TAU;
	float wave = sin(a * 5. + plaza_time * 9.) * .6 + sin(a * 9. - plaza_time * 15. + v * 9.) * .4;
	float lick = .5 + .5 * sin(v * 30. - plaza_time * 58. + wave * 2.2);
	float rim = abs(dot(normalize(NORMAL), VIEW));
	float heat = (1. - v) * 1.15 + lick * .5 - .34 + (.35 - rim) * .5;
	float body = smoothstep(.055, .10, v) * (1. - smoothstep(.47, .60, v));      // 바게트가 들어 있는 만큼
	float clear = mix(1., FRONT_FACING ? .05 : .55, smoothstep(.28, .62, rim) * body);
	ALBEDO = mix(mix(ember, gold, smoothstep(.42, .52, heat)), hot, smoothstep(.92, 1.02, heat));
	ALPHA = smoothstep(.20, .28, heat) * clear * power * .92;
}
