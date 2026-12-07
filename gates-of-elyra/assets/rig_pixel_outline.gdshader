// The Pixel style's finish (RigSheets): a texel at least 0.63 opaque becomes fully opaque, anything fainter
// is dropped, and an empty texel beside the figure becomes a 1 px outline, tinted from the darkest
// neighbour (its colour at a third). Run once per sheet, on the GPU.
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// (Takes the sampled colour, not the texture: passing the built-in TEXTURE into a function isn't portable.)
vec4 solid(vec4 c) {
	return c.a > 0.63 ? vec4(c.rgb / max(c.a, 0.001), 1.0) : vec4(0.0);
}

void fragment() {
	vec4 c = solid(texture(TEXTURE, UV));
	if (c.a == 0.0) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec4 best = vec4(9.0);
		vec2 dirs[4] = vec2[](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0));
		for (int i = 0; i < 4; i++) {
			vec4 n = solid(texture(TEXTURE, UV + dirs[i] * px));
			if (n.a > 0.0 && n.r + n.g + n.b < best.r + best.g + best.b) {
				best = n;
			}
		}
		c = best.r < 9.0 ? vec4(best.rgb * 0.32, 1.0) : vec4(0.0);
	}
	COLOR = c;
}
