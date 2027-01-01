shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

/// Sea sparkle: plankton that flashes where something moves the water. With
/// `mesh_lines` it traces the net that swings below.
uniform vec4 tint : source_color = vec4(0.16, 0.62, 1.0, 1.0);
uniform float strength = 0.0;
uniform float mesh_lines : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	vec2 sway = vec2(texture(noise, p * 0.013 + TIME * 0.006).r, texture(noise, p * 0.013 - TIME * 0.005 + 0.4).r) - 0.5;
	float swell = 0.55 + 0.45 * sin(TIME * 0.5 + p.x * 0.09 + sway.x * 5.0);
	vec2 cell = abs(fract((p + sway * 9.0) * 0.36) - 0.5);
	float cords = smoothstep(0.09, 0.0, min(cell.x, cell.y)) * mesh_lines;
	float grain = texture(noise, p * 0.21 + sway * 0.6).r;
	float stars = smoothstep(0.66, 0.9, texture(noise, p * 0.55 + vec2(TIME * 0.02, -TIME * 0.015)).r * (0.75 + 0.5 * grain));
	vec2 edge = smoothstep(vec2(0.0), vec2(0.16), UV) * smoothstep(vec2(0.0), vec2(0.16), 1.0 - UV);
	float glow = (cords * 0.9 + stars * 1.6 + 0.10 + 0.22 * smoothstep(0.45, 0.8, grain)) * swell * edge.x * edge.y;
	ALBEDO = mix(tint.rgb, vec3(0.75, 0.95, 1.0), clamp(stars * 0.6, 0.0, 1.0)) * glow * strength * 1.8;
}
