shader_type spatial;
render_mode unshaded, cull_disabled;
float noise2(vec2 p){
	vec2 u=fract(p);
	u=u*u*(3.-2.*u);
	vec4 n=dot(floor(p),vec2(1.,79.))+vec4(0.,1.,79.,80.);
	vec4 h=fract(sin(n)*4375.21);
	return mix(mix(h.x,h.y,u.x),mix(h.z,h.w,u.x),u.y)-.5;
}
void fragment(){
	float a=TAU*(UV.y-.5);
	float top=cos(a), side=sin(a);
	float dist=abs(2.*UV.x-1.);
	vec2 grain=vec2(UV.x*68.,side*4.+top*2.);
	float mottling=noise2(grain)+.58*noise2(grain*3.1);
	float fleck=noise2(grain*7.);
	float light=.35+.47*top+.29*side-.30*pow(dist,6.)+.11*mottling;
	vec3 crust=mix(vec3(.60,.215,.04),vec3(1.,.715,.24),clamp(light,0.,1.));
	float along=(UV.x-.5)*7.-side*.27;
	float d=fract(along)-.5;
	float width=.145*smoothstep(.46,.94,top)*(1.-smoothstep(2.73,3.,abs(along)));
	float edge=abs(d)+.023*mottling+.012*fleck;
	float cut=(1.-smoothstep(width-.014,width+.008,edge))*smoothstep(0.,.03,width);
	vec3 crumb=mix(vec3(.83,.42,.105),vec3(1.,.91,.63),smoothstep(-.13,.04,d+.07*mottling));
	crust+=vec3(.085,.065,.024)*smoothstep(.11,.17,d)*(1.-smoothstep(.17,.24,d))*width*6.;
	float shine=smoothstep(.82,.99,.76*top+.65*side)*(.7+.3*mottling);
	crust+=vec3(.09,.095,.08)*shine;
	vec3 color=mix(crust,crumb,cut)+.045*fleck+.038*mottling;
	if (!OUTPUT_IS_SRGB) color=pow(max(color,vec3(0.)),vec3(2.2));
	ALBEDO=color;
}
