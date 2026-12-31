shader_type sky;
// 광장의 하늘빛과 해. 구름은 clouds.gdshader가 그 앞에 그린다.
uniform vec3 top : source_color = vec3(.28,.66,.90);
uniform vec3 horizon : source_color = vec3(.85,.95,1.);
uniform vec3 land : source_color = vec3(.72,.89,.78);
uniform vec3 depth : source_color = vec3(.42,.64,.41);
uniform float bend = 4.;                    // 클수록 지평선 빛이 낮게 깔린다
uniform vec3 sun = vec3(0.,1.,0.);
uniform float glow = 1.;

void sky() {
	float y = EYEDIR.y;
	vec3 c;
	if (y<0.) {
		c = mix(land,depth,clamp(-y*30.,0.,1.));
	} else {
		float up = 1.-acos(clamp(y,0.,1.))/(PI*.5);
		c = mix(horizon,top,clamp(1.-pow(1.-up,bend),0.,1.));
		float near = dot(EYEDIR,sun);
		c += (vec3(1.)-c)*glow*(.55*pow(max(near,0.),90.)+smoothstep(.9986,.9992,near));
	}
	COLOR = c;
}
