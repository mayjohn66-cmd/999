shader_type canvas_item;
// 만화 판의 컷 하나. 사선으로 자른 사각형 안에 바탕색 · 망점 · 줄(가운데로 모이는 집중선이나 한쪽으로 흐르는 바람)을 깔고 굵은 먹선을 두른다.
render_mode unshaded;
uniform vec3 side[4];                  // 변마다 안쪽을 보는 방향과 거리. 안으로 몇 픽셀 들어왔는지 잰다
uniform vec4 area;                     // 이 그림이 놓인 자리 (왼쪽 위와 크기)
uniform vec4 tone : source_color = vec4(1.0, 0.88, 0.28, 1.0);
uniform vec4 pale : source_color = vec4(1.0, 0.96, 0.70, 1.0);     // 밝은 쪽: 줄과 한가운데
uniform vec4 deep : source_color = vec4(0.96, 0.70, 0.10, 1.0);    // 짙은 쪽: 망점
uniform vec2 focus = vec2(0.0);        // 줄이 모이는 자리
uniform float open = 150.0;            // 그 둘레에 비워 두는 만큼
uniform vec2 wind = vec2(0.0);         // 바람의 방향. (0, 0)이면 집중선이다
uniform float flow = 0.0;              // 바람이 지나온 거리
uniform float beat = 0.0;              // 정수가 바뀔 때마다 줄의 모양이 바뀐다
uniform float filled = 1.0;            // 0이면 아직 그리지 않은 칸: 옅은 연필 테두리만
uniform float hot = 0.0;               // 가리키는 중: 먹선 안쪽에 흰 테
uniform float dull = 0.0;              // 고르지 않은 칸: 잿빛
uniform float flash = 0.0;             // 막 찍힌 순간의 번쩍임
const float LINE = 4.5;
const vec3 INK = vec3(0.055, 0.055, 0.071);
const vec3 PAPER = vec3(1.0, 0.992, 0.968);

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	vec2 p = area.xy + UV * area.zw;
	float dot_ = max(fwidth(p.x), fwidth(p.y));          // 화면 한 점의 크기
	float deep_in = 1e5;
	for (int i = 0; i < 4; i++) {
		deep_in = min(deep_in, dot(side[i].xy, p) - side[i].z);
	}
	vec2 off = p - focus;
	float far = length(off);
	float out_ = smoothstep(open * 0.55, open * 2.6, far);
	vec3 ink = mix(mix(tone.rgb, pale.rgb, 0.55), tone.rgb, smoothstep(0.0, open * 1.25, far));
	// 망점: 가장자리로 갈수록 굵어진다
	const float PITCH = 11.0;
	vec2 cell = fract(mat2(vec2(0.906, 0.423), vec2(-0.423, 0.906)) * p / PITCH) - 0.5;
	float size = mix(1.1, 4.7, out_);
	ink = mix(ink, deep.rgb, smoothstep(size + dot_ * 0.7, size - dot_ * 0.7, length(cell) * PITCH) * mix(0.35, 0.85, out_));
	float line = 0.0;
	if (dot(wind, wind) < 0.01) {
		// 집중선
		float turn = (atan(off.y, off.x) / 6.2831853 + 0.5) * 72.0;
		float ray = floor(turn);
		float from = open * mix(0.95, 1.9, hash(ray + floor(beat) * 31.0));
		float wide = 0.44 * smoothstep(from, from + open * 2.2, far) * step(0.30, hash(ray * 3.7 + 1.0));
		float soft = 72.0 / (6.2831853 * max(far, 1.0)) * dot_ * 0.8;
		line = smoothstep(wide + soft, wide - soft, abs(fract(turn) - 0.5)) * step(0.004, wide) * 0.92;
	} else {
		// 바람: 굵기가 저마다 다른 줄이 한쪽으로 흐른다
		const float LANE = 15.0;
		float across = dot(p, vec2(-wind.y, wind.x)) / LANE;
		float lane = floor(across);
		float seed = hash(lane + 3.0);
		float along = dot(p, wind) / mix(260.0, 640.0, hash(lane + 7.0)) - flow * mix(0.6, 1.5, seed) + seed * 9.0;
		float part = fract(along);
		float wide = 0.5 * mix(0.25, 1.0, hash(lane * 1.3 + 2.0)) * smoothstep(0.0, 0.35, part) * smoothstep(1.0, 0.92, part);
		wide *= step(0.42, hash(lane * 1.7 + floor(along) * 5.3));
		line = smoothstep(wide + dot_ / LANE * 0.7, wide - dot_ / LANE * 0.7, abs(fract(across) - 0.5)) * step(0.004, wide) * 0.62;
	}
	ink = mix(ink, pale.rgb, line);
	ink = mix(ink, vec3(1.0), flash);
	ink = mix(ink, mix(vec3(dot(ink, vec3(0.299, 0.587, 0.114))), vec3(0.82, 0.81, 0.79), 0.45), dull);
	ink = mix(PAPER * 0.975, ink, filled);
	// 흰 테와 먹선
	float e = dot_ * 0.6;
	float rim = LINE + 6.5 * hot;
	ink = mix(vec3(1.0), ink, mix(1.0, smoothstep(rim - e, rim + e, deep_in), step(0.01, hot)));
	vec3 frame = mix(PAPER * 0.80, INK, filled);
	float thick = mix(2.0, LINE, filled);
	ink = mix(frame, ink, smoothstep(thick - e, thick + e, deep_in));
	COLOR = vec4(ink, smoothstep(-e, e, deep_in));
}
