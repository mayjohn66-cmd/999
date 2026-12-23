// The scene's filmic tone mapper (white = 1, exposure = 1) lifts dark colours, which turned grey UI
// text milky. An unshaded surface that writes true_color(c) comes out on screen as c.
// Compatibility renderer only: there ALBEDO and source_color textures are sRGB values, so the
// inverse curve ((x(.88x+.06)+.002) / (x(.88x+.6)+.06) - 1/30) / .578355 is wrapped in conversions.
vec3 true_color(vec3 c) {
	c = clamp(c, 0.0, 1.0);
	vec3 lin = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	vec3 g = lin * 0.578355 + 0.0333333;
	vec3 a = 0.88 * (1.0 - g);
	vec3 b = 0.06 - 0.6 * g;
	vec3 k = 0.002 - 0.06 * g;
	vec3 x = max((sqrt(max(b * b - 4.0 * a * k, 0.0)) - b) / (2.0 * a), 0.0);
	return mix(1.055 * pow(x, vec3(1.0 / 2.4)) - 0.055, x * 12.92, step(x, vec3(0.0031308)));
}
