shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 center;
uniform float phase;

float hash(float i) {
	return fract(sin(i*78.233)*4375.5453);
}

// Uneven wedges taper to the impact point. Keep the ink still within each pose.
float strokes(float angle, float radius, float count, float seed) {
	float f = angle*count;
	float key = floor(f)+seed;
	float start = .12+.46*hash(key);
	float width = (.018+.19*hash(key+19.))*smoothstep(start,start+.44,radius);
	float d = abs(fract(f)-.5);
	return (1.-smoothstep(width,width+.026,d))*step(.001,width);
}

void fragment() {
	float cut = step(.31,phase);
	float slam = step(.68,phase);
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	vec2 p = (SCREEN_UV-center)*aspect;
	float r = length(p);
	float a = atan(p.y,p.x+.000001)/TAU+.5;
	vec2 uv = center+(SCREEN_UV-center)/(1.+.045*cut+.045*slam);
	vec3 rgb = texture(scene,uv).rgb;
	vec3 weight = vec3(.299,.587,.114);
	float l = dot(rgb,weight);
	vec2 px = SCREEN_PIXEL_SIZE*1.7;
	float edge = length(vec2(l-dot(texture(scene,uv+vec2(px.x,0.)).rgb,weight),
		l-dot(texture(scene,uv+vec2(0.,px.y)).rgb,weight)));
	float outline = smoothstep(.13,.21,edge);
	float ink = smoothstep(.53,.57,l);
	float speed = max(strokes(a,r,57.,17.+slam*3.),strokes(a,r,119.,31.+slam)*.60);
	float star = pow(abs(sin(a*TAU*7.+sin(a*TAU*3.))),16.);
	float spike = .033+.065*slam+.26*star+.32*pow(abs(cos(a*TAU)),120.);
	float core = 1.-smoothstep(spike,spike+.006,r);
	// A single hard exposure with a black silhouette, followed by the expanding crown.
	float paper = 1.-smoothstep(.30,.95,r);
	float light = mix(.06*ink+.27*outline, (.69+.31*ink)*(1.-.84*outline)*paper, cut);
	light = mix(light,.04*ink+.11*outline,slam);
	light = mix(light,1.-cut+slam,speed*(.28+.72*cut));
	float horizon = 1.-smoothstep(.002,.006,abs(p.y+.045*p.x));
	light = max(light,max(core,horizon)*(.18+.82*cut));
	float wave = abs(length(p*vec2(1.,2.75))-.37);
	light = max(light,slam*(1.-smoothstep(.003,.012,wave))*(.5+.5*star));
	// Shards move outwards between drawings.
	float s = a*35.;
	float k = floor(s);
	float offset = (.10+.24*hash(k))*(.58+.58*slam);
	float shard = abs(fract(s)-.5)*6.+abs(r-offset)*38.;
	light = mix(light,slam,cut*(1.-smoothstep(.72,.94,shard)));
	float silhouette = 1.-smoothstep(.11,.19,l);
	light *= 1.-silhouette*(1.-smoothstep(.075,.15,abs(p.x)))*step(.065,-p.y);
	COLOR = vec4(vec3(light),1.);
}
