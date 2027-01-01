/// The sums of `scripts/world/sea.gd` for the graphics card: change both.
global uniform float sea_clock;
global uniform float sea_shore;

float sea_swell(vec2 p) {
	return mix(0.055, 0.135, smoothstep(sea_shore, sea_shore + 55.0, p.y));
}

float sea_height(vec2 p) {
	return (sin(p.x * 0.23 + p.y * 0.41 + sea_clock * 1.05) * 0.5
		+ sin(p.x * -0.37 + p.y * 0.29 + sea_clock * 0.83) * 0.3
		+ sin(p.x * 0.11 - p.y * 0.17 + sea_clock * 0.61) * 0.6) * sea_swell(p);
}

vec3 sea_current(vec3 p) {
	float surge = sin(sea_clock * 0.85 + p.x * 0.10 + p.z * 0.16);
	float swing = sin(sea_clock * 0.37 + p.x * 0.07 - p.z * 0.05);
	float lift = sin(sea_clock * 0.52 + p.x * 0.21 + p.z * 0.13);
	return vec3(0.03 + 0.10 * surge + 0.13 * swing, 0.05 * lift, 0.02 + 0.30 * surge - 0.05 * swing);
}
