shader_type canvas_item;
render_mode unshaded;
// 피버의 만화책 테두리: 가장자리로 갈수록 커지는 망점. 가운데는 비워 둔다.
uniform float amount = 0.;
uniform float rows = 46.;
uniform vec2 shape = vec2(1280.,720.);

const vec3 LEFT = vec3(1.,.56,.72);
const vec3 RIGHT = vec3(.42,.80,1.);
const vec3 UP = vec3(1.,.87,.42);
const vec3 DOWN = vec3(.56,.93,.78);

void fragment() {
	float ratio = shape.x/shape.y;
	vec2 p = UV*vec2(ratio,1.)*rows;
	p = vec2(p.x-p.y,p.x+p.y)*.70710678;    // 마름모로 엇갈린 점
	vec2 cell = floor(p)+.5;
	vec2 back = vec2(cell.x+cell.y,cell.y-cell.x)*.70710678/rows/vec2(ratio,1.);
	vec2 far = (back-.5)*2.;
	float rim = length(pow(abs(far),vec2(2.6)));
	float wide = smoothstep(.62,1.42,rim)*amount;
	float r = length(p-cell);
	float size = .62*sqrt(wide);
	float dotted = 1.-smoothstep(size-fwidth(r)*1.3,size,r);
	vec2 w = far*.5+.5;
	vec3 c = mix(mix(LEFT,RIGHT,w.x),mix(UP,DOWN,w.y),smoothstep(-.35,.35,abs(far.y)-abs(far.x)));
	COLOR = vec4(c,dotted*step(.0001,wide)*(.34+.40*wide));
}
