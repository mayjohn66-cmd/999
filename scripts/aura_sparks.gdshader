shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://scripts/strike_cel.gdshaderinc"

uniform float power;
uniform float beat;
varying float brightness;
varying float seed;

void vertex() {
	float id = float(INSTANCE_ID);
	seed = ink_seed(id+17.);
	float high = fract(beat*(.43+.22*seed)+id*.61803);
	float r = mix(1.50,3.87,ink_seed(id+3.))*(1.-.21*high);
	float a = id*2.40+beat*.72+high*.81;
	vec3 source = vec3(r*cos(a),.13+high*mix(2.,5.7,seed),r*sin(a));
	float flicker = .5+.5*cos(TAU*(beat*2.+seed*5.7));
	brightness = smoothstep(.0,.12,high)*(1.-smoothstep(.69,1.,high))*(.34+.66*flicker);
	vec4 center = MODELVIEW_MATRIX*vec4(source,1.);
	center.xy += VERTEX.xy*(.14+.47*seed)*(.48+.52*flicker);
	POSITION = PROJECTION_MATRIX*center;
	brightness *= smoothstep(.85,2.55,-center.z);
}

void fragment() {
	vec2 p = UV*2.-1.;
	float star = glint_shape(p*vec2(1.25,.85));
	float px = clamp(fwidth(star)*.60,.006,.33);
	float light = 1.-smoothstep(.58-px,.58+px,star);
	float outside = 1.-smoothstep(.86-px,.86+px,star);
	vec3 rim = mix(vec3(1.,.31,.045),vec3(1.,.70,.08),seed);
	ALBEDO = mix(rim,vec3(1.,1.,.81),light);
	ALPHA = max(outside,.48*(1.-smoothstep(.03,.84,length(p))))*brightness*power;
}
