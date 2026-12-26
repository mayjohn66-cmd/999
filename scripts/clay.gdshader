shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;
// 도감 동물의 무광 점토. 색과 접힌 곳의 그늘은 정점 색에 들어 있다 (tools/build_collectors.py).
// 광장은 하늘빛과 햇빛을 더하면 1보다 밝고 톤매핑이 중간 색을 끌어올린다. 그만큼 낮춰야 칠한 색 그대로 보인다.
const float PLAZA_LIGHT = .79;

uniform vec4 wash : source_color = vec4(1.,1.,1.,0.);     // 임시 몸: 부리와 발만 남기고 이 색으로 물들인다

void fragment() {
	vec3 c = COLOR.rgb;
	float beak = smoothstep(.45,.70,(c.r-c.b)/max(c.r,.01))*smoothstep(.42,.62,c.r);
	c = mix(c,wash.rgb*mix(.72,1.08,sqrt(dot(c,vec3(.2126,.7152,.0722)))),wash.a*(1.-beak));
	float edge = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
	ALBEDO = c*PLAZA_LIGHT*(1.+.12*smoothstep(.55,1.,edge));
	ROUGHNESS = .55;
}
