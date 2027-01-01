/// Sunlight drawn together by the waves into a net of bright lines. Needs
/// `sea.gdshaderinc` before it.
global uniform sampler2D sea_light : repeat_enable, filter_linear_mipmap;
global uniform vec3 sea_sun;

/// Extra sunlight at a point under water: about -0.4 between the lines, 2 on them.
float sea_net(vec3 p, float water) {
	float below = water - p.y;
	vec2 top = p.xz + sea_sun.xz / max(sea_sun.y, 0.4) * below;
	vec2 drift = sea_clock * vec2(0.017, 0.012);
	float one = texture(sea_light, top * 0.17 + drift).r;
	float two = texture(sea_light, top.yx * 0.21 - drift * 1.25 + 0.37).r;
	float net = min(one, two);
	return (net * net * 9.0 - 0.55) * smoothstep(0.02, 0.8, below) * exp(-max(below - 1.0, 0.0) * 0.085);
}
