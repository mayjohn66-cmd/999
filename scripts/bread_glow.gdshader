shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform float beat;
// 잔향 빵가루 오오라: 꽂혀 있는 바게트의 겉을 덮는 황금빛. 가장자리가 더 밝고, 빛줄기가 밑에서 위로 훑고 올라간다.
// 빵 모델에는 법선이 없으므로, 길쭉한 축(x)에서 바깥으로 향하는 쪽을 법선으로 삼는다.
uniform float power = 0.;
uniform vec3 mid = vec3(0.);
uniform vec3 tint : source_color = vec3(1., .56, .14);
varying float along;
varying vec3 side;

void vertex() {
	along = (MODEL_MATRIX * vec4(VERTEX, 1.)).y;
	side = MODELVIEW_NORMAL_MATRIX * vec3(0., VERTEX.yz - mid.yz);
}

void fragment() {
	float rim = pow(1. - clamp(dot(normalize(side), VIEW), 0., 1.), 1.8);
	float sweep = smoothstep(.78, 1., cos(along * 1.14 - beat * TAU));
	ALBEDO = (tint * (.055 + .71 * rim) + vec3(1.,.69,.27)*.48*sweep) * power;
}
