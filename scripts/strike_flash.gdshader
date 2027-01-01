shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 center;
uniform float phase;

#include "res://scripts/strike_cel.gdshaderinc"

// Uneven wedges taper to the impact point. Keep the ink still within each pose.
float strokes(float angle, float radius, float count, float seed) {
	float f = angle*count;
	float key = floor(f)+seed;
	float start = .12+.46*ink_seed(key);
	float width = (.018+.19*ink_seed(key+19.))*smoothstep(start,start+.44,radius);
	float d = abs(fract(f)-.5);
	return (1.-smoothstep(width,width+.026,d))*step(.001,width);
}

float shock(vec2 p, vec2 screen_pos, vec2 pixel) {
	float cut = step(.31,phase);
	float slam = step(.68,phase);
	float r = length(p);
	float a = atan(p.y,p.x+.000001)/TAU+.5;
	vec2 uv = center+(screen_pos-center)/(1.+.045*cut+.045*slam);
	vec3 rgb = texture(scene,uv).rgb;
	vec3 weight = vec3(.299,.587,.114);
	float l = dot(rgb,weight);
	vec2 px = pixel*1.7;
	float edge = length(vec2(l-dot(texture(scene,uv+vec2(px.x,0.)).rgb,weight),
		l-dot(texture(scene,uv+vec2(0.,px.y)).rgb,weight)));
	float outline = smoothstep(.13,.21,edge);
	float ink = smoothstep(.53,.57,l);
	float speed = max(strokes(a,r,57.,17.+slam*3.),strokes(a,r,119.,31.+slam)*.60);
	float star = pow(abs(sin(a*TAU*7.+sin(a*TAU*3.))),16.);
	float size = mix(.28,.49,slam);
	float d = burst_edge(p/size,slam)*size;
	float core = 1.-smoothstep(0.,.003,d);
	// 작화 1. 주변 선까지 지우고 조여든 빛과 한 줄의 잔광만 남긴다.
	float light;
	if (cut<.5) {
		float pin = 1.-smoothstep(.084,.09,glint_shape(p));
		float horizon = 1.-smoothstep(.001,.004,abs(p.y+.064*p.x)+.004*abs(p.x));
		light = max(pin,horizon);
	} else {
		// 작화 2. 화면 가장자리의 숫자와 안내창은 흰 여백에 묻고, 빵과 착탄점에 먹선을 모은다.
		float imprint = (1.-smoothstep(.15,.43,r))*smoothstep(.08,.22,uv.y)*(1.-smoothstep(.71,.86,uv.y));
		float paper = 1.-.88*smoothstep(.45,.98,r);
		light = mix(paper*(1.-imprint*(.12*(1.-ink)+.51*outline)),.06*imprint*outline,slam);
		light = mix(light,slam,speed);
		// 작화 3. 흑백을 뒤집으며 새로 그린 충격파와 파편이 바깥으로 솟는다.
		light = mix(light,1.-slam,1.-smoothstep(.004,.011,d));
		light = mix(light,slam,core);
		float wave = abs(length(p*vec2(1.,3.3))-.43);
		light = max(light,slam*(1.-smoothstep(.003,.009,wave))*(.5+.5*star));
		float s = a*31.;
		float k = floor(s);
		float offset = (.14+.26*ink_seed(k))*(.58+.58*slam);
		float shard = abs(fract(s)-.5)*6.+abs(r-offset)*(15.+20.*ink_seed(k+4.));
		light = mix(light,slam,1.-smoothstep(.72,.94,shard));
	}
	float silhouette = 1.-smoothstep(.035,.08,l);
	light *= 1.-cut*silhouette*(1.-smoothstep(.075,.15,abs(p.x)))*step(.065,-p.y);
	return light;
}

void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	vec2 p = (SCREEN_UV-center)*aspect;
	float light = 0.;
	if (phase>=0.) {
		light = shock(p,SCREEN_UV,SCREEN_PIXEL_SIZE);
	} else if (phase>=-1.) {
		light = contact_sparks(p/.36,phase,SCREEN_PIXEL_SIZE.y*3.8);
	}
	COLOR = vec4(vec3(light),1.);
}
