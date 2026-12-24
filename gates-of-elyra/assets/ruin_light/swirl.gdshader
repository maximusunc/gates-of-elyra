shader_type canvas_item;
render_mode unshaded, blend_add;
// The slow turning light in a portal's stone ring, and its glow on what's round it. Its colour is the portal's own.
varying flat vec4 mine;

void vertex() { mine = COLOR; }

void fragment() {
	vec2 q = (UV - 0.5) * vec2(64.0, 72.0) / vec2(13.0, 16.5);     // 1 = the ring's inner edge
	float r = length(q), a = atan(q.y, q.x);
	float arms = 0.5 + 0.5 * sin(a * 2.0 + r * 5.5 - TIME * 1.1);
	float fine = 0.5 + 0.5 * sin(a * 3.0 - r * 9.0 + TIME * 0.7);
	float in_it = smoothstep(1.04, 0.86, r);
	float glow = exp(-max(r - 0.8, 0.0) * 2.4) * 0.16 * smoothstep(2.1, 1.3, r);
	float lit = in_it * (0.16 + 0.34 * arms * (0.6 + 0.4 * fine) + 0.75 * exp(-r * r * 7.0));
	COLOR = vec4(mine.rgb * (lit + glow) * (0.94 + 0.06 * sin(TIME * 1.7)), 1.0);
}
