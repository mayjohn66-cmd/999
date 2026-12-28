shader_type canvas_item;
// 이웃이 불쑥 끼어드는 만화 칸. 멈춘 광장을 흐리고 어둡게 하고, 왼쪽에서 비스듬한 색종이 칸이 휙 들어온다.
// 칸 안에는 얼굴 쪽으로 모이는 집중선과, 아래로 갈수록 굵어지는 망점이 있다.
render_mode unshaded;
uniform sampler2D plaza : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec4 tone : source_color = vec4(0.95, 0.49, 0.20, 1.0);
uniform float amount = 0.0;            // 뒤가 어두워진 만큼 0 ~ 1
uniform float slash = 0.0;             // 칸이 들어온 만큼 0 ~ 1 (살짝 넘쳤다가 돌아온다)
uniform float rush = 0.0;              // 막 들어온 순간의 바람 1 → 0
uniform float beat = 0.0;              // 집중선이 바뀌는 박자. 정수가 바뀔 때마다 다른 모양이 된다
uniform float edge = 440.0;            // 화면 가운데 높이에서 칸의 오른쪽 끝
uniform vec2 focus = vec2(250.0, 262.0);
uniform vec2 area = vec2(1280.0, 720.0);
const float LEAN = 0.16;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	vec2 p = UV * area;
	vec3 ink = textureLod(plaza, SCREEN_UV, amount * 2.4).rgb;
	ink = mix(ink, vec3(0.040, 0.050, 0.085), 0.72 * amount);
	// 바람: 가로로 지나가는 흰 줄
	float lane = floor(p.y / 7.0);
	float gust = step(0.84, hash(lane + floor(beat) * 13.0)) * smoothstep(0.0, 0.35, fract(p.x / area.x * 0.7 + hash(lane) - rush));
	ink = mix(ink, vec3(1.0), gust * rush * 0.55);

	float inside = mix(-190.0, edge, slash) + (area.y * 0.5 - p.y) * LEAN - p.x;
	// 칸이 드리운 그늘
	ink *= 1.0 - 0.55 * amount * smoothstep(-46.0, -6.0, inside);
	if (inside > -9.0) {
		vec3 paper = tone.rgb;
		// 얼굴 뒤는 조금 밝게
		vec2 off = p - focus;
		float far = length(off);
		paper = mix(paper, vec3(1.0), 0.30 * smoothstep(300.0, 60.0, far));
		// 집중선
		float turn = (atan(off.y, off.x) / 6.2831853 + 0.5) * 64.0;
		float ray = floor(turn);
		float from = mix(150.0, 330.0, hash(ray + floor(beat) * 31.0));
		float wide = 0.46 * smoothstep(from, from + 330.0, far) * step(0.22, hash(ray * 3.7 + 1.0));
		float soft = 64.0 / (6.2831853 * max(far, 1.0));
		paper = mix(paper, mix(tone.rgb, vec3(1.0), 0.72), smoothstep(wide + soft, wide - soft, abs(fract(turn) - 0.5)) * step(0.001, wide));
		// 망점
		vec2 grid = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * p / 12.0;
		float size = 0.47 * smoothstep(300.0, 620.0, p.y);
		paper = mix(paper, tone.rgb * 0.70, smoothstep(size + 0.05, size - 0.05, length(fract(grid) - 0.5)) * step(0.02, size));
		// 흰 테와 먹선
		paper = mix(vec3(0.976, 0.965, 0.925), paper, smoothstep(6.0, 7.5, inside));
		paper = mix(vec3(0.055, 0.055, 0.071), paper, smoothstep(-0.8, 0.7, inside));
		ink = mix(ink, paper, smoothstep(-9.0, -7.6, inside));
	}
	COLOR = vec4(ink, 1.0);
}
