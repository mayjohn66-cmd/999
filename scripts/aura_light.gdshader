shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float power;
uniform float beat;
uniform vec2 lean;

void vertex() {
	float h = 1.-UV.y;
	VERTEX.xz *= 1.+.078*sin(h*TAU*1.5-beat*TAU);
	VERTEX.xz += h*lean;
}

// 한쪽 끝이 뾰족하게 풀리는 금빛 리본. 빵 앞에서는 폭을 좁혀 표면을 남긴다.
void fragment() {
	float h = 1.-UV.y;
	float a = UV.x*TAU;
	float cycle = h*1.84+UV.x-.70*beat+.052*sin(a*2.+beat*TAU);
	float d = abs(fract(cycle)-.5);
	float px = clamp(fwidth(cycle)*.60,.0008,.022);
	float sweep = smoothstep(.0,.82,.5+.5*sin(a-h*5.4+beat*TAU));
	float band = (.009+.035*sweep)*(FRONT_FACING ? .72 : 1.);
	float stripe = 1.-smoothstep(band-px,band+px,d);
	float edge = 1.-smoothstep(band+.006-px,band+.006+px,d);
	float hair = (1.-smoothstep(.003,.003+px,abs(d-band-.029)))*sweep;
	float gleam = (1.-smoothstep(0.,.11,d))*(.21+.26*sweep);
	float fade = smoothstep(.0,.09,h)*(1.-smoothstep(.72,1.,h));
	float beam = 0.;
	if (!FRONT_FACING) {
		float slot = pow(.5+.5*sin(13.*a+beat*1.2+.24*sin(7.*a)),9.);
		float streak = pow(.5+.5*sin(23.*a-beat*1.5),13.);
		float high = .56+.22*sin(a*5.-2.*beat)+.13*cos(a*7.+beat);
		beam = (.18+.38*slot+.25*streak)*(1.-smoothstep(.025,high,h));
	}
	vec3 fire = mix(vec3(1.,.33,.025),vec3(1.,.77,.08),sweep);
	vec3 gold = mix(fire,vec3(1.,1.,.84),1.-smoothstep(0.,band,d));
	ALBEDO = mix(vec3(1.,.71,.10),vec3(1.,.91,.42),beam);
	ALBEDO = mix(ALBEDO,vec3(.94,.33,.048),edge);
	ALBEDO = mix(ALBEDO,gold,stripe);
	ALBEDO = mix(ALBEDO,vec3(1.,1.,.86),hair);
	float arc = max(max(gleam,.72*hair),edge*(.48+.49*sweep));
	ALPHA = max(beam,arc*fade)*power;
}
