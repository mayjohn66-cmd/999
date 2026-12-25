shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool bedding = false;
void vertex() {
	if (!OUTPUT_IS_SRGB) COLOR.rgb = pow(COLOR.rgb,vec3(2.2));
}
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(n,VIEW)<0.) n=-n;
	float key = dot(n,normalize(vec3(-.34,.78,.58)));
	float light = .80 + .26*smoothstep(-.45,.85,key);
	vec2 thread = UV*vec2(185.,210.);
	float weave = sin(thread.x*6.283)*cos(thread.y*6.283);
	light += .022*weave*(1.-smoothstep(.18,.55,length(fwidth(thread))));
	if (bedding) {
		float stitch = abs(UV.y-.113);
		light -= .115*(1.-smoothstep(.0008,.0028,stitch))*step(.32,fract(UV.x*50.));
	}
	ALBEDO = COLOR.rgb * (OUTPUT_IS_SRGB ? light : pow(light,2.2));
}
