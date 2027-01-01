shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/sea.gdshaderinc"

/// A print pressed into sand. It multiplies what lies below it: the hollow is
/// darker, the rim away from the sun a little lighter, and it softens with age.
uniform float life = 55.0;
uniform vec3 to_sun = vec3(0.4, 0.8, 0.3);

varying flat vec4 mark;
varying flat vec2 sun_side;

float egg(vec2 p, vec2 middle, vec2 radius) {
	return length((p - middle) / radius) - 1.0;
}

float shoe(vec2 p) {
	float ball = egg(p, vec2(0.05, 0.40), vec2(0.62, 0.50));
	float heel = egg(p, vec2(-0.02, -0.62), vec2(0.46, 0.32));
	float arch = egg(p, vec2(0.14, -0.12), vec2(0.36, 0.60));
	return min(min(ball, heel), arch);
}

float paw(vec2 p) {
	float pad = egg(p, vec2(0.0, -0.30), vec2(0.48, 0.40));
	float toes = min(min(egg(p, vec2(-0.56, 0.12), vec2(0.20, 0.27)), egg(p, vec2(0.56, 0.12), vec2(0.20, 0.27))),
		min(egg(p, vec2(-0.20, 0.52), vec2(0.20, 0.28)), egg(p, vec2(0.20, 0.52), vec2(0.20, 0.28))));
	return min(pad, toes);
}

float hollow(vec2 p, float blur) {
	float edge = mark.z < 0.5 ? shoe(p) : paw(p);
	return smoothstep(0.10 + blur, -0.22 - blur, edge);
}

void vertex() {
	mark = INSTANCE_CUSTOM;
	vec3 side = normalize(MODEL_MATRIX[0].xyz);
	vec3 ahead = normalize(MODEL_MATRIX[2].xyz);
	sun_side = vec2(dot(to_sun, side), -dot(to_sun, ahead));
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	seen.xyz *= 1.0 - 0.02 / max(length(seen.xyz), 0.2);
	POSITION = PROJECTION_MATRIX * seen;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	p.x *= mark.y > 0.5 ? 1.0 : -1.0;
	float age = sea_clock - mark.x;
	float fade = (1.0 - smoothstep(life * 0.35, life, age)) * mark.w * smoothstep(0.0, 0.08, age);
	float blur = 0.22 * age / life;
	float deep = hollow(p, blur);
	vec2 slope = vec2(hollow(p + vec2(0.08, 0.0), blur) - hollow(p - vec2(0.08, 0.0), blur),
		hollow(p + vec2(0.0, 0.05), blur) - hollow(p - vec2(0.0, 0.05), blur));
	slope.x *= mark.y > 0.5 ? 1.0 : -1.0;
	float lit = dot(slope, sun_side);
	vec3 tone = mix(vec3(1.0), vec3(0.70, 0.64, 0.58), deep) * (1.0 + clamp(lit, -0.5, 0.5) * 0.42);
	ALBEDO = mix(vec3(1.0), tone, clamp(fade, 0.0, 1.0));
}
