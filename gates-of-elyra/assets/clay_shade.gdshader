shader_type canvas_item;
render_mode unshaded;
// Somebody's small soft shadow on the clay (ClayGround.set_shades): darkest where they touch it.
varying float dark;
void vertex() {
	dark = INSTANCE_CUSTOM.x;
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	COLOR = vec4(0.07, 0.08, 0.16, dark * (0.34 * smoothstep(1.0, 0.0, r) + 0.22 * smoothstep(0.5, 0.1, r)));
}
