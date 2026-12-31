shader_type canvas_item;
render_mode unshaded;
// The dark under one plant, where it meets the moss (GlowWood: a square's worth is one drawing).

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = dot(d, d);
	COLOR = vec4(0.0, 0.004, 0.02, COLOR.a * smoothstep(1.0, 0.1, r));
}
