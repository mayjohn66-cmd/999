shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float power;
uniform float beat;

float stroke(float distance_, float radius, float px) {
	return 1.-smoothstep(radius-px,radius+px,distance_);
}

// 오목하게 모이는 두 줄의 낟알. 줄기 여섯 개 사이에 별을 한 개씩 남긴다.
float grain(vec2 p) {
	float x = abs(p.x);
	float y = p.y-.016;
	return length(vec2((x-.037-y*.66)*.96,y*.54))-.019;
}

void fragment() {
	vec2 p = (UV-.5)*2.;
	float r = length(p);
	float a = atan(p.y,p.x+.00001);
	float px = clamp(fwidth(r)*.66,.001,.026);
	float turn = a/TAU*6.+beat*.065;
	float arc = abs(fract(turn)-.5);
	float crown = .823+.025*cos(arc*TAU);
	vec2 ear = vec2(r-crown, (fract(arc*8.)-.5)*.115);
	float wheat = min(grain(ear),abs(ear.x)-.006);
	float end = 1.-smoothstep(.37,.43,arc);
	float star = abs(r-.807)+abs(arc-.5)*.91;
	float outer = abs(r-.93);
	float inner = abs(r-.71);
	float line = max(stroke(inner,.006,px),stroke(outer,.009,px));
	float motif = max(stroke(wheat,.001,px)*end,stroke(star,.044,px));
	float edge = max(stroke(wheat,.007,px)*end,stroke(star,.055,px));
	edge = max(edge,max(stroke(inner,.014,px),stroke(outer,.019,px)));
	float pulse = fract(beat);
	float wave = .20+.77*(1.-pow(1.-pulse,1.9));
	float sweep = (1.-smoothstep(.18,.98,pulse))*smoothstep(.0,.14,pulse);
	float band = stroke(abs(r-wave),.017,px)*sweep;
	float ember = 1.-smoothstep(.0,.099,abs(r-wave));
	float pool = (1.-smoothstep(.26,.94,r))*.24+.32*ember*sweep;
	float gold = (.78+.22*cos(beat*TAU-r*4.))*(1.-smoothstep(.094,.15,abs(r-.815)));
	float gleam = pow(max(0.,cos(a*3.-beat*TAU)),6.);
	vec3 amber = vec3(.98,.35,.045);
	vec3 light = mix(vec3(1.,.78,.12),vec3(1.,1.,.85),.56+.44*gleam);
	vec3 color = mix(vec3(1.,.63,.065),amber,gold);
	color = mix(color,vec3(.74,.22,.018),edge);
	color = mix(color,light,max(line,motif));
	ALBEDO = mix(color,vec3(1.,1.,.72),band);
	ALPHA = max(max(pool,.54*gold),max(.92*max(line,motif),max(.76*edge,band)))*power;
}
