shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// 색종이. 튀어 올랐다가 공기에 잡혀 팔랑팔랑 떨어진다. 자리는 모두 여기서 계산한다.
// INSTANCE_CUSTOM = (방향, 멀리 가는 정도, 솟는 정도, 늦게 나오는 정도)
uniform float clock = -1.;
uniform float life = 4.6;
uniform float power = 7.;
uniform float reach = 6.;
varying float flash;

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	float t = max(0.,clock-s.w*.5);
	float a = s.x*6.2832;
	float k = (1.-exp(-2.4*t))/2.4;
	vec3 at = vec3(cos(a)*reach*(.25+s.y),power*(.55+s.z),sin(a)*reach*(.25+s.y))*k;
	at.y -= 1.05*max(0.,t-.25)*(.7+.6*fract(s.x*7.3));
	at.x += sin(t*2.6+s.x*40.)*.22;
	at.z += cos(t*2.2+s.y*30.)*.22;
	float r1 = t*(5.+5.*s.y)+s.x*20.;
	float r2 = t*(3.+4.*s.z)+s.y*20.;
	vec3 p = VERTEX;
	p = vec3(p.x*cos(r1)-p.y*sin(r1),p.x*sin(r1)+p.y*cos(r1),p.z);
	p = vec3(p.x,p.y*cos(r2)-p.z*sin(r2),p.y*sin(r2)+p.z*cos(r2));
	flash = .82+.30*abs(cos(r2));
	float on = step(.0001,t)*step(clock,life)*(1.-smoothstep(life*.72,life,t));
	VERTEX = p*on+at*step(.0001,on);
}

void fragment() {
	vec3 c = COLOR.rgb*flash;
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
}
