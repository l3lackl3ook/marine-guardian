shader_type spatial;
render_mode cull_back;

#include "res://shaders/sea.gdshaderinc"
#include "res://shaders/caustics.gdshaderinc"

/// Town earth and grass, beach and sea floor. The border between them wanders,
/// sand near the water is dark and glossy, and under it the sun draws its net.
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_bumps : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lawn : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lawn_bumps : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth_bumps : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float water = -0.25;
/// Half width, back and front line of the town. Everything outside is sand.
uniform vec3 town = vec3(54.5, -60.5, 0.0);

varying vec3 at;
varying vec3 up;
varying float net;

vec3 twice(sampler2D paint, vec2 p, float scale, float far) {
	vec2 turned = vec2(p.x * 0.83 - p.y * 0.56, p.x * 0.56 + p.y * 0.83);
	return mix(texture(paint, p * scale).rgb, texture(paint, turned * scale * 0.27).rgb, 0.30 + 0.35 * far);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
}

void fragment() {
	vec2 p = at.xz;
	float away = length(VERTEX);
	float far = smoothstep(14.0, 60.0, away);
	vec4 broad = texture(noise, p * 0.0083);
	vec4 mid = texture(noise, p * 0.047);
	vec4 fine = texture(noise, p * 0.31);

	float wander = (broad.r - 0.5) * 5.0 + (mid.b - 0.5) * 3.0;
	float inland = min(town.x - abs(p.x), min(p.y - town.y, town.z - p.y)) + wander;
	vec3 grass = twice(lawn, p, 0.33, far);
	float turf = smoothstep(0.30, 0.52, mid.g * 0.55 + broad.g * 0.45 + (fine.b - 0.5) * 0.16);
	turf *= smoothstep(-0.4, 2.6, inland + (fine.b - 0.5) * 2.2);
	turf = smoothstep(0.30, 0.70, turf + (grass.g - 0.42) * 0.9 * (1.0 - far) * step(0.02, turf));
	float soil = smoothstep(-1.6, 1.4, inland + (fine.r - 0.5) * 2.4) * (1.0 - turf);
	float beach = 1.0 - max(soil, turf);

	vec3 tone = twice(sand, p, 0.25, far) * mix(0.94, 1.05, broad.b);
	vec3 bump = texture(sand_bumps, p * 0.25).rgb * 2.0 - 1.0;
	tone = mix(tone, twice(earth, p, 0.33, far) * mix(0.92, 1.06, mid.r), soil);
	bump = mix(bump, texture(earth_bumps, p * 0.33).rgb * 2.0 - 1.0, soil);
	tone = mix(tone, grass * mix(vec3(0.90, 0.98, 0.86), vec3(1.14, 1.08, 0.96), broad.a * 0.4 + mid.r * 0.6), turf);
	bump = mix(bump, texture(lawn_bumps, p * 0.33).rgb * 2.0 - 1.0, turf);
	vec2 lean = vec2(bump.x, -bump.y) * mix(0.9, 0.25, far);

	float below = water - at.y;
	float bent = (mid.r - 0.5) * 9.0 + (broad.r - 0.5) * 14.0;
	float wave = p.y * 17.0 + p.x * 2.2 + bent;
	float ribs = smoothstep(0.25, 1.1, below) * smoothstep(0.30, 0.62, mid.b) * (1.0 - smoothstep(10.0, 30.0, away)) * step(0.5, beach);
	lean += vec2(0.13, 1.0) * cos(wave) * 0.34 * ribs;
	tone *= 1.0 + 0.09 * sin(wave) * ribs;

	float tide = water + sea_height(p);
	float soak = (1.0 - smoothstep(0.05, 0.21, at.y - water + (fine.r - 0.5) * 0.05)) * beach;
	float film = (1.0 - smoothstep(0.004, 0.045, at.y - tide)) * beach * step(below, 0.35);
	float wrack = smoothstep(0.030, 0.0, abs(at.y - water - 0.235 - (mid.g - 0.5) * 0.10)) * smoothstep(0.60, 0.80, fine.g + (mid.b - 0.5) * 0.5) * beach;
	tone = mix(tone, tone * vec3(0.66, 0.61, 0.56), soak * smoothstep(1.6, -0.1, below));
	tone = mix(tone, vec3(0.20, 0.17, 0.08), wrack * 0.75);

	vec3 normal = normalize(vec3(up.x + lean.x * (1.0 - film * 0.85), up.y, up.z + lean.y * (1.0 - film * 0.85)));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	ALBEDO = tone;
	ROUGHNESS = mix(mix(0.96, 0.50, soak), 0.14, film);
	SPECULAR = mix(0.12, 0.5, max(soak * 0.7, film));
	net = sea_net(at, water) * step(0.0, below);
}

void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 shine = LIGHT_COLOR * ATTENUATION * facing / PI;
	DIFFUSE_LIGHT += shine * (LIGHT_IS_DIRECTIONAL ? 1.0 + net : 1.0);
	float rough = max(ROUGHNESS * ROUGHNESS, 0.01);
	float middle = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	float spread = middle * middle * (rough * rough - 1.0) + 1.0;
	SPECULAR_LIGHT += shine * SPECULAR_AMOUNT * 0.05 * rough * rough / (spread * spread);
}
