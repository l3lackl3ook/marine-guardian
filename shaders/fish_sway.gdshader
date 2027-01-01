shader_type spatial;
render_mode cull_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform bool has_skin = false;
uniform bool vertex_paint = false;
uniform bool flaps = false;
uniform float phase = 0.0;
uniform float effort = 1.0;
uniform float nose = -0.5;
uniform float tail = 0.5;
uniform float half_width = 0.5;
/// Fish in a school carry their own phase and effort.
uniform bool school = false;

void vertex() {
	float length_z = abs(tail - nose);
	float along = clamp(abs(VERTEX.z - nose) / length_z, 0.0, 1.0);
	float beat = school ? INSTANCE_CUSTOM.x * 6.283 : phase;
	float work = school ? INSTANCE_CUSTOM.y : effort;
	if (flaps) {
		float reach = clamp((abs(VERTEX.x) / half_width - 0.45) / 0.55, 0.0, 1.0);
		VERTEX.y += sin(TIME * 1.7 + beat - reach * 0.9) * reach * reach * half_width * 0.42;
		VERTEX.z += sign(nose) * cos(TIME * 1.7 + beat) * reach * half_width * 0.12;
	} else {
		VERTEX.x += sin(TIME * 8.0 + beat - along * 3.4) * along * along * length_z * (0.05 + 0.035 * work);
	}
}

void fragment() {
	vec3 colour = tint.rgb;
	if (has_skin) {
		colour *= texture(skin, UV).rgb;
	}
	if (vertex_paint) {
		colour *= COLOR.rgb;
	}
	ALBEDO = colour;
	ROUGHNESS = 0.42;
	SPECULAR = 0.35;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
