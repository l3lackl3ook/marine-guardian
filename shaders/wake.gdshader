shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;

#include "res://shaders/sea.gdshaderinc"

/// Churned water behind a hull: a bubbling lane in the middle that dies first
/// and two crests of foam at the edges that run apart.
uniform sampler2D froth : filter_linear_mipmap, repeat_enable;

varying vec3 at;

void vertex() {
	at = VERTEX;
	float calm = exp(-length(at.xz - CAMERA_POSITION_WORLD.xz) * 0.006);
	VERTEX.y += sea_height(at.xz) * calm + 0.025;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float age = COLOR.r;
	float force = COLOR.g;
	float across = abs(UV.x);
	float grain = texture(froth, at.xz * 0.31 + sea_clock * vec2(0.006, -0.004)).r * 0.6
		+ texture(froth, at.zx * 0.83 - sea_clock * 0.011).r * 0.4;
	float lane = (1.0 - smoothstep(0.25, 0.75, across)) * (1.0 - smoothstep(0.05, 0.55, age));
	float crest = smoothstep(0.52, 0.86, across) * (1.0 - smoothstep(0.90, 1.0, across)) * (1.0 - smoothstep(0.25, 1.0, age));
	float foam = max(lane * 0.95, crest * 0.8) * force;
	ALPHA = clamp(foam * smoothstep(0.62 - foam * 0.55, 0.78, grain + foam * 0.12), 0.0, 0.92);
	ALBEDO = vec3(0.93, 0.97, 0.98);
	ROUGHNESS = 1.0;
}
