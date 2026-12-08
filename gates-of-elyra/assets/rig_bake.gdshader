// The rig's sheet bake (RigSheets): plain fills pass through; a patterned style's shading area carries its
// pattern-space position in UV (offset by 10000 for hatching, 20000 for dots, RigPainter) and the pattern is
// drawn here per pixel, instead of as thousands of little polygons.
shader_type canvas_item;
render_mode unshaded;

const float HATCH_W = 1.1 / 7.0;   // the hatch line's width, as a share of its tile
const float DOT_R = 2.0 / 7.0;     // the dot's radius, as a share of its tile

void fragment() {
	vec4 c = COLOR;
	if (UV.x > 5000.0) {
		bool dots = UV.x > 15000.0;
		vec2 p = UV - vec2(dots ? 20000.0 : 10000.0, 0.0);
		vec2 f = fract(p);
		float w = max(fwidth(p.x), 0.001);
		float cover;
		if (dots) {
			float d = length(f - vec2(0.5));
			cover = 1.0 - smoothstep(DOT_R - w * 0.5, DOT_R + w * 0.5, d);
		} else {
			// a line on the tile's left edge, its two sides softened by a pixel's width
			cover = max(1.0 - smoothstep(HATCH_W - w * 0.5, HATCH_W + w * 0.5, f.x), smoothstep(1.0 - w, 1.0, f.x));
		}
		c.a *= cover;
	}
	COLOR = c;
}
