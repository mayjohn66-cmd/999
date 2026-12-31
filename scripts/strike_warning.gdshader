shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// 착탄 위치에 세운 경고 표지. 화면을 돌려도 지면의 표식과 함께 움직인다.
uniform float beat;
uniform float opacity;

void vertex() {
	mat4 facing = mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX*facing*mat4(vec4(length(MODEL_MATRIX[0].xyz),0.,0.,0.),
		vec4(0.,length(MODEL_MATRIX[1].xyz),0.,0.),vec4(0.,0.,1.,0.),vec4(0.,0.,0.,1.));
}

void fragment() {
	vec2 p = (UV-.5)*2.;
	p.y += .13;
	float px = max(fwidth(p.x),.005);
	// 세 모서리를 짧게 둥글린 삼각형과 아래를 찍는 갈매기표.
	vec2 q = vec2(abs(p.x),p.y);
	float edge = max(q.y-.53, dot(q,vec2(.86,-.51))-.369);
	edge = max(edge,max(q.x-.735,-.635-q.y));
	float mask = 1.-smoothstep(.048,.048+px,edge);
	vec3 ink = vec3(.109,.074,.12);
	vec3 paint = mix(vec3(1.,.404,.025),vec3(1.,.877,.145),.53+.47*beat);
	vec3 c = mix(ink,vec3(1.,.96,.77),1.-smoothstep(-.015,.0,edge));
	c = mix(c,ink,1.-smoothstep(-.056,-.047,edge));
	c = mix(c,paint,1.-smoothstep(-.136,-.121,edge));
	float mark = max(q.x-.073+.039*q.y,abs(q.y+.022)-.204);
	mark = min(mark,length(p-vec2(0.,.296))-.078);
	c = mix(c,ink,1.-smoothstep(-px*.5,px*.5,mark));
	float arrow = max(q.x-.30,abs(q.y-.934-.047*beat+q.x*.56)-.063);
	c = mix(c,mix(paint,ink,smoothstep(0.,px,arrow)),step(.61,q.y));
	ALBEDO = c;
	ALPHA = max(mask,1.-smoothstep(.036,.036+px,arrow))*opacity;
}
