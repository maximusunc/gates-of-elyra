shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled;
// Its scent: how an ant would know where it had got to, whatever stands between. On the companion itself, and on the trail it leaves.
uniform vec4 colour : source_color = vec4(1.0, 0.72, 0.25, 1.0);
uniform float strength = 0.0;
uniform float ribbon = 0.0;
void fragment() {
	float a = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5) * 0.9 + 0.22;
	if (ribbon > 0.5) {
		float x = abs(UV.x * 2.0 - 1.0);
		a = (1.0 - x * x) * UV.y * (0.55 + 0.25 * sin(UV2.x * 5.0 - TIME * 4.0));
	}
	ALBEDO = colour.rgb * a * strength;
}
