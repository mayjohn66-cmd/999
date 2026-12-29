shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 center;
uniform float phase;

void fragment() {
	vec2 p = (SCREEN_UV-center)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	float r = length(p);
	float a = atan(p.y,p.x+.000001);
	float luma = dot(texture(scene,SCREEN_UV).rgb,vec3(.299,.587,.114));
	float ink = smoothstep(.52,.85,luma);
	float flash = smoothstep(.12,.40,phase)*(1.-smoothstep(.40,.92,phase));
	float rays = pow(abs(sin(21.*a+2.*sin(9.*a))),18.);
	float cross_light = exp(-abs(p.y)*145.-abs(p.x)*3.);
	float star = exp(-r*7.)*1.55 + cross_light + rays*exp(-r*3.);
	float mono = ink*(.30+.58*flash)*(1.-smoothstep(.12,.85,r)*.86);
	mono += star*flash + .12*flash;
	COLOR = vec4(vec3(min(mono,1.)),smoothstep(.0,.16,phase));
}
