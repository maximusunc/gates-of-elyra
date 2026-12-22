shader_type canvas_item;
render_mode unshaded;
// The pixel look, steps 3 to 5, on the graphics chip: from the voted tones (rig3d_vote.gdshader) to finished pixel
// art. The same rules, in the same order, as tools/rig3d/bake_pals.py; tools/rig3d/check_live.py checks the two agree.
//
//   clean    a lone pixel goes; a hole closed on all four sides fills; a pixel whose tone no neighbour shares, with
//            three solid neighbours, joins them (never an eye or the nose)
//   lines    where a nearer part of another tone covers a farther one, the farther pixel takes its line colour
//            (in a region with `self_lines`, a leg, also against its own tone)
//   outline  an empty pixel beside the figure takes the outline colour
//
// Each step looks one pixel further out than the next one needs, so one pixel's answer needs the voted tones up to
// four pixels away: they are read once into a 9x9 window and worked inward. The picture is a few dozen pixels
// across and drawn about twelve times a second, so this costs next to nothing.
uniform sampler2D voted : filter_nearest, repeat_disable;
uniform vec4 tone[16];     // a tone's colour; alpha 1: it may join its neighbours (alpha 0: an eye, the nose)
uniform vec4 line[16];     // its line colour; alpha 1: it draws lines against its own tone too
uniform vec4 outline = vec4(0.1, 0.08, 0.1, 1.0);

const float LINE_DEPTH = 0.08 / 3.0;   // two tones meeting: a step this big between them is a line
const float BIG_STEP = 0.12 / 3.0;     // within one tone (self_lines)
const int W = 9;
const int MID = 40;                    // the window's middle cell: 4 * 9 + 4

void fragment() {
	ivec2 size = textureSize(voted, 0);
	ivec2 at = ivec2(UV * vec2(size));
	int side[4] = int[](-W, W, -1, 1);
	int idx[81];
	float far[81];
	bool on[81];
	for (int i = 0; i < 81; i++) {
		int dx = i % W - 4;
		int dy = i / W - 4;
		idx[i] = 0;
		far[i] = 0.0;
		ivec2 q = at + ivec2(dx, dy);
		if (abs(dx) + abs(dy) <= 4 && q.x >= 0 && q.y >= 0 && q.x < size.x && q.y < size.y) {
			vec4 c = texelFetch(voted, q, 0);
			idx[i] = int(c.r * 255.0 + 0.5);
			far[i] = (floor(c.g * 255.0 + 0.5) + c.b) / 255.0;
		}
		on[i] = idx[i] > 0;
	}

	// a lone pixel goes (within 3 pixels of ours: `one` is who is left)
	bool one[81];
	for (int i = 0; i < 81; i++) {
		int reach = abs(i % W - 4) + abs(i / W - 4);
		one[i] = false;
		if (reach <= 3 && on[i]) {
			one[i] = on[i - W] || on[i + W] || on[i - 1] || on[i + 1];
		}
	}

	// a closed hole fills (within 2)
	bool two[81];
	int idx2[81];
	float far2[81];
	for (int i = 0; i < 81; i++) {
		int reach = abs(i % W - 4) + abs(i / W - 4);
		two[i] = false;
		idx2[i] = idx[i];
		far2[i] = far[i];
		if (reach <= 2) {
			two[i] = one[i];
			if (!one[i] && one[i - W] && one[i + W] && one[i - 1] && one[i + 1]) {
				two[i] = true;
				int most = 0;
				float sum = 0.0;
				for (int a = 0; a < 4; a++) {
					int t = idx[i + side[a]];
					int n = 0;
					for (int b = 0; b < 4; b++) {
						n += idx[i + side[b]] == t ? 1 : 0;
					}
					if (n > most || (n == most && t < idx2[i])) {
						most = n;
						idx2[i] = t;
					}
					sum += far[i + side[a]];
				}
				far2[i] = sum / 4.0;
			}
		}
	}

	// a pixel unlike all its neighbours joins them (ours and the four round it)
	int idx3[5];
	int cell[5] = int[](MID, MID - W, MID + W, MID - 1, MID + 1);
	for (int c = 0; c < 5; c++) {
		int i = cell[c];
		idx3[c] = idx2[i];
		if (two[i] && tone[idx2[i]].a > 0.5) {
			int solid = 0;
			bool same = false;
			for (int a = 0; a < 4; a++) {
				int j = i + side[a];
				if (two[j]) {
					solid++;
					same = same || idx2[j] == idx2[i];
				}
			}
			if (!same && solid >= 3) {
				int most = 0;
				int join = idx2[i];
				for (int a = 0; a < 4; a++) {
					int j = i + side[a];
					if (two[j]) {
						int n = 0;
						for (int b = 0; b < 4; b++) {
							n += (two[i + side[b]] && idx2[i + side[b]] == idx2[j]) ? 1 : 0;
						}
						if (n > most || (n == most && idx2[j] < join)) {
							most = n;
							join = idx2[j];
						}
					}
				}
				idx3[c] = join;
			}
		}
	}

	if (two[MID]) {
		bool behind = false;
		bool own = line[idx3[0]].a > 0.5;
		for (int c = 1; c < 5; c++) {
			if (two[cell[c]]) {
				float drop = far2[MID] - far2[cell[c]];
				behind = behind || (drop > LINE_DEPTH && idx3[c] != idx3[0]) || (drop > BIG_STEP && own);
			}
		}
		COLOR = vec4(behind ? line[idx3[0]].rgb : tone[idx3[0]].rgb, 1.0);
	} else if (two[MID - W] || two[MID + W] || two[MID - 1] || two[MID + 1]) {
		COLOR = vec4(outline.rgb, 1.0);
	} else {
		COLOR = vec4(0.0);
	}
}
