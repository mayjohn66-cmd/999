shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
// 본관 현관과 정류장의 유리: 뒤가 비치고, 비스듬한 하늘빛이 걷는 대로 미끄러진다.
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	float u = (at.x+at.z)*.72-at.y*.55-CAMERA_POSITION_WORLD.x*.10+CAMERA_POSITION_WORLD.z*.05;
	float s = fract(u);
	float band = smoothstep(.10,.13,s)*(1.-smoothstep(.27,.30,s))+smoothstep(.36,.38,s)*(1.-smoothstep(.42,.44,s));
	vec3 c = mix(vec3(.60,.82,.90),vec3(.94,.99,1.),band)*tint;
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
	ALPHA = mix(.22,.50,band);
}
