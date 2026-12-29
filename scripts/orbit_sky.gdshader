shader_type canvas_item;
uniform float clock;
float hash(vec2 p) {
	return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
float noise(vec2 p) {
	vec2 a=floor(p), b=fract(p);
	b=b*b*(3.-2.*b);
	return mix(mix(hash(a),hash(a+vec2(1.,0.)),b.x),mix(hash(a+vec2(0.,1.)),hash(a+1.),b.x),b.y);
}
void fragment(){
	float fall=smoothstep(1.68,2.48,clock);
	vec2 p=(UV-.5)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	vec2 star=(p+vec2(clock*.047,fall*.44))*58.;
	float light=hash(floor(star));
	float dotstar=(1.-smoothstep(.01,.068,length(fract(star)-.5)))*step(.86,light);
	vec3 c=mix(vec3(.019,.036,.116),vec3(.075,.21,.42),UV.y)+dotstar*light;
	vec2 q=p-vec2(.2+.23*sin(clock),2.20-.91*fall);
	float d=length(q)-2.;
	c+=vec3(.12,.55,.93)*exp(-abs(d)*18.);
	if(d<0.){
		vec2 map=vec2(atan(q.x,-q.y)*6.+clock*.085,sqrt(-d)*4.);
		float f=noise(map)+.45*noise(map*2.5)+.2*noise(map*7.);
		c=mix(vec3(.028,.25,.58),vec3(.06,.56,.78),f*.65);
		c=mix(c,vec3(.22,.66,.54),smoothstep(.94,.98,f));
		float cloud=noise(map*vec2(2.,4.)+18.)+.5*noise(map*8.)+.17*noise(map*16.);
		c=mix(c,vec3(.95,.99,1.),smoothstep(.95,1.12,cloud)*.92);
		c=mix(c,vec3(.49,.86,1.),exp(d*11.));
	}
	float rush=smoothstep(2.08,2.46,clock);
	vec2 wind=vec2(p.x*60.,p.y*3.+clock*4.);
	float line=hash(vec2(floor(wind.x),.0));
	float trail=(1.-smoothstep(.0,.05,abs(fract(wind.x)-.5)))*pow(fract(wind.y+line*6.),3.);
	c+=vec3(.66,.91,1.)*trail*rush*smoothstep(.18,.68,abs(p.x));
	c+=vec3(.69,.9,1.)*exp(-abs(d)*128.);
	COLOR=vec4(c,1.);
}