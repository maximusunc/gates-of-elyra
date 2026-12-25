// Reading a person's facts back (rig3d_person_code.gdshader). The strip holds several pictures side by side; a texel outside
// its own picture's box (left, top, right, bottom) counts as empty, so neighbours never touch.
uniform sampler2D code : filter_nearest, repeat_disable;
uniform vec2 cell = vec2(256.0, 352.0);    // one place in the strip, in texels
uniform float wide = 1.0;                  // how many places a picture takes (lying across: two)
uniform int first_mark = 99;               // the first of the model's own marks among the parts (PlayerStudio._dress)
uniform float cut[5];                      // per picture: how far down it goes (seated with their back to us, less)

struct Fact {
	int part;       // 0: nothing there
	float far;      // in units
	int marks;      // 1: in the shade; 2: where the hair shines, or a far arm or leg
};

ivec4 box_of(ivec2 p) {
	int w = int(cell.x * wide + 0.5);
	int n = p.x / w;
	return ivec4(n * w, 0, (n + 1) * w, int(cut[min(n, 4)] + 0.5));
}

Fact fact(ivec2 p, ivec4 box) {
	Fact f;
	f.part = 0;
	f.far = 9.0;
	f.marks = 0;
	if (p.x >= box.x && p.y >= box.y && p.x < box.z && p.y < box.w) {
		vec4 c = texelFetch(code, p, 0);
		if (c.a > 0.5) {
			int what = int((c.r - 0.3) / 0.7 * 64.0 + 0.5);
			int fine = int((c.b - 0.3) / 0.7 * 64.0 + 0.5);
			bool mark = what >= first_mark * 2;
			f.part = mark ? what - first_mark : what / 2;
			f.marks = (mark ? 0 : what % 2) + fine % 2 * 2;
			f.far = (floor((c.g - 0.3) / 0.7 * 128.0 + 0.5) + float(fine / 2) / 32.0) / 128.0 * 3.0;
		}
	}
	return f;
}
