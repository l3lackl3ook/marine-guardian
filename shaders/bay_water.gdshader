shader_type spatial;
render_mode depth_draw_always, cull_disabled, specular_schlick_ggx, diffuse_lambert;

#include "res://shaders/sea.gdshaderinc"

/// The surface of the bay. Seen from above it bends and tints what lies below,
/// gathers foam where it meets sand or posts and mirrors the sky. Seen from
/// below it is the bright rippling ceiling of a dive.
uniform vec3 shallow : source_color = vec3(0.16, 0.66, 0.66);
uniform vec3 deep : source_color = vec3(0.012, 0.150, 0.250);
uniform vec3 absorb = vec3(0.52, 0.155, 0.115);
uniform vec4 rings[24];
uniform sampler2D ripples_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ripples_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 at;

/// Slope of all rings at a point, and in z how much foam their crests carry.
vec3 ringing(vec2 p) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		float age = sea_clock - rings[i].z;
		if (age > 3.2) {
			continue;
		}
		vec2 out_to = p - rings[i].xy;
		float far = length(out_to);
		float x = far - (0.12 + 0.85 * age);
		float hump = exp(-x * x * 26.0) * exp(-age * 1.35) * rings[i].w;
		sum.xy += out_to / max(far, 0.05) * sin(x * 17.0) * hump;
		sum.z += hump * max(cos(x * 17.0), 0.0);
	}
	return sum;
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float calm = exp(-length(world.xz - CAMERA_POSITION_WORLD.xz) * 0.006);
	VERTEX.y += sea_height(world.xz) * calm;
	at = world;
}

vec3 behind(vec2 uv, mat4 unproject, mat4 to_world) {
	float raw = textureLod(depths, uv, 0.0).r;
	vec4 seen = unproject * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return (to_world * vec4(seen.xyz / seen.w, 1.0)).xyz;
}

void fragment() {
	float away = length(VERTEX);
	float calm = exp(-away * 0.010);
	vec3 bump = (texture(ripples_a, at.xz * 0.085 + sea_clock * vec2(0.012, 0.008)).rgb
		+ texture(ripples_b, at.xz * 0.21 + sea_clock * vec2(-0.017, 0.013)).rgb
		+ texture(ripples_a, at.zx * 0.021 - sea_clock * vec2(0.004, 0.006)).rgb) * 2.0 - 3.0;
	vec3 ring = away < 40.0 ? ringing(at.xz) : vec3(0.0);
	vec3 world_normal = normalize(vec3(bump.x * 0.16 + ring.x, 1.0, bump.y * 0.16 + ring.y));
	vec2 wobble = bump.xy * 0.018 * calm;

	if (FRONT_FACING) {
		NORMAL = normalize((VIEW_MATRIX * vec4(mix(vec3(0.0, 1.0, 0.0), world_normal, mix(0.35, 1.0, calm)), 0.0)).xyz);
		vec2 uv = SCREEN_UV + wobble;
		vec3 bed = behind(uv, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
		if (bed.y > at.y) {
			uv = SCREEN_UV;
			bed = behind(uv, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
		}
		float below = max(at.y - bed.y, 0.0);
		float path = distance(bed, at);
		vec3 clear = exp(-absorb * min(path, 90.0) * 0.55);
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float mirror = 0.02 + 0.98 * pow(1.0 - facing, 5.0);

		float speck = texture(foam_noise, at.xz * 0.16 + sea_clock * 0.010).r;
		float grain = texture(foam_noise, at.xz * 0.62 - sea_clock * 0.014).r;
		float shore = below + (speck - 0.5) * 0.34;
		float roll = sin(shore * 9.0 + sea_clock * 0.85) * 0.5 + 0.5;
		float foam = smoothstep(0.17, 0.03, shore);
		foam = max(foam, smoothstep(0.80, 1.0, roll) * smoothstep(1.05, 0.15, shore) * 0.75);
		foam *= smoothstep(0.20, 0.52, grain + (0.30 - shore) * 0.5) * calm;
		foam = clamp(foam + ring.z * 0.55 * smoothstep(0.35, 0.65, grain), 0.0, 0.92);

		vec3 seabed = textureLod(scene, uv, 0.0).rgb * clear;
		vec3 body = mix(deep, shallow, exp(-below * 0.21));
		ALBEDO = mix(body * (1.0 - clear.g) * (1.0 - mirror), vec3(0.93, 0.97, 0.98), foam);
		EMISSION = seabed * (1.0 - mirror) * (1.0 - foam);
		ROUGHNESS = mix(mix(0.24, 0.07, calm), 0.9, foam);
		SPECULAR = 0.32 * (1.0 - foam);
	} else {
		vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float window = smoothstep(0.52, 0.80, abs(view.y) + bump.x * 0.10);
		float sparkle = pow(clamp(bump.x * bump.y * 0.5 + 0.55, 0.0, 1.0), 3.0);
		vec3 sky = textureLod(scene, SCREEN_UV + wobble * 2.5, 0.0).rgb;
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		EMISSION = mix(mix(deep, shallow, 0.55) * 0.7, sky * vec3(0.72, 0.95, 0.98) + 0.10 * sparkle, window) + shallow * sparkle * 0.25;
	}
}
