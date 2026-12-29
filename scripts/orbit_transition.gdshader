shader_type canvas_item;
render_mode unshaded;

// 두 공간이 바뀌는 프레임은 따뜻한 흰색으로 가리고, 광장 쪽은 빛기둥을 남긴다.
uniform vec2 center;
uniform float strength;
uniform bool signal_beam;

void fragment(){
	vec2 p = (UV-center)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	float radius = length(p);
	float veil = strength*strength;
	float ray = exp(-abs(p.x)*19.)*(1.-smoothstep(0.,.09,p.y));
	float glare = exp(-radius*4.)+.46*exp(-abs(p.y)*132.-abs(p.x)*3.7);
	float bloom = mix(glare,ray+.63*glare,float(signal_beam));
	vec3 amber = mix(vec3(1.,.72,.24),vec3(1.,.97,.86),max(veil,min(1.,bloom)));
	float light = mix(veil,1.,min(1.,bloom*strength*1.65));
	COLOR = vec4(amber,light);
}
