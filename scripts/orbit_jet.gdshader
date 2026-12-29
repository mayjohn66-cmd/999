shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

void fragment() {
	// CylinderMesh의 옆면은 UV 높이의 절반을 쓴다.
	float fuel = 2.*UV.y;
	float facing = max(dot(NORMAL,VIEW),0.);
	float core = facing*facing*fuel;
	ALBEDO = mix(vec3(.06,.54,1.),vec3(.94,1.,1.),smoothstep(.04,.76,core));
	ALPHA = min(1.,(core+.56)*fuel*1.35);
}
