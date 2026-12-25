shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// Pollen in the sun, drifting round wherever you look.
uniform vec3 around;
varying float a;
void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	vec3 box = vec3(9.0, 4.0, 9.0);
	vec3 at = home + vec3(TIME * 0.10 + sin(TIME * 0.5 + home.z * 3.0) * 0.2, sin(TIME * 0.4 + home.x * 5.0) * 0.25, TIME * 0.05);
	at = around + mod(at - around + box * 0.5, box) - box * 0.5;
	at.y = 0.15 + mod(home.y + TIME * 0.03, 3.6);
	vec4 v = VIEW_MATRIX * vec4(at, 1.0);
	a = smoothstep(4.4, 3.0, length(at.xz - around.xz)) * smoothstep(0.5, 1.2, -v.z) * (0.6 + 0.4 * sin(TIME * 1.7 + home.x * 9.0));
	v.xy += VERTEX.xy * (0.010 + 0.016 * fract(home.x * 7.3));
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(1.0, 0.92, 0.55) * smoothstep(1.0, 0.1, d) * a * 0.7;
}
