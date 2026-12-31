shader_type canvas_item;
// 이웃의 초상화: 흰 테를 얇게 두르고 뒤로 딱 떨어지는 먹 그림자를 드리운다. 컷의 먹선 밖으로는 나가지 않는다.
// 머리카락 끝은 1픽셀밖에 안 되므로, 테를 재는 자리를 촘촘히 두르고 옅은 끝까지 그림으로 친다. 그래야 테가 갈라지지 않는다.
render_mode unshaded;
uniform vec3 side[4];
uniform float inset = 4.0;
uniform float wide = 2.6;                      // 테의 두께 (그림의 픽셀)
uniform vec2 drop = vec2(-9.0, -7.0);          // 그림자가 물러난 만큼
const float TURN = 6.2831853;
const vec3 INK = vec3(0.055, 0.055, 0.071);
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	if (art.a < 0.996) {
		float paper = art.a;
		float shade = textureLod(TEXTURE, UV + drop * px, 0.5).a;
		for (int i = 0; i < 20; i++) {
			float a = float(i) * TURN / 20.0;
			vec2 way = vec2(cos(a), sin(a)) * px;
			paper = max(paper, textureLod(TEXTURE, UV + way * wide, 0.5).a);
			shade = max(shade, textureLod(TEXTURE, UV + drop * px + way * (wide + 1.0), 0.5).a);
		}
		vec4 back = mix(vec4(INK, smoothstep(0.25, 0.60, shade)), vec4(1.0, 0.992, 0.968, 1.0), smoothstep(0.20, 0.55, paper));
		art = vec4(mix(back.rgb, art.rgb, art.a), max(back.a, art.a));
	}
	float deep_in = 1e5;
	for (int i = 0; i < 4; i++) {
		deep_in = min(deep_in, dot(side[i].xy, at) - side[i].z);
	}
	float e = max(fwidth(at.x), fwidth(at.y)) * 0.6;
	COLOR = vec4(art.rgb, art.a * smoothstep(inset - e, inset + e, deep_in));
}
