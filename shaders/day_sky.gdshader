shader_type sky;

/// Sky over the bay: a soft gradient, one sun, a thin moon, stars, drifting
/// clouds and a bank of cumulus along the horizon.
uniform vec3 zenith : source_color = vec3(0.14, 0.46, 0.80);
uniform vec3 horizon : source_color = vec3(0.80, 0.90, 0.94);
uniform vec3 far_sea : source_color = vec3(0.10, 0.42, 0.55);
uniform vec3 cloud_lit : source_color = vec3(1.0);
uniform vec3 cloud_shade : source_color = vec3(0.70, 0.80, 0.90);
uniform vec3 sun_colour : source_color = vec3(1.0, 0.9, 0.75);
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform vec3 to_moon = vec3(0.0, 1.0, 0.0);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float cover : hint_range(0.0, 1.0) = 0.46;
uniform sampler2D drift : filter_linear_mipmap, repeat_enable;
uniform sampler2D puff : filter_linear_mipmap, repeat_enable;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float heap(vec2 at) {
	vec2 bend = (vec2(textureLod(drift, at * 1.9 + 0.4, 0.0).r, textureLod(drift, at * 1.9 + 0.8, 0.0).r) - 0.5) * 0.10;
	return textureLod(drift, at + bend * 0.5, 0.0).r * 0.66
		+ textureLod(puff, at * 1.7 + 0.21 + bend, 0.0).r * 0.24
		+ textureLod(puff, at * 4.3 + 0.63 + bend, 0.0).r * 0.10;
}

vec3 star_light(vec3 dir) {
	vec3 grid = dir * 120.0;
	vec3 cell = floor(grid);
	float pick = hash(cell);
	if (pick < 0.982) {
		return vec3(0.0);
	}
	vec3 middle = cell + 0.5 + (vec3(hash(cell + 7.0), hash(cell + 13.0), hash(cell + 29.0)) - 0.5) * 0.5;
	float big = mix(0.16, 0.34, hash(cell + 3.0));
	float spark = smoothstep(big, 0.0, length(grid - middle));
	float twinkle = 0.75 + 0.25 * sin(TIME * (1.5 + 3.0 * pick) + pick * 900.0);
	return mix(vec3(0.72, 0.84, 1.0), vec3(1.0, 0.92, 0.78), hash(cell + 5.0)) * spark * twinkle;
}

void sky() {
	vec3 dir = EYEDIR;
	float up = max(dir.y, 0.0);
	float haze = exp(-up * 4.6);
	float near_sun = max(dot(dir, to_sun), 0.0);
	float day = 1.0 - night;

	vec3 col = mix(zenith, horizon, haze);
	col += sun_colour * (pow(near_sun, 6.0) * 0.16 + pow(near_sun, 48.0) * 0.20) * day;

	float moon_dot = dot(dir, to_moon);
	if (night > 0.01) {
		if (!AT_CUBEMAP_PASS) {
			vec3 lane = normalize(vec3(0.42, 0.36, -0.62));
			vec3 along = normalize(cross(lane, vec3(0.0, 1.0, 0.0)));
			float off = dot(dir, lane);
			vec2 on_lane = vec2(atan(dot(dir, cross(lane, along)), dot(dir, along)) * 0.32, off * 0.6);
			float milk = exp(-off * off * 14.0) * textureLod(drift, on_lane * 1.6, 0.0).r * smoothstep(0.0, 0.35, dir.y);
			col += vec3(0.10, 0.13, 0.22) * milk * milk * night * 1.3;
			col += star_light(dir) * night * smoothstep(0.02, 0.30, dir.y);
		}
		vec3 side = normalize(cross(to_moon, vec3(0.0, 1.0, 0.0)));
		float disc = smoothstep(0.99940, 0.99952, moon_dot);
		float bite = smoothstep(0.99925, 0.99950, dot(dir, normalize(to_moon + side * 0.017 + vec3(0.0, 0.009, 0.0))));
		col += vec3(1.0, 0.97, 0.88) * disc * (1.0 - bite) * night * 1.6;
		col += vec3(0.45, 0.60, 0.95) * pow(max(moon_dot, 0.0), 220.0) * night * 0.30;
	}
	col += sun_colour * smoothstep(0.99965, 0.99985, near_sun) * 6.0 * day * smoothstep(-0.02, 0.01, dir.y);

	if (dir.y > 0.0) {
		vec2 toward = to_sun.xz * 0.010;
		vec2 at = dir.xz / (dir.y + 0.17) * 0.085 + TIME * vec2(0.00055, 0.00022);
		float thick = heap(at);
		float body = smoothstep(1.0 - cover, 1.14 - cover, thick) * smoothstep(0.03, 0.20, dir.y);
		float lit = clamp((thick - heap(at + toward)) * 7.0 + 0.62, 0.0, 1.0);
		vec3 cloud = mix(cloud_shade, cloud_lit, lit) + sun_colour * pow(near_sun, 20.0) * 0.35 * day;
		col = mix(col, cloud, body * 0.88);

		float around = atan(dir.x, dir.z) / TAU;
		vec2 bank_at = vec2(around * 4.0 + TIME * 0.00012, dir.y * 1.7);
		float tall = textureLod(drift, vec2(around * 3.0, 0.37), 0.0).r;
		float bank = heap(bank_at) * 0.75 + tall * 0.55;
		float rise = smoothstep(0.0, 0.05, bank - 0.60 - dir.y * 3.1);
		float bank_lit = clamp((bank - heap(bank_at + vec2(0.0, 0.03)) * 0.75 - tall * 0.55) * 5.0 + 0.45 + dir.y * 2.0, 0.0, 1.0);
		vec3 bank_col = mix(mix(cloud_shade, horizon, 0.45), cloud_lit, bank_lit);
		col = mix(col, bank_col, rise * smoothstep(0.0, 0.035, dir.y) * 0.85);
	} else {
		col = mix(horizon, far_sea, smoothstep(0.0, -0.05, dir.y));
	}
	COLOR = col;
}
