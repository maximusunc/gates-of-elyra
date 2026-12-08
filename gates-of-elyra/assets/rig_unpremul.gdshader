// The smooth styles' finish (RigSheets): the poses are drawn with antialiasing into a viewport, whose picture
// comes out premultiplied (colour already times coverage). This copies it into the sheet with the coverage
// taken back out, so the sheet draws with ordinary blending and no dark rim. Run once per sheet, on the GPU.
shader_type canvas_item;
render_mode unshaded, blend_disabled;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = c.a > 0.0 ? vec4(c.rgb / c.a, c.a) : vec4(0.0);
}
