shader_type sky;
// 광장의 하늘. 흐린 평일의 구름장부터 맑은 날의 옅은 구름까지 한 장으로 그린다.
uniform vec3 top : source_color = vec3(.28,.66,.90);
uniform vec3 horizon : source_color = vec3(.85,.95,1.);
uniform vec3 land : source_color = vec3(.72,.89,.78);
uniform vec3 depth : source_color = vec3(.42,.64,.41);
uniform float bend = 4.;                    // 클수록 지평선 빛이 낮게 깔린다
uniform vec3 lit : source_color = vec3(1.);
uniform vec3 shade : source_color = vec3(.8,.84,.88);
uniform float cover = 0.;                   // 구름이 하늘을 덮은 정도. 0이면 없다
uniform vec3 sun = vec3(0.,1.,0.);
uniform float glow = 1.;
uniform sampler2D clouds : filter_linear_mipmap_anisotropic, repeat_enable;   // tools/build_clouds.py (R 두께, G 햇빛)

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
		if (cover>0. && !AT_CUBEMAP_PASS) {
			// 머리 위에 넓게 펼친 구름 한 장. 멀수록 납작하고 촘촘해진다.
			vec2 at = EYEDIR.xz/(y+.17)*.52+vec2(TIME*.0016,TIME*.0006);
			vec2 t = texture(clouds,at).rg;
			float body = smoothstep(-.03,.03,t.r-1.+cover);
			c = mix(c,mix(shade,lit,t.g),body*smoothstep(.02,.17,y));
		}
	}
	COLOR = c;
}
