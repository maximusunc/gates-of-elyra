shader_type canvas_item;
//
// CRISP PIXELS: draws a dense pixel-art sheet (two sheet pixels to a game pixel: the animals baked from 3D rigs) with
// every pixel the same size, at any screen scale. The canvas is stretched to fit the screen, so one sheet pixel often
// lands on one and a half screen pixels; plain nearest sampling then draws some of them two wide and some one,
// which crawls as the animal moves, and plain linear sampling blurs the lot. Here the inside of each sheet pixel is
// its flat colour, and only the screen pixel that straddles an edge is mixed, in proportion.
//
// Needs the node's texture_filter to be LINEAR (CrispPixels sets both). One texture read. Anything else the
// node draws (a glow, an emote) passes through as drawn.

uniform float narrowest = 760.0;   // texels: a picture less wide than this isn't a sheet
varying vec4 vcol;

void vertex() {
	vcol = COLOR;   // vertex colour times the node's modulate
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	if (px.x * narrowest < 1.0) {
		vec2 t = UV / px;                            // where we are, in sheet pixels
		vec2 w = max(fwidth(t), vec2(0.0001));       // how many of them one screen pixel covers
		vec2 e = floor(t + 0.5);                     // the nearest edge between two sheet pixels
		COLOR = texture(TEXTURE, (e + clamp((t - e) / w, -0.5, 0.5)) * px) * vcol;
	}
}
