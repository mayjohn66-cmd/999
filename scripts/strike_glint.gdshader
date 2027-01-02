shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

#include "res://scripts/strike_cel.gdshaderinc"

uniform float phase;

void vertex() {
	// 시선을 돌려도 발광 중심은 착탄점에 고정하고, 가까이 다가가도 화면을 가리지 않는다.
	vec4 eye = MODELVIEW_MATRIX[3];
	float span = abs(eye.z/PROJECTION_MATRIX[1][1]);
	float size = clamp(length(MODEL_MATRIX[0].xyz),.62*span,1.30*span);
	eye.xy += VERTEX.xy*size;
	POSITION = PROJECTION_MATRIX*eye;
}

void fragment() {
	vec2 p = (UV-.5)*2.;
	float px = max(fwidth(p.x),.002);
	vec3 c;
	float alpha;
	if (phase<0.) {
		float blink = 0.;
		if (phase>=-1.) {
			blink = contact_sparks(p,phase,px);
		}
		c = vec3(blink);
		// 중계에서는 먹선을 착탄점 주위에만 집중한다. 두 번째 별에 맞춰 끝선도 한 번 튄다.
		vec2 ink = p*vec2(1.,1.17);
		float spoke = (atan(ink.y,ink.x+.00001)/TAU+.5)*31.;
		float mark = floor(spoke)+step(-.5,phase)*32.;
		float taper = pow(1.-abs(2.*fract(spoke)-1.),3.8);
		float span = .52+.046*ink_seed(mark+1.)+taper*(.13+.26*ink_seed(mark+4.));
		float edge = length(ink)-span;
		float aa = clamp(fwidth(edge)*.46,px,.04);
		alpha = max(blink,1.-smoothstep(-aa,aa,edge));
		c += .96*max(0.,1.-smoothstep(0.,aa+.009,abs(edge+.009)))*taper;
	} else {
		float cut = step(.31,phase);
		float slam = step(.68,phase);
		float size = mix(.67,.96,slam);
		float d = burst_edge(p/size,slam)*size;
		float aa = max(px,min(fwidth(d)*.55,.045));
		float star = glint_shape(p);
		if (cut<.5) {
			float slit = abs(p.y+.064*p.x)+.025*abs(p.x);
			float pin = min(star-.23,slit*5.-.076);
			c = vec3(1.-smoothstep(-px,px,pin));
			alpha = (1.-smoothstep(.043,.043+px*2.,pin))*(1.-smoothstep(.76,.97,abs(p.x)));
		} else {
			float a = atan(p.y,p.x+.000001)/TAU+.5;
			float k = floor(a*22.);
			float r = length(p);
			float rate = mix(.56,.96,slam);
			float offset = (.57+.33*ink_seed(k))*rate;
			float shard = abs(fract(a*22.)-.5)*.23+abs(r-offset)*.56;
			float ring = abs(length(p*vec2(1.,3.8))-.84);
			float blast = min(d,shard-.026);
			float tone = mix(1.-slam,slam,1.-smoothstep(-aa,aa,blast));
			float arc = slam*(1.-smoothstep(.012,.012+px*3.,ring));
			c = vec3(max(tone,arc));
			alpha = max(1.-smoothstep(.017-aa,.017+aa,blast),arc);
		}
	}
	ALBEDO = c;
	ALPHA = alpha;
}
