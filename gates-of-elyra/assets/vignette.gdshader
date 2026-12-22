shader_type canvas_item;
// A soft, screen-space vignette: darkens the corners so the eye settles toward the
// middle of the frame and the world feels lit rather than evenly flat. Drawn on a
// full-screen ColorRect; UV runs 0..1 across the rect. Presentation-only.

uniform float strength : hint_range(0.0, 1.0) = 0.34;
uniform vec4 tint : source_color = vec4(0.06, 0.05, 0.10, 1.0);
// Scanlines (Ohmstead): one screen row in every `scan_px` is darkened by `scan_strength`. Off (0) everywhere else.
uniform float scan_strength : hint_range(0.0, 1.0) = 0.0;
uniform float scan_px = 3.0;
// A print's sky (Drifthallow): a band of colour at the top of the picture, wiped out downward by hand, the plank's grain
// showing in it (`plank`, green). Off (0) everywhere else.
uniform float wipe_strength : hint_range(0.0, 1.0) = 0.0;
uniform float wipe_to = 0.4;
uniform vec4 wipe_tint : source_color = vec4(0.1, 0.2, 0.36, 1.0);
uniform sampler2D plank : repeat_enable, filter_linear;
// A pane in front of the picture (Stillglass): two soft slanting gleams and a bright bevelled edge, still while the world
// moves behind it. Off (0) everywhere else.
uniform float pane : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float dist = length(UV - vec2(0.5)) * 1.41421356;
	float v = smoothstep(0.45, 1.0, dist) * strength;
	float scan = step(fract(FRAGCOORD.y / scan_px), 1.0 / scan_px) * scan_strength;
	// two darkenings laid over each other: the corner tint, and a black line
	float a = v + scan - v * scan;
	vec3 c = tint.rgb * (v / max(a, 0.0001));
	if (wipe_strength > 0.0 && UV.y < wipe_to) {
		float grain = texture(plank, vec2(UV.x * 1.1, UV.y * 1.25)).g;
		float k = 1.0 - UV.y / wipe_to;
		float w = wipe_strength * k * k * (3.0 - 2.0 * k) * (0.82 + 0.36 * grain);
		c = (c * a * (1.0 - w) + wipe_tint.rgb * w) / max(a + w - a * w, 0.0001);
		a = a + w - a * w;
	}
	if (pane > 0.0) {
		float d = UV.x + UV.y * 0.42;
		float gleam = smoothstep(0.16, 0.24, d) * smoothstep(0.44, 0.34, d) + 0.6 * smoothstep(0.49, 0.52, d) * smoothstep(0.58, 0.54, d);
		gleam *= mix(1.0, 0.25, UV.y);
		vec2 rim = min(UV, 1.0 - UV) * vec2(1.7778, 1.0);
		float bevel = (1.0 - smoothstep(0.0, 0.006, min(rim.x, rim.y)));
		float g = clamp(gleam * 0.15 + bevel * 0.30, 0.0, 1.0) * pane;
		c = (c * a * (1.0 - g) + vec3(1.0, 1.0, 0.98) * g) / max(a + g - a * g, 0.0001);
		a = a + g - a * g;
	}
	COLOR = vec4(c, a);
}
