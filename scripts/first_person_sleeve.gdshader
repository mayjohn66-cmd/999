shader_type spatial;
render_mode unshaded;

// The rig's two tiny palette ramps encode sleeve/skin on Y, tone on X.
// Light in view space so neither the title nor the wrist flick clips to white.
uniform sampler2D palette : source_color;
void fragment() {
	vec3 col = texture(palette,UV).rgb;
	float skin = smoothstep(.20,.80,UV.y);
	float diffuse = dot(NORMAL,normalize(vec3(-.31,.72,.61)));
	float soft = smoothstep(-.57,.83,diffuse);
	float rim = smoothstep(.00,.25,dot(NORMAL,VIEW));
	vec3 knit = mix(vec3(.24,.265,.32),vec3(.47,.50,.55),UV.x);
	if (!OUTPUT_IS_SRGB) {
		knit = pow(knit,vec3(2.2));
	}
	vec3 tone = mix(knit,col,skin);
	float light = (.72+.30*soft)*(.86+.14*rim);
	ALBEDO = tone * (OUTPUT_IS_SRGB ? light : pow(light,2.2));
}
