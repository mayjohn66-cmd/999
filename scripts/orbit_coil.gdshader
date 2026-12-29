shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float power;
uniform float surge;

// 회전하는 전력 코일의 분할 접점. 방전되면 푸른 잔광만 남는다.
void fragment(){
	float edge = abs(fract(UV.x*12.)-.5);
	float cell = 1.-smoothstep(.396,.444,edge);
	float core = 1.-smoothstep(.078,.205,abs(UV.y-.25));
	float side = smoothstep(0.,.58,abs(dot(NORMAL,VIEW)));
	vec3 blue = mix(vec3(.06,.26,.41),vec3(.13,.77,1.),power);
	vec3 c = mix(vec3(.04,.12,.20),blue,cell)*(.78+.22*side);
	c += vec3(.46,.29,.12)*cell*(core*power+surge);
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
}
