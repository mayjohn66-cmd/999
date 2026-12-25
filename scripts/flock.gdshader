shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;

uniform int layer = 0; // ground, fixed seats, sky
uniform float clock = 0.0;
uniform float march = -1.0;
uniform float ring_up = 0.0; // the ending lifts the circling flock above the actors
uniform vec3 light_tint : source_color = vec3(1.0);
varying vec3 feather;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 rel = VERTEX - center;
	float id = float(INSTANCE_ID);
	float seed = fract((id+1.0)*0.61803399);
	float angle = seed * TAU;
	float phase = clock*23.0 + id*2.4;
	float fly = 0.0;
	float wing = UV.x;
	vec3 shade = COLOR.rgb;
	if (layer == 2) {
		// Three interleaved, counter-phased ribbons. Instance index remains
		// stable when the population grows, even during a long cascade.
		float band = mod(id,3.0);
		float t = angle + clock*(0.28+band*.046) + band*1.27;
		float noise = INSTANCE_CUSTOM.x;
		float width = INSTANCE_CUSTOM.y;
		float r = 20.0 + 2.6*sin(t*3.0+clock*.63)+3.2*width;
		center = vec3(r*cos(t), 12.55+2.2*sin(2.0*t+band*1.84+clock*.21)
			+1.1*band+1.27*noise, -27.0+6.5*sin(t)+3.25*band+width*1.8);
		center.y += (1.0-smoothstep(0.0,2.0,clock-INSTANCE_CUSTOM.w))*20.0;
		fly = 1.0;
		rel.y += (0.39*sin(phase)+.28*cos(t)*sign(rel.x))*wing;
		rel.x += .17*rel.z*sin(t);
		if (COLOR.r < .8) {
			shade = mix(vec3(.095,.155,.231),vec3(.40,.53,.64),.37+.28*noise);
		}
		if (!OUTPUT_IS_SRGB) { shade = pow(shade,vec3(2.2)); }
	} else {
		if (layer == 1) {
			float u = smoothstep(0.,1.,(clock-INSTANCE_CUSTOM.w)/(1.42+seed*.75));
			fly = 1.0-smoothstep(.74,1.,u);
			center += (1.0-u)*vec3(9.0*sin(angle),19.0+4.0*seed,10.0);
			rel.y += smoothstep(.27,.4,rel.y)*.019*sin(2.4*clock+angle);
		} else {
			float step_phase = INSTANCE_CUSTOM.x*TAU;
			// ADR-032: walking<0 = 웅크려 졸기, COLOR.a = 고개 좌우(0.5 정면).
			float walking = max(INSTANCE_CUSTOM.y,0.);
			float crouch = clamp(-INSTANCE_CUSTOM.y,0.,1.);
			float look = COLOR.a*2.0-1.0;
			float peck = INSTANCE_CUSTOM.z;
			fly = INSTANCE_CUSTOM.w;
			float h = max(.01,length(MODEL_MATRIX[1].xyz));
			float y = rel.y/h;
			vec3 right = MODEL_MATRIX[0].xyz;
			vec3 back = MODEL_MATRIX[2].xyz;
			float side = sign(dot(rel,right));
			if (y<.12) {
				rel -= back*(side*sin(step_phase)*.126*walking);
				rel.y += h*.074*max(0.,side*cos(step_phase))*walking;
			} else {
				rel.y += h*(.017*cos(step_phase*2.)*walking);
				rel -= back*(.035*sin(step_phase*2.)*walking*smoothstep(.5,.8,y));
			}
			float dip = peck*smoothstep(.24,.72,y);
			rel.y -= (y-.12)*h*dip;
			rel -= back*(dip*.36);
			// 두리번 · 깃털 고르기: 목 위를 몸의 세로축으로 비튼다(등 뒤까지 ~150°).
			float tw = look*2.6*smoothstep(.5,.66,y);
			if (tw != 0.0) {
				vec3 rn = normalize(right);
				vec3 bn = normalize(back);
				float a1 = dot(rel,rn);
				float b1 = dot(rel,bn)+.1*h;
				rel += rn*(a1*cos(tw)-b1*sin(tw)-a1) + bn*(a1*sin(tw)+b1*cos(tw)-b1);
			}
			rel.y = rel.y*(1.0-.32*crouch) - crouch*.05*h*smoothstep(.44,.7,y);
		}
		float sun = clamp(dot(normalize(NORMAL),normalize(vec3(.47,.69,.54)))*.48+.55,0.,1.);
		shade *= mix(.61,1.0,sun)*(.86+.17*seed);
		if (!OUTPUT_IS_SRGB) { shade = pow(max(shade,vec3(.0)),vec3(2.2)); }
	}
	if (march>=0.0) {
		// Leave in a wave, clear the heads of the front rows, then bank
		// in a tilted, rotating ellipse in front of the office.
		float f = max(0.0,march-.25*seed);
		float lift = smoothstep(0.,.45,f);
		float charge = smoothstep(.12,2.3,f);
		fly = max(fly,lift);
		float a = angle + f*(1.08+.23*float(layer));
		float stripe = fract(id*.3731);
		float radius = 7.75 + stripe*5.8 + 1.45*sin(3.0*a+stripe*18.0+f);
		vec3 ring = vec3(radius*cos(a),7.6+ring_up + 5.85*sin(a+.39*stripe)+2.15*stripe+1.25*cos(a*4.0+7.0*stripe+f),
			-18.8+2.1*sin(3.0*a)+3.25*stripe);
		center.y += (layer==2 ? 0.0 : 3.4+1.8*stripe)*lift;
		center = mix(center,ring,charge);
		center.x += sin(PI*charge)*sin(angle+stripe*23.0)*5.0;
		center.y += 1.6*sin(PI*charge)*cos(angle*3.0);
	}
	if (layer!=2 && fly>.0) {
		vec3 side = MODEL_MATRIX[0].xyz;
		float beat = sin(phase);
		rel += (sign(dot(rel,side))*side*(.89-.29*abs(beat))-MODEL_MATRIX[2].xyz*.39)*fly*wing;
		rel.y += (.12+.69*beat)*fly*wing*length(side);
	}
	feather = shade*light_tint;
	VERTEX = center+rel;
}

void fragment(){
	ALBEDO = feather;
}
