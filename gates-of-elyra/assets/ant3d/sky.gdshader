shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;
// The sky, and the garden too far off to be anything but soft shapes.
uniform sampler2D far_garden : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 to_sun;
varying vec3 way;
void vertex() { way = VERTEX; }
void fragment() {
	vec3 w = normalize(way);
	vec3 c = mix(vec3(0.36, 0.66, 0.82), vec3(0.13, 0.31, 0.72), smoothstep(0.02, 0.85, w.y));
	c += vec3(1.0, 0.85, 0.5) * (0.30 * pow(max(dot(w, to_sun), 0.0), 8.0) + 0.9 * pow(max(dot(w, to_sun), 0.0), 220.0));
	float round_ = atan(w.x, -w.z) / 6.28318530718;
	for (int i = 0; i < 2; i++) {
		float tall = i == 0 ? 0.62 : 0.42;
		vec4 g = textureLod(far_garden, vec2(round_ * (i == 0 ? 2.0 : 3.0) + float(i) * 0.37, clamp(1.0 - w.y / tall, 0.01, 0.99)), i == 0 ? 2.0 : 1.0);
		c = mix(c, g.rgb * (i == 0 ? 0.95 : 0.75), g.a * smoothstep(tall, tall * 0.75, w.y) * smoothstep(0.0, 0.03, w.y + 0.03) * (i == 0 ? 0.55 : 0.85));
	}
	c = mix(vec3(0.24, 0.56, 0.60) + vec3(0.42, 0.32, 0.08) * pow(max(dot(w, to_sun), 0.0), 3.0), c, smoothstep(-0.01, 0.12, w.y));
	ALBEDO = c;
}
