shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

/// The blue light as it looks from the shore: a low dome over the water with
/// bright, slowly swaying edges inside. Always turns to the viewer.
uniform vec4 tint : source_color = vec4(0.16, 0.62, 1.0, 1.0);
uniform float strength = 0.0;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 towards = CAMERA_POSITION_WORLD - centre;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), vec3(towards.x, 0.0, towards.z)));
	vec3 world = centre + right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;
	float breath = 0.75 + 0.25 * sin(TIME * 0.7);
	float wide = exp(-x * x * 4.5);
	float dome = wide * exp(-y * 4.2) * 0.42;
	float edges = 0.0;
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		float drift = texture(noise, vec2(x * 0.22 + k * 0.31, TIME * 0.02 + k * 0.17)).r - 0.5;
		float hem = 0.045 + 0.055 * k + drift * 0.16;
		float width = 0.012 + 0.010 * texture(noise, vec2(x * 0.9 - TIME * 0.03, k * 0.4)).r;
		edges += smoothstep(width, 0.0, abs(y - hem)) * smoothstep(0.35, 0.75, texture(noise, vec2(x * 0.7 + TIME * 0.025 + k, 0.2)).r + 0.25);
	}
	float fade = smoothstep(1.0, 0.72, abs(x)) * smoothstep(1.0, 0.6, y);
	ALBEDO = mix(tint.rgb, vec3(0.70, 0.93, 1.0), clamp(edges * 0.6, 0.0, 1.0)) * (dome + edges * wide * 0.9) * breath * fade * strength * 1.5;
}
