shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// 바닥으로 퍼지는 휘파람 소리 고리. INSTANCE_CUSTOM = (퍼진 정도 0~1, 투명도, 굵기, -)
varying vec4 paint;
varying float thick;

void vertex() {
	paint = vec4(COLOR.rgb,INSTANCE_CUSTOM.y);
	thick = INSTANCE_CUSTOM.z;
}

void fragment() {
	float r = length(UV-.5)*2.;
	float soft = fwidth(r)*1.4;
	float band = smoothstep(1.-thick-soft,1.-thick,r)*(1.-smoothstep(1.-soft,1.,r));
	float glow = smoothstep(1.-thick*7.,1.-thick,r)*(1.-smoothstep(1.-thick,1.,r));
	ALBEDO = mix(paint.rgb,vec3(1.),smoothstep(1.-thick*.45,1.-thick*.2,r)*.55);
	ALPHA = max(band,glow*.42)*paint.a;
}
