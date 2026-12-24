shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// The light turning in the doorway home.
uniform vec4 colour : source_color = vec4(0.86, 0.92, 0.62, 1.0);
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x);
	float t = sin(a * 3.0 + r * 7.0 - TIME * 1.3) * 0.5 + 0.5;
	float u = sin(a * 5.0 - r * 11.0 + TIME * 0.8) * 0.5 + 0.5;
	ALBEDO = colour.rgb * (0.16 + 0.42 * t * u + 0.5 * smoothstep(0.75, 0.0, r) * t) * smoothstep(1.0, 0.86, r) * smoothstep(0.6, 3.0, distance(CAMERA_POSITION_WORLD, wp));      // (gone when you're at it)
}
