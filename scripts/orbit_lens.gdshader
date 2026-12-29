shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float focus;

void fragment() {
	vec2 p = (UV-.5)*2.;
	float r = length(p);
	if (r>1.) discard;
	float a = atan(p.y,p.x+.00001);
	float iris = mix(.78,.36,focus);
	vec3 glow = mix(vec3(.17,.85,1.),vec3(1.,.64,.09),smoothstep(.68,1.,focus));
	float vane = fract((a+focus*1.85+r)*8./TAU);
	vec3 c = mix(vec3(.015,.05,.16),vec3(.13,.43,.58),vane*.62);
	c += glow*(.42*smoothstep(.80,.84,r)+.37*exp(-abs(r-iris)*27.));
	c = mix(c,glow+vec3(.55)*exp(-r*5.),1.-smoothstep(iris-.04,iris,r));
	c += .72*(1.-smoothstep(.06,.15,length(p+vec2(.28,.22))));
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
}
