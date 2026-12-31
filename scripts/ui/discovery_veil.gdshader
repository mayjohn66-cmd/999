shader_type canvas_item;
// 발견 팝업과 스킬 개조 카드의 뒤: 멈춘 광장을 흐리고 어둡게 하고, 카드 뒤에서 황금빛이 번진다. 희귀한 손님은 빛살이 천천히 돈다.
render_mode unshaded;
uniform sampler2D plaza : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount = 0.0;           // 0 맑다 ~ 1 다 덮었다
uniform float rare = 0.0;
uniform float dark = 0.55;             // 얼마나 어둡게
uniform float spin = 0.0;             // 빛살이 돈 각도
uniform vec2 area = vec2(1280.0, 720.0);

void fragment() {
	vec3 ink = textureLod(plaza, SCREEN_UV, amount * 2.6).rgb;
	ink = mix(ink, vec3(0.047, 0.071, 0.110), dark * amount);
	vec2 off = (UV - 0.5) * area / vec2(1.12, 1.0);
	float far = length(off);
	float halo = exp(-pow(max(far - 190.0, 0.0) / 150.0, 1.35));
	float turn = atan(off.y, off.x) + spin;
	float ray = smoothstep(0.15, 0.85, 0.5 + 0.5 * cos(turn * 14.0)) * smoothstep(640.0, 250.0, far);
	vec3 gold = mix(vec3(1.0, 0.86, 0.56), vec3(1.0, 0.76, 0.26), rare);
	ink += gold * amount * (halo * mix(0.30, 0.46, rare) + ray * 0.30 * rare);
	COLOR = vec4(ink, 1.0);
}
