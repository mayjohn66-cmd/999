shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap, shadows_disabled;
global uniform float plaza_time;     // 광장이 멈추면 같이 멈추는 시계 (main.gd)
// 백기: 깃대 쪽은 붙어 있고 끝으로 갈수록 펄럭인다.
uniform float time_now = 0.;
uniform float sway = 0.;
uniform float limp = 0.;            // 1이면 힘없이 축 늘어진다
uniform bool flying = false;        // 깃대에 꽂아 둔 깃발: 스스로 펄럭인다
uniform vec3 color : source_color = vec3(.95,.975,1.);
varying float fold;

void vertex() {
	float u = VERTEX.x/.46;
	float now = flying ? plaza_time*.42 : time_now;
	now *= 1.-.55*limp;
	fold = sin(u*8.-now*11.);
	VERTEX.z += fold*.045*u;
	VERTEX.y += (-.10*abs(sway)+.02*sin(u*5.-now*7.))*u;
	VERTEX.y -= limp*(.15+.05*sin(now*3.1))*u*u;
	VERTEX.x *= (1.-.10*u*abs(fold))*(1.-.16*limp*u);
}

void fragment() {
	// 흰 건물 앞에서도 또렷하게 먹선을 두른다
	vec2 edge = min(UV,1.-UV)*vec2(.46,.32);
	float line = smoothstep(.0055,.0085,min(edge.x,edge.y));
	ALBEDO = mix(vec3(.012,.014,.022),color*(.90+.08*fold),flying ? 1. : line);
	ROUGHNESS = .9;
}
