shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, depth_test_inverted;
// Your companion's scent on itself: how an ant would know where it had got to. Only what's hidden of it glows: a picket or a blade of grass
// in front of it, never itself in plain sight. (`clear`: what stands less than this in front of it doesn't count, itself above all.)
uniform vec4 colour : source_color = vec4(1.0, 0.72, 0.25, 1.0);
uniform float strength = 0.0;
uniform float clear = 0.7;

void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
	vec4 nearer = PROJECTION_MATRIX * vec4(v * max(1.0 - clear / max(length(v), 0.01), 0.05), 1.0);
	POSITION.z = nearer.z / nearer.w * POSITION.w;
}

void fragment() {
	float a = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5) * 0.9 + 0.22;
	ALBEDO = colour.rgb * a * strength;
}
