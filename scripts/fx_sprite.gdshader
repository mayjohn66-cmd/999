shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// 늘 카메라를 보는 작은 그림. INSTANCE_CUSTOM = (크기, 돌린 각도, 투명도, 그림 번호)
uniform sampler2D sheet : source_color, filter_linear_mipmap;
varying vec4 paint;

void vertex() {
	float a = INSTANCE_CUSTOM.y;
	vec2 p = VERTEX.xy*INSTANCE_CUSTOM.x;
	p = vec2(p.x*cos(a)-p.y*sin(a),p.x*sin(a)+p.y*cos(a));
	MODELVIEW_MATRIX = VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
	VERTEX = vec3(p,0.);
	float cell = INSTANCE_CUSTOM.w;
	UV = (UV+vec2(mod(cell,4.),floor(cell/4.+.001)))*vec2(.25,.5);
	paint = vec4(COLOR.rgb,INSTANCE_CUSTOM.z);
}

void fragment() {
	vec4 t = texture(sheet,UV);
	ALBEDO = t.rgb*mix(vec3(1.),paint.rgb,smoothstep(.30,.80,t.r));
	ALPHA = t.a*paint.a;
}
