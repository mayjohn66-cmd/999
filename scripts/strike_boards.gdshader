shader_type spatial;
render_mode unshaded, cull_disabled;
global uniform vec4 plaza_tint : source_color;
uniform float age = 0.;

void vertex() {
	// 파면이 지난 타일부터 바깥 모서리를 축으로 일어나고, 착지 때 한 번 작게 튄다.
	vec2 away = INSTANCE_CUSTOM.xy;
	float t = age - INSTANCE_CUSTOM.z;
	float peak = INSTANCE_CUSTOM.w;
	float span = .21 + .18 * peak;
	float rise = clamp(t / span,0.,1.);
	float hop = clamp((t - span) / (span * .36),0.,1.);
	float arc = 4.*(rise*(1.-rise) + .116*hop*(1.-hop));
	float lift = peak*arc;
	float ink = smoothstep(.0,.085,lift);
	if (COLOR.a < .5) {
		VERTEX.xz *= vec2(.809,.649);
		VERTEX.y = mix(-.025,.005,ink);
		COLOR.rgb *= 1.-ink*.73;
	} else {
		VERTEX *= vec3(.809,.145,.649);
		VERTEX.y -= .073;
		float a = lift*(1.23-.62*rise);
		float radius = dot(VERTEX.xz,away);
		VERTEX.xz += away*(radius*(cos(a)-1.)+VERTEX.y*sin(a)+lift*.15);
		VERTEX.y = VERTEX.y*cos(a)-radius*sin(a)+lift;
		COLOR.rgb *= 1.+lift*(dot(away,vec2(-.28,.24))-.13);
	}
	// 움직임이 없는 칸은 원래 바닥만 보인다. 연타 시 같은 자리에 두 장이 겹치지 않는다.
	if (lift<.002) {
		VERTEX = vec3(0.,-.22,0.);
	}
}

void fragment() {
	ALBEDO = (OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(1./2.2)) : COLOR.rgb) * plaza_tint.rgb;
}
