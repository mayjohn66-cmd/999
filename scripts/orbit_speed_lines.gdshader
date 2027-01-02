shader_type canvas_item;
render_mode unshaded;
global uniform float plaza_time;     // 광장이 멈추면 같이 멈추는 시계 (main.gd)

// CanvasLayer 아래의 전체 화면 ColorRect에 붙인다. strength가 0이면 완전히 투명하다.
uniform float strength : hint_range(0., 1.) = 0.;
uniform float view_aspect = 1.777778;
uniform vec2 focus = vec2(.5,.39);
uniform float clock = -1.; // 직접 값을 주면 일시정지 중에도 위상이 고정된다.
uniform vec4 ink : source_color = vec4(.91,.98,1.,.94);

float hash(float id) {
	return fract(sin(id*13.71+4.11)*438.71);
}

void fragment() {
	vec2 p = (UV-focus)*vec2(view_aspect,1.);
	float t = clock < 0. ? plaza_time : clock;
	float sector = (atan(p.y,p.x+.00001)/TAU+.5)*124.;
	float id = floor(sector);
	float seed = hash(id);
	float u = fract(t*(2.4+seed*3.2)+hash(id+113.));
	// 기준점 근처는 비우고, 바깥으로 달려가는 쐐기만 남긴다.
	float radius = length(p);
	float tip = (.22+.30*hash(id+42.)+.34*u)/(.45+.55*strength);
	float spread = smoothstep(tip,tip+.36,radius);
	float width = (.032+.235*pow(seed,3.))*spread;
	float d = abs(fract(sector)-.5);
	float ray = 1.-smoothstep(width,width+.055,d);
	float fade = smoothstep(0.,.13,u)*(1.-smoothstep(.78,1.,u));
	float edge = smoothstep(.27,.51,max(abs(UV.x-.5),abs(UV.y-.5)));
	float alpha = spread*fade*ray*(.34+.66*seed)*(.4+.6*edge)+.13*edge*edge;
	COLOR = vec4(ink.rgb,ink.a*strength*min(1.,alpha));
}
