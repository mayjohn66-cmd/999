shader_type canvas_item;
// 이웃의 초상화: 종이를 오려 붙인 것처럼 흰 테를 두르고, 뒤로 먹 그림자를 떨어뜨린다.
// 머리카락 끝은 1픽셀밖에 안 되므로, 테를 재는 자리를 촘촘히 두르고 옅은 끝까지 그림으로 친다. 그래야 테가 갈라지지 않는다.
render_mode unshaded;
uniform float wide = 6.0;                      // 테의 두께 (그림의 픽셀)
uniform vec2 drop = vec2(-10.0, -8.0);         // 그림자가 물러난 만큼
uniform vec4 rim : source_color = vec4(0.976, 0.965, 0.925, 1.0);
uniform vec4 ink : source_color = vec4(0.055, 0.055, 0.071, 1.0);
const float TURN = 6.2831853;

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	if (art.a < 0.996) {
		float paper = textureLod(TEXTURE, UV, 1.0).a;
		for (int i = 0; i < 28; i++) {
			float a = float(i) * TURN / 28.0;
			paper = max(paper, textureLod(TEXTURE, UV + vec2(cos(a), sin(a)) * wide * px, 1.0).a);
		}
		for (int i = 0; i < 14; i++) {
			float a = (float(i) + 0.5) * TURN / 14.0;
			paper = max(paper, textureLod(TEXTURE, UV + vec2(cos(a), sin(a)) * wide * 0.55 * px, 1.0).a);
		}
		vec2 at = UV + drop * px;
		float shade = textureLod(TEXTURE, at, 2.0).a;
		for (int i = 0; i < 16; i++) {
			float a = float(i) * TURN / 16.0;
			shade = max(shade, textureLod(TEXTURE, at + vec2(cos(a), sin(a)) * wide * 0.8 * px, 2.0).a);
		}
		vec4 back = mix(vec4(ink.rgb, 0.42 * smoothstep(0.05, 0.22, shade)), rim, smoothstep(0.08, 0.27, paper));
		art = mix(back, vec4(art.rgb, 1.0), art.a);
	}
	COLOR = art;
}
