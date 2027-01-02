shader_type canvas_item;
render_mode unshaded;
// One footprint pressed in clay, into the small map the floor reads (PillowPrints): a flat sole with a lip of clay pushed up round it. Clay doesn't spring back: it
// stays as it is for a good while and then is smoothed over.
uniform float now = 0.0;
uniform float lasts = 90.0;
varying float depth;
varying vec2 way;

void vertex() {
	float age = clamp((now - INSTANCE_CUSTOM.x) / lasts, 0.0, 1.0);
	depth = INSTANCE_CUSTOM.y * (1.0 - smoothstep(0.6, 1.0, age));
	way = INSTANCE_CUSTOM.zw;
	if (depth < 0.01) VERTEX = vec2(0.0);
}

void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	d.y *= 1.0 - 0.22 * d.x;                         // (wider at the toes)
	float r = length(d) / 0.45;
	float wall = smoothstep(0.55, 0.92, r) * smoothstep(1.16, 0.96, r);      // down into it
	float lip = smoothstep(1.0, 1.25, r) * smoothstep(1.75, 1.3, r);         // and down again outside the lip
	vec2 out_ = d / max(length(d), 0.01);
	vec2 lean = vec2(out_.x * way.x - out_.y * way.y, out_.x * way.y + out_.y * way.x);
	float a = smoothstep(1.9, 1.5, r) * min(1.0, depth * 1.3);
	COLOR = vec4(clamp(lean * (wall - 0.55 * lip), -1.0, 1.0) * 0.5 + 0.5, smoothstep(1.05, 0.7, r), a);
}
