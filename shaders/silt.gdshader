shader_type particles;

#include "res://shaders/sea.gdshaderinc"

/// Grains thrown up from the bottom: fast at first, then carried by the water.
uniform vec3 push = vec3(0.0);
uniform float strength = 0.6;

float rand(uint seed) {
	seed = (seed ^ 61u) ^ (seed >> 16u);
	seed *= 9u;
	seed = seed ^ (seed >> 4u);
	seed *= 0x27d4eb2du;
	return float(seed ^ (seed >> 15u)) / 4294967295.0;
}

void start() {
	float a = rand(NUMBER * 3u + RANDOM_SEED) * 6.2831;
	float b = rand(NUMBER * 5u + RANDOM_SEED + 9u);
	float c = rand(NUMBER * 13u + RANDOM_SEED + 4u);
	CUSTOM = vec4(a, b, c, 0.0);
	TRANSFORM = EMISSION_TRANSFORM;
	TRANSFORM[3].xyz += vec3(cos(a), 0.0, sin(a)) * b * 0.22;
	VELOCITY = (vec3(cos(a), 0.0, sin(a)) * mix(0.25, 0.95, b) + vec3(0.0, mix(0.10, 0.55, c), 0.0) + push * 0.6) * strength;
	COLOR = vec4(1.0, 1.0, 1.0, 0.0);
}

void process() {
	CUSTOM.w += DELTA / LIFETIME;
	float age = clamp(CUSTOM.w, 0.0, 1.0);
	vec3 carried = sea_current(TRANSFORM[3].xyz) + vec3(0.0, -0.035, 0.0);
	VELOCITY = mix(VELOCITY, carried, 1.0 - exp(-2.4 * DELTA));
	float size = mix(0.45, 2.7, sqrt(age)) * mix(0.7, 1.2, CUSTOM.y) * mix(0.7, 1.15, strength);
	TRANSFORM[0].xyz = vec3(size, 0.0, 0.0);
	TRANSFORM[1].xyz = vec3(0.0, size, 0.0);
	TRANSFORM[2].xyz = vec3(0.0, 0.0, size);
	COLOR.a = smoothstep(0.0, 0.06, age) * (1.0 - smoothstep(0.30, 1.0, age)) * 0.46 * strength;
}
