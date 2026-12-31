shader_type canvas_item;
render_mode unshaded, blend_add;
// One plant's light on what's round it, into the map of all of it (GlowGround): a soft round pool.

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	COLOR = vec4(COLOR.rgb * max(exp(-dot(d, d) * 3.4) - 0.033, 0.0), 1.0);
}
