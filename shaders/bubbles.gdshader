shader_type particles;

#include "res://shaders/sea.gdshaderinc"

/// Air on its way up. Bubbles wobble, grow as the pressure falls, drift with
/// the current and end at the surface.
uniform float surface = -0.25;
uniform float spread = 0.05;
uniform float rush = 1.15;

float rand(uint seed) {
	seed = (seed ^ 61u) ^ (seed >> 16u);
	seed *= 9u;
	seed = seed ^ (seed >> 4u);
	seed *= 0x27d4eb2du;
	return float(seed ^ (seed >> 15u)) / 4294967295.0;
}

void start() {
	float a = rand(NUMBER * 3u + RANDOM_SEED);
	float b = rand(NUMBER * 7u + RANDOM_SEED + 1u);
	float c = rand(NUMBER * 11u + RANDOM_SEED + 2u);
	CUSTOM = vec4(a, b, c, mix(0.35, 1.0, c * c));
	TRANSFORM = EMISSION_TRANSFORM;
	TRANSFORM[3].xyz += (vec3(a, b, c) - 0.5) * spread;
	TRANSFORM[0].xyz = vec3(CUSTOM.w, 0.0, 0.0);
	TRANSFORM[1].xyz = vec3(0.0, CUSTOM.w, 0.0);
	TRANSFORM[2].xyz = vec3(0.0, 0.0, CUSTOM.w);
	VELOCITY = EMITTER_VELOCITY * 0.35 + vec3(0.0, 0.25, 0.0);
	COLOR = vec4(1.0);
}

void process() {
	vec3 at = TRANSFORM[3].xyz;
	float turn = TIME * (5.0 + 4.0 * CUSTOM.x) + CUSTOM.y * 6.28;
	vec3 wobble = vec3(cos(turn), 0.0, sin(turn)) * 0.22 * (1.2 - CUSTOM.w);
	vec3 wanted = sea_current(at) + wobble + vec3(0.0, rush * (0.75 + 0.45 * CUSTOM.w), 0.0);
	VELOCITY = mix(VELOCITY, wanted, 1.0 - exp(-5.0 * DELTA));
	float grown = CUSTOM.w * (1.0 + 0.35 * LIFETIME * float(1) * 0.1);
	TRANSFORM[0].xyz = vec3(grown, 0.0, 0.0);
	TRANSFORM[1].xyz = vec3(0.0, grown * (0.82 + 0.14 * sin(turn * 1.7)), 0.0);
	if (at.y > surface + sea_height(at.xz) - 0.03) {
		ACTIVE = false;
	}
}
