shader_type spatial;
render_mode cull_disabled, unshaded;

uniform vec2 wing;
uniform float sweep;
// 접히는 각도에 따라 반사광이 이동하는 태양전지.
void fragment() {
	vec2 grid = UV*vec2(4.,6.);
	vec2 cell = abs(fract(grid)-.5);
	vec2 aa = max(fwidth(grid),vec2(.001));
	vec2 edge = smoothstep(vec2(.47)-aa*.45,vec2(.47)+aa*.45,cell);
	float gap = max(max(edge.x,edge.y),smoothstep(.83,.83+aa.x,cell.x+cell.y));
	float line = 1.-smoothstep(.012,.012+aa.x,abs(cell.x-.26));
	float tilt = dot(NORMAL,normalize(vec3(-.3,.8,.54)));
	float glint = 1.-smoothstep(.0,.31,abs(UV.x*.46+UV.y-tilt*1.7));
	float tone = fract(dot(floor(grid),vec2(.37,.59)));
	vec3 blue = mix(vec3(.055,.13,.34),vec3(.12,.32,.65),.32+.43*tone+.18*UV.y);
	blue += vec3(.10,.21,.28)*glint+vec3(.035,.07,.10)*line;
	vec3 c = mix(blue,vec3(.49,.75,.85),gap*.81);
	// 양 끝에서 센서를 향해 차례로 들어오는 전류.
	float column = wing.y + mix(1.-UV.x,UV.x,step(0.,wing.x));
	float front = 3.4-sweep*3.8;
	float glow = exp(-abs(column-front)*3.8);
	c += vec3(.12,.6,.71)*glow*(.55+.45*max(line,gap));
	c += vec3(.24,.26,.17)*exp(-abs(column-front)*12.);
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
}
