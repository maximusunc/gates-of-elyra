shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A person drawn live, step 3, in the smooth styles: four by four painted texels (rig3d_person_paint) averaged into one, and
// set in the sheet. The pictures stand side by side in the strip and one above another in the sheet.
uniform sampler2D painted : filter_nearest, repeat_disable;
uniform vec2 size = vec2(64.0, 440.0);     // this quad's, in the sheet's texels
uniform vec2 cell = vec2(64.0, 88.0);      // a picture's

void fragment() {
	vec2 at = floor(UV * size);
	float row = floor(at.y / cell.y);
	ivec2 from = ivec2(int(row * cell.x + at.x), int(at.y - row * cell.y)) * 4;
	vec4 sum = vec4(0.0);
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			sum += texelFetch(painted, from + ivec2(x, y), 0);
		}
	}
	COLOR = sum.a > 0.0 ? vec4(sum.rgb / sum.a, sum.a / 16.0) : vec4(0.0);
}
