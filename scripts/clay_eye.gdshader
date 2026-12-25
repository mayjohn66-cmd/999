shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;
// 멍한 왕눈이: 눈동자가 안에서 굴러다닌다. 눈의 앞은 -Z.
uniform vec3 iris : source_color = vec3(.10,.08,.10);
uniform float iris_size = .64;
uniform float pupil_size = .64;
uniform vec3 lid_color : source_color = vec3(.8);
instance uniform vec4 look = vec4(0.);      // xy 눈동자가 쏠린 정도, z 감긴 정도 0~1
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(dir);
	vec2 q = d.xy-look.xy;
	float r = length(q)+step(0.,d.z)*4.;
	float aa = fwidth(r)+.004;
	vec3 c = vec3(1.,.995,.98);
	c = mix(iris,c,smoothstep(iris_size-aa,iris_size+aa,r));
	c = mix(vec3(.055,.045,.06),c,smoothstep(pupil_size-aa,pupil_size+aa,r));
	float shine = length(d.xy-look.xy*.72-vec2(-.20,.27))+step(0.,d.z)*4.;
	c = mix(vec3(1.),c,smoothstep(.17-aa,.17+aa,shine));
	float dot2 = length(d.xy-look.xy*.72-vec2(.20,-.24))+step(0.,d.z)*4.;
	c = mix(vec3(1.),c,smoothstep(.075-aa,.075+aa,dot2));
	float line = mix(1.06,-1.06,look.z)+.10*d.x*d.x;
	c = mix(c,lid_color,smoothstep(line-.02,line+.02,d.y)*step(.001,look.z));
	ALBEDO = c*.86;       // clay.gdshader의 PLAZA_LIGHT와 같게
	ROUGHNESS = .6;
}
