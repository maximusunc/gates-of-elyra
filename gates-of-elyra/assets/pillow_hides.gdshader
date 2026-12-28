shader_type canvas_item;
render_mode unshaded, blend_mul;
// PillowGround's map: where the big fire can't be seen from, for what stands in the way (blue).
uniform vec4 things[32];          // x, y from the fire over the flat ground, how wide
uniform int count = 0;
varying vec2 at;
void vertex() { at = VERTEX / vec2(1.0, 0.682); }
void fragment() {
	float hid = 1.0;
	for (int i = 0; i < count; i++) {
		vec4 t = things[i];
		float l = length(t.xy);
		vec2 way = t.xy / max(l, 0.001);
		float on = dot(at, way) - l;
		if (on <= 0.0) continue;
		hid *= 1.0 - 0.8 * smoothstep(0.0, 10.0, on) * smoothstep(t.z * (1.05 + on / 160.0), t.z * 0.45, abs(at.x * way.y - at.y * way.x)) * smoothstep(220.0, 40.0, on);
	}
	COLOR = vec4(1.0, 1.0, mix(1.0, hid, smoothstep(420.0, 380.0, length(at))), 1.0);
}
