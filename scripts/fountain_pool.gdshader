shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
global uniform float plaza_time;     // 광장이 멈추면 같이 멈추는 시계 (main.gd)
// 분수대의 물낯 셋. UV는 가운데에서 잰 자리(벽이 1)이고, UV.x에 물낯의 번호가 4씩 더해져 있다: 0 수반, 1 가운데 접시, 2 위 접시.
uniform vec3 tint : source_color = vec3(1.0);

void fragment() {
	float pool = floor((UV.x+2.)*.25);
	vec2 at = vec2(UV.x-pool*4.,UV.y);
	float r = length(at);
	float a = atan(at.y,at.x);
	float hit = pool<.5 ? .635 : pool<1.5 ? .78 : .34;      // 위에서 넘친 물이 떨어지는 둘레
	float off = abs(r-hit);
	float wave = sin(off*(pool<.5 ? 40. : 26.)-plaza_time*5.2+sin(a*5.+plaza_time*.8)*.6);
	float ring = smoothstep(.45,.62,wave)*(1.-smoothstep(.12,.42,off));
	float bubble = .5+.5*sin(a*21.+plaza_time*6.3)*sin(a*8.-plaza_time*4.1);
	float foam = 1.-smoothstep(.0,.012,off-.026-.028*bubble);
	if (pool<.5) {                    // 꼭대기의 여덟 물줄기가 떨어지는 자리
		float turn = (fract(a*8./TAU)-.5)*TAU/8.;
		float drop = length(vec2(r-.835,turn*.835));
		float phase = floor(mod(a/TAU,1.)*8.)*.375;
		float impact = fract(plaza_time*2.6-3.2-phase+.80);
		float beat = sin(impact*PI);
		foam = max(foam,1.-smoothstep(.0,.010,drop-.036-.020*beat));
		ring = max(ring,smoothstep(.45,.62,cos(drop*64.-impact*TAU))*(1.-smoothstep(.05,.16,drop)));
	}
	float shore = smoothstep(.95,.965,r);
	vec3 c = mix(vec3(.39,.74,.85),vec3(.72,.92,.97),ring*.75);
	c = mix(c,vec3(.97,.995,1.),max(foam*.95,shore*.55));
	ALBEDO = (OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2)))*tint;
	ALPHA = clamp(.52+.30*ring+.5*foam+.3*shore,0.,1.);
}
