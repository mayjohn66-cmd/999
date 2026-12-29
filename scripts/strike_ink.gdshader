shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
	float rim = abs(dot(normalize(NORMAL),VIEW));
	float score = fract(world.y*.89 - world.x*.51);
	float slash = (1.-smoothstep(.02,.07,abs(score-.5)))*step(.72,rim);
	ALBEDO = vec3(max(1.-smoothstep(.08,.14,rim),slash));
}
