shader_type canvas_item;
// 컷 안의 그림: 컷의 먹선 밖으로 나가는 곳을 잘라 낸다. 판이 기울거나 커져도 맞도록, 변은 화면에 놓인 자리로 받는다.
render_mode unshaded;
uniform vec3 side[4];
uniform float inset = 4.0;             // 먹선의 두께만큼 안쪽에서 자른다
uniform float dull = 0.0;              // 고르지 않은 칸: 잿빛
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float deep_in = 1e5;
	for (int i = 0; i < 4; i++) {
		deep_in = min(deep_in, dot(side[i].xy, at) - side[i].z);
	}
	float e = max(fwidth(at.x), fwidth(at.y)) * 0.6;
	vec4 ink = COLOR;
	ink.rgb = mix(ink.rgb, mix(vec3(dot(ink.rgb, vec3(0.299, 0.587, 0.114))), vec3(0.82, 0.81, 0.79), 0.45), dull);
	ink.a *= smoothstep(inset - e, inset + e, deep_in);
	COLOR = ink;
}
