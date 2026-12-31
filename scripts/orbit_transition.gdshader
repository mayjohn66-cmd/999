shader_type canvas_item;
render_mode unshaded;
uniform float view_aspect = 1.777778;

// 재진입에서 광장으로 돌아올 때만 과녁 쪽으로 빛기둥을 남긴다.
uniform vec2 center;
uniform float strength;
uniform bool ground_return;
uniform bool breach;

void fragment(){
	vec2 p = (UV-center)*vec2(view_aspect,1.);
	float radius = length(p);
	float veil = strength*strength;
	float ray = exp(-abs(p.x)*19.)*(1.-smoothstep(0.,.09,p.y));
	float glare = exp(-radius*4.)+.46*exp(-abs(p.y)*132.-abs(p.x)*3.7);
	float bloom = mix(glare,ray+.63*glare,float(ground_return));
	vec3 amber = mix(vec3(1.,.72,.24),vec3(1.,.97,.86),max(veil,min(1.,bloom)));
	float light = mix(veil,1.,min(1.,bloom*strength*1.65));
	if (breach) {
		// 대기층을 통과하는 짧은 순간에는 옅은 푸른색의 수평 섬광이 지나간다.
		amber = mix(vec3(.33,.59,.93),vec3(.93,.99,1.),min(1.,glare+.55*veil));
		light = min(.98,light+.32*strength*exp(-abs(p.y)*32.));
	}
	COLOR = vec4(amber,light);
}
