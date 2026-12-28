shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 호출기의 투명 덮개. 가장자리로 갈수록 뽀얗고, 볼록한 곳에 만화처럼 또렷한 빛줄기가 두 줄 비친다.
uniform vec3 tint : source_color = vec3(.86,.95,1.);

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	float face = abs(dot(NORMAL,VIEW));
	float edge = pow(1.-face,1.6);
	float slant = spot.x+spot.y*.55;
	float shine = smoothstep(.050,.056,slant)*(1.-smoothstep(.098,.104,slant))+.7*smoothstep(.116,.120,slant)*(1.-smoothstep(.132,.136,slant));
	vec3 c = mix(tint,vec3(1.),shine);
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
	ALPHA = clamp(.13+.62*edge+.38*shine*(.35+.65*face),0.,.92);
}
