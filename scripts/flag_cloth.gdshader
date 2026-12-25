shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap, shadows_disabled;
// 백기: 깃대 쪽은 붙어 있고 끝으로 갈수록 펄럭인다.
uniform float time_now = 0.;
uniform float sway = 0.;
uniform bool flying = false;        // 깃대에 꽂아 둔 깃발: 스스로 펄럭인다
uniform vec3 color : source_color = vec3(.95,.975,1.);
varying float fold;

void vertex() {
	float u = VERTEX.x/.46;
	float now = flying ? TIME*.42 : time_now;
	fold = sin(u*8.-now*11.);
	VERTEX.z += fold*.045*u;
	VERTEX.y += (-.10*abs(sway)+.02*sin(u*5.-now*7.))*u;
	VERTEX.x *= 1.-.10*u*abs(fold);
}

void fragment() {
	ALBEDO = color*(.90+.08*fold);
	ROUGHNESS = .9;
}
