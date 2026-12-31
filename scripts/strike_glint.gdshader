shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

#include "res://scripts/strike_cel.gdshaderinc"

uniform float phase; // -1..0 반짝임, 0..1 국소 쇼크 코마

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
		// 살짝 비튼 작은 별이 닫히고 곧바로 큰 별의 가로 획이 길게 뻗는다.
		float big = step(-.5,phase);
		float t = fract((phase+1.)*2.);
		float open = smoothstep(0.,.26,t)*(1.-smoothstep(.38,.94,t));
		float angle = mix(.31,-.09,big)+.10*(1.-open);
		vec2 q = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*p;
		float r = mix(.36,.59,big)*open;
		float d = glint_shape(q*vec2(1.22,.84))-r;
		d = min(d,glint_shape((p-mix(vec2(-.31,-.20),vec2(.42,-.28),big))*vec2(1.15,.86))-.145*open);
		d = min(d,glint_shape(p-mix(vec2(.23,.12),vec2(-.43,.17),big))-.093*open);
		float aa = max(fwidth(d)*.6,px);
		float halo = (1.-smoothstep(.03,.62,length(p)))*.76*open;
		float slit = abs(p.y+.064*p.x)+.019*abs(p.x);
		float ray = 1.-smoothstep(.018*open,.018*open+px,slit);
		ray *= 1.-smoothstep(.68,.97,abs(p.x));
		float sweep = 1.-smoothstep(.006,.006+px,abs(p.x+.54*p.y)+.012*abs(p.y));
		ray = max(ray,sweep*open);
		float body = 1.-smoothstep(.062-aa,.062+aa,d);
		c = mix(vec3(1.,.44,.035),vec3(.20,.065,.025),body);
		c = mix(c,vec3(1.,.56,.015),1.-smoothstep(.038-aa,.038+aa,d));
		c = mix(c,vec3(1.,1.,.92),max(big*ray,1.-smoothstep(-aa,aa,d)));
		alpha = max(halo,max(body,big*ray))*smoothstep(0.,.13,open);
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
