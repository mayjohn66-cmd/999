shader_type canvas_item;
// 새 동물 배너의 뒤: 멈춘 광장을 흐리고 어둡게 한다.
render_mode unshaded;
uniform sampler2D plaza : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount = 0.0;           // 0 맑다 ~ 1 다 덮었다
uniform float dark = 0.58;            // 얼마나 어둡게

void fragment() {
	vec3 ink = textureLod(plaza, SCREEN_UV, amount * 2.6).rgb;
	COLOR = vec4(mix(ink, vec3(0.078, 0.082, 0.098), dark * amount), 1.0);
}
