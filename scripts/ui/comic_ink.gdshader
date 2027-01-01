shader_type canvas_item;
// 작은 무대에서 그린 3D 모델을 만화 컷에 붙인다: 둘레에 굵은 먹선을 두르고, 고르지 않은 컷은 슬레이트 한 색으로 가라앉힌다.
render_mode unshaded;
// 무대의 빈 자리가 검은색이므로(photo_studio.booth의 back) 그림의 색에는 이미 투명도가 곱해져 있다.
uniform float wide = 4.0;              // 먹선의 굵기 (무대 그림의 픽셀)
uniform float hot = 1.0;               // 0 슬레이트 ~ 1 제 색
varying vec4 tint;                     // 컷이 찍히거나 어두워질 때의 투명도와 밝기
const float TURN = 6.2831853;
const vec3 INK = vec3(0.067, 0.067, 0.067);

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	float ink = art.a;
	if (ink < 0.999) {
		for (int i = 0; i < 16; i++) {
			float a = float(i) * TURN / 16.0;
			vec2 way = vec2(cos(a), sin(a)) * TEXTURE_PIXEL_SIZE * wide;
			ink = max(ink, max(texture(TEXTURE, UV + way).a, texture(TEXTURE, UV + way * 0.55).a));
		}
	}
	float light = dot(art.rgb / max(art.a, 0.001), vec3(0.299, 0.587, 0.114));
	vec3 slate = mix(vec3(0.20, 0.255, 0.333), vec3(0.580, 0.639, 0.722), smoothstep(0.05, 0.55, light));
	slate = mix(slate, vec3(0.945, 0.961, 0.976), smoothstep(0.50, 0.95, light)) * art.a;
	COLOR = vec4(mix(slate, art.rgb, hot) + INK * (1.0 - art.a), smoothstep(0.15, 0.75, ink)) * tint;
}
