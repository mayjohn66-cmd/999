shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 광장 끝까지 퍼지는 빵가루 벽. 위쪽은 뭉게구름처럼 울퉁불퉁하고, 낮은 곳일수록 짙다.
global uniform float plaza_time;
uniform float power = 1.;
uniform float lumps = 20.;
uniform vec3 crumb : source_color = vec3(1., .80, .42);
uniform vec3 cream : source_color = vec3(1., .96, .84);

void fragment() {
	float h = 1. - clamp(UV.y * 2., 0., 1.);
	float a = UV.x * TAU;
	float puff = abs(sin(a * lumps * .5 + 1.3)) * .30 + abs(sin(a * floor(lumps * .81) + plaza_time * 3.)) * .22;
	float top = .40 + puff;
	float edge = 1. - smoothstep(top - .10, top, h);
	float speck = step(.93, fract(sin(dot(floor(vec2(UV.x * lumps * 14., h * 9. + plaza_time * 2.)), vec2(12.9898, 78.233))) * 43758.5453));
	ALBEDO = mix(crumb, cream, smoothstep(.10, top, h) * .85) - speck * vec3(.10, .22, .30);
	float front = 1. - smoothstep(.015,.09,abs(h-.085));
	float crest = smoothstep(top-.19,top-.06,h);
	ALBEDO = mix(ALBEDO,vec3(1.,.94,.65),front);
	EMISSION = vec3(1.,.64,.19)*(front*.86+crest*.23)*power;
	ALPHA = edge * mix(mix(.64,.27,h),.98,front) * power;
}
