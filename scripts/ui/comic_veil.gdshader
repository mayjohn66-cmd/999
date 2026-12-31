shader_type canvas_item;
// 만화 판 뒤의 광장: 흐리고 어둡게 가라앉힌다. 판이 날아드는 순간에는 가로로 바람이 지나간다.
render_mode unshaded;
uniform sampler2D plaza : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount = 0.0;            // 어두워진 만큼 0 ~ 1
uniform float rush = 0.0;              // 바람 1 → 0
uniform float beat = 0.0;              // 정수가 바뀔 때마다 바람의 자리가 바뀐다

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	vec3 ink = textureLod(plaza, SCREEN_UV, amount * 2.4).rgb;
	ink = mix(ink, vec3(0.055, 0.050, 0.060), 0.70 * amount);
	float lane = floor(UV.y * 103.0);
	float gust = step(0.84, hash(lane + floor(beat) * 13.0)) * smoothstep(0.0, 0.35, fract(UV.x * 0.7 + hash(lane) - rush));
	COLOR = vec4(mix(ink, vec3(1.0), gust * rush * 0.55), 1.0);
}
