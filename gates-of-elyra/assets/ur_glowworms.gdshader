// UNDERROOT's glow-worms (docs/worlds/underroot.md): tiny blue-green lights coming out on the roots overhead in the
// Lantern Room, drawn over the dark (one quad, a child of the MistVeil's layer). `level` (0..1.3) is how far out
// they've come: each cell of a coarse grid holds one glow-worm with its own threshold, so more appear as it rises, in
// the same places every time. They twinkle slowly. Fades out at the room's edges.
shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float level = 0.0;
uniform float time = 0.0;
uniform vec2 size = vec2(480.0, 240.0);
uniform float cell = 7.0;
uniform float edge = 50.0;
uniform vec3 color = vec3(0.55, 0.95, 1.0);

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 c = floor(local / cell);
	float h = hash(c);
	float h2 = hash(c + 17.0);
	float h3 = hash(c + 41.0);
	// each cell's worm shows once the level passes its threshold (a thin scatter: about one cell in three)
	float thresh = h * 3.0;
	float on = smoothstep(thresh, thresh + 0.12, level);
	vec2 at = (c + 0.36 + 0.28 * vec2(h2, h3)) * cell;
	float d = length(local - at);
	// a scratched spark: a small dot, and on about every other one six fine ticks standing off it
	float dot_a = 1.0 - smoothstep(0.35, 0.8 + h2 * 0.35, d);
	vec2 off = local - at;
	float turn = fract((atan(off.y, off.x) + h * 6.2832) * 0.95493);
	float halo = (1.0 - smoothstep(0.10, 0.24, abs(turn - 0.5) * d * 1.05)) * smoothstep(1.0, 1.2, d) * (1.0 - smoothstep(1.9, 2.3, d)) * 0.6 * step(0.5, h3);
	float twinkle = 0.55 + 0.45 * sin(time * (0.6 + h3 * 1.2) + h * 6.2832);
	float ex = min(min(local.x, size.x - local.x), min(local.y, size.y - local.y));
	float fade = smoothstep(0.0, edge, ex);
	float a = (dot_a + halo) * on * twinkle * fade * 0.9;
	COLOR = vec4(color * a, a);
}
