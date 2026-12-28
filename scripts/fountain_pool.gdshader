shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
global uniform float plaza_time;     // 광장이 멈추면 같이 멈추는 시계 (main.gd)
// 분수대의 물낯. UV는 가운데에서 잰 자리(가장자리가 1), COLOR.r은 0 아래 수반, 1 위 접시.
uniform vec3 tint : source_color = vec3(1.0);

void fragment() {
	bool bowl = COLOR.r > .5;
	float r = length(UV);
	float a = atan(UV.y,UV.x);
	float hit = bowl ? .10 : .655;               // 물이 떨어지는 둘레
	float off = abs(r-hit);
	float wave = sin(off*(bowl ? 26. : 40.)-plaza_time*5.2+sin(a*5.+plaza_time*.8)*.6);
	float ring = smoothstep(.45,.62,wave)*(1.-smoothstep(.12,.42,off));
	float bubble = .5+.5*sin(a*21.+plaza_time*6.3)*sin(a*8.-plaza_time*4.1);
	float foam = 1.-smoothstep(.0,.012,off-.028-.030*bubble);
	float shore = smoothstep(.945,.96,r);
	vec3 c = mix(vec3(.39,.74,.85),vec3(.72,.92,.97),ring*.75);
	c = mix(c,vec3(.97,.995,1.),max(foam*.95,shore*.55));
	ALBEDO = (OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2)))*tint;
	ALPHA = clamp(.52+.30*ring+.5*foam+.3*shore,0.,1.);
}
