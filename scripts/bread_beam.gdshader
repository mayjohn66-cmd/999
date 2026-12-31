shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
global uniform float plaza_time;     // 광장이 멈추면 같이 멈추는 시계 (main.gd)
// 하늘에서 내려꽂히는 황금빛 기둥. 가운데는 하얗게 타고 가장자리는 금빛으로 흐려진다.
uniform float power = 1.;
uniform bool laser = false;
uniform vec3 tint : source_color = vec3(1.,.74,.16);
uniform bool behind = false;         // 안에 든 것을 가리지 않게 먼 쪽 벽만 그린다 (꽂힌 채 빛나는 바게트)

void fragment() {
	if (behind && FRONT_FACING) {
		discard;
	}
	float core = abs(dot(normalize(NORMAL),VIEW));
	float streak = .90+.10*sin(UV.y*70.+plaza_time*46.)*sin(UV.x*44.);
	float fade = smoothstep(0.,.18,UV.y);              // 하늘 끝은 옅게
	ALBEDO = mix(tint,vec3(1.,.97,.80),smoothstep(.72,1.,core)*.9)*streak;
	ALPHA = clamp(smoothstep(.02,.62,core)*fade*power*.80,0.,1.);
	if (laser) {
		// 굵기가 다른 두 겹의 빔에서 아래로 흐르는 짧은 밝은 마디.
		float dash = smoothstep(.81,1.,cos(UV.y*88.-plaza_time*11.));
		float needle = smoothstep(.89,.995,core);
		ALBEDO = mix(vec3(1.,.052,.018),vec3(1.,.94,.63),needle*(.56+.44*dash));
		ALPHA = fade*power*mix(.24,.98,smoothstep(.26,.86,core));
	}
}
