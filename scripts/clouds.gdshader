shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// 머리 위에 넓게 펼친 로우폴리 구름 한 장. 바닥에 깔린 조각(tools/build_clouds.py)을 하늘로 옮겨 그린다. 멀수록 납작하고 촘촘해진다.
// UV.x = 구름의 두께, UV.y = 면이 받은 햇빛
uniform vec3 lit : source_color = vec3(1.);
uniform vec3 shade : source_color = vec3(.8,.84,.88);
uniform float cover = 0.;                   // 구름이 하늘을 덮은 정도. 0이면 없다
global uniform float plaza_time;

const float FAR = 205.;                     // 카메라가 보는 끝(220m) 바로 앞. 건물은 모두 이보다 가깝다
const float WIDE = .52;                     // 작을수록 구름이 크다
const float HAZE = .17;                     // 클수록 지평선 쪽 구름이 덜 촘촘하다
const vec2 DRIFT = vec2(6.,2.)/3600.;       // 1초에 흐르는 칸. plaza_time이 한 시간마다 0으로 돌아갈 때도 조각이 딱 맞는다

varying float up;

void vertex() {
	vec2 at = (MODEL_MATRIX*vec4(VERTEX,1.)).xz-fract(plaza_time*DRIFT);
	float k = dot(at,at)/(WIDE*WIDE);
	up = (sqrt(1.+k*(1.-HAZE*HAZE))-k*HAZE)/(1.+k);
	vec2 flat_dir = at/WIDE*(up+HAZE);
	POSITION = PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*vec3(flat_dir.x,up,flat_dir.y)*FAR,1.);
}

void fragment() {
	float edge = UV.x-1.+cover;
	ALBEDO = mix(shade,lit,UV.y);
	ALPHA = clamp(edge/max(fwidth(edge),.00001)+.5,0.,1.)*smoothstep(.02,.17,up);
}
