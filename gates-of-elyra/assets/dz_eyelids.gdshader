shader_type canvas_item;
// DOZEWOOD's NIGHT WATCH eyelids (NightWatchView): what lying back and closing, then opening, your eyes looks like. One
// quad over the whole view: an upper and a lower lid meeting in an almond, `lid` 0 open .. 1 shut, their edges soft and a
// little warm (light through the lids), and while `soft` > 0 (the sky still out of focus) a faint haze over what shows.

uniform float lid = 1.0;
uniform float soft = 0.0;
uniform float aspect = 1.7778;
uniform vec3 dark : source_color = vec3(0.025, 0.018, 0.035);
uniform vec3 warm : source_color = vec3(0.13, 0.07, 0.10);
uniform vec3 haze : source_color = vec3(0.30, 0.28, 0.46);

void fragment() {
	vec2 q = (UV - 0.5) * vec2(aspect, 1.0);
	float open = 1.0 - lid;
	float e = 0.035 + 0.09 * soft;                          // how soft the lids' edges are
	float corner = 0.5 * aspect * 1.18;                     // the almond's corners, just past the view's sides
	float x = clamp(abs(q.x) / corner, 0.0, 1.0);
	float shape = 1.0 - x * x;
	// the upper lid comes further down than the lower comes up; an almond while they're half shut, and as they open
	// the corners pull back too, until both lids are wholly past the view's edges (so nothing pops when they're hidden)
	float h = (q.y < 0.0 ? 0.78 : 0.66) * open * shape + smoothstep(0.6, 1.0, open) * 0.9 * (1.0 - shape) - (1.0 - open) * 1.3 * e;
	float d = abs(q.y) - h;                                 // > 0: under a lid
	float cover = smoothstep(-e, e, d);
	vec3 lidc = mix(warm, dark, smoothstep(0.0, 0.05 + e, d));
	float hz = soft * 0.28 * (1.0 - cover);
	COLOR = vec4(mix(haze, lidc, cover), max(cover, hz));
}
