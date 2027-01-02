shader_type spatial;
render_mode unshaded, cull_disabled;
global uniform float plaza_time;     // 광장이 멈추면 같이 멈추는 시계 (main.gd)
// 가로수: 정점 색은 광장과 같고, 잎은 바람에 살랑인다.
// 지상에서는 눈앞의 잎만 비킨다. 수관을 통과하는 시점에서는 가까운 나무만 잠시 걷어 낸다.
uniform vec3 tint : source_color = vec3(1.0);
varying float through_crown;

void vertex() {
	vec2 at = MODEL_MATRIX[3].xz;
	vec3 eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	through_crown = smoothstep(1.77,2.35,eye.y)*(1.-smoothstep(5.,9.,eye.y))
		*(1.-smoothstep(1.85,2.65,length(eye.xz)));
	// 광장 가로수의 로컬 원점은 밑동이다. 기울어진 만큼 뿌리는 반대로 돌려 흙에 붙인다.
	if (VERTEX.y < 1.45) {
		vec3 upright = normalize(vec3(MODEL_MATRIX[0].y, MODEL_MATRIX[1].y, MODEL_MATRIX[2].y));
		vec3 axis = cross(vec3(0.,1.,0.), upright);
		vec3 step1 = cross(axis, VERTEX);
		vec3 correction = step1 + cross(axis, step1) / max(.01, 1. + upright.y);
		VERTEX += correction * (1. - smoothstep(.24, 1.45, VERTEX.y));
	}
	float up = max(0.,VERTEX.y-1.);
	float now = plaza_time*1.15+at.x*.61+at.y*.37;
	VERTEX.x += (sin(now)+.4*sin(now*2.3+VERTEX.z*1.7))*.017*up;
	VERTEX.z += cos(now*.83)*.012*up;
}

void fragment() {
	float gap = length(VERTEX);
	float obscured = (COLOR.g>COLOR.r) ? 1.-smoothstep(1.25,1.8,gap) : 0.;
	float fade = max(obscured,through_crown);
	if (fade>0.) {
		float grain = fract(52.9829189*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		if (1.-fade<=grain) { discard; }
	}
	ALBEDO = (OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(1.0/2.2)) : COLOR.rgb)*tint;
}
