shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// 본관 지붕 너머의 큰 무지개. UV.x = 왼발(0)에서 오른발(1), UV.y = 안쪽(0)에서 바깥쪽(1)
uniform float amount = 0.;                  // 진하기
uniform float grow = 1.;                    // 양쪽 발에서 꼭대기까지 자란 정도

const vec3 BANDS[6] = {vec3(.74,.64,1.),vec3(.50,.79,1.),vec3(.56,.92,.68),vec3(1.,.94,.52),vec3(1.,.74,.47),vec3(1.,.54,.63)};

void fragment() {
	float along = abs(UV.x-.5)*2.;
	float v = clamp((UV.y-.05)/.90,0.,.9999)*6.;
	int k = int(v);
	float soft = clamp(fwidth(v)*.8+.05,0.,.5);
	vec3 c = mix(BANDS[k],BANDS[min(k+1,5)],smoothstep(1.-soft,1.,fract(v))*.5);
	c = mix(c,BANDS[max(k-1,0)],smoothstep(soft,0.,fract(v))*.5);
	float edge = smoothstep(0.,.05+soft*.05,UV.y)*smoothstep(1.,.95-soft*.05,UV.y);
	float head = 1.-grow*1.15;
	float on = smoothstep(head,head+.15,along);
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
	ALPHA = edge*on*amount*(1.-smoothstep(.86,1.,along));
}
