shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

/// A bubble is clear in the middle and bright at the rim, with one glint.
uniform vec3 rim : source_color = vec3(0.80, 0.97, 1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float edge = smoothstep(0.55, 0.92, r) * (1.0 - smoothstep(0.94, 1.0, r));
	float glint = smoothstep(0.24, 0.05, length(p - vec2(-0.36, -0.40)));
	float below = smoothstep(0.6, 0.2, length(p - vec2(0.30, 0.42))) * 0.25;
	ALBEDO = rim;
	ALPHA = clamp(edge * 0.75 + glint + below + 0.07 * (1.0 - step(1.0, r)), 0.0, 0.95);
}
