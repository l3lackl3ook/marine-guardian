shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.86, 0.45, 1.0);

void vertex() {
	mat4 facing = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	facing = facing * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
}

void fragment() {
	vec2 at = abs(UV * 2.0 - 1.0);
	float star = max(0.0, 1.0 - pow(at.x, 0.45) - pow(at.y, 0.45) * 0.35) + max(0.0, 1.0 - pow(at.y, 0.45) - pow(at.x, 0.45) * 0.35);
	float core = smoothstep(0.35, 0.0, length(at));
	ALBEDO = tint.rgb * (star * 1.2 + core);
	ALPHA = clamp(star + core * 0.8, 0.0, 1.0);
}
