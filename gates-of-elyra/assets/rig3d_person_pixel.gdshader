shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A person drawn live, step 3, in Pixel: the voted parts (rig3d_person_vote) cleaned up, given their lines, their face
// (rig3d_person_stamp) and their outline, and set in the sheet. As rig3d_finish does for an animal; the rules are
// tools/rig3d/bake_pals.py's, and tools/rig3d/check_player.py checks the two agree.
uniform sampler2D voted : filter_nearest, repeat_disable;
uniform sampler2D stamps : filter_nearest, repeat_disable;
uniform vec2 size = vec2(64.0, 440.0);     // this quad's, in the sheet's texels
uniform vec2 picture = vec2(64.0, 88.0);   // one of the pictures in it
uniform vec4 tone[32];                     // a part's colour; alpha 1: it may join its neighbours
uniform vec4 line[32];                     // its line colour; alpha 1: it draws lines against itself too (a leg)
uniform float near_step[32];               // how much nearer it must be than another part to put a line on it (units)
uniform vec4 outline = vec4(0.1, 0.08, 0.1, 1.0);
uniform float first;                       // the first stamp's part number
uniform vec4 shapes[36];                   // how each may be drawn (rig3d_person_stamp): wide, tall, and which, from 1
uniform sampler2D drawn : filter_nearest, repeat_disable;   // ...in this: a cell of 8 each, its widths across; which ink / 255
uniform vec4 inks[12];
uniform vec4 rims[12];                     // glasses: round each of the eyes' shapes: wide, tall, which (0: none), and where (PlayerStudio._rim_round)
uniform vec4 rim_ink;
uniform float rim_row = 2.0;               // the row of a rim that the bridge and the arm are on
uniform float arm = 0.0;                   // how long the arm is

const float BIG_STEP = 0.12 / 3.0;
const int W = 9;
const int MID = 40;

void fragment() {
	ivec2 here = ivec2(UV * size);
	int row = here.y / int(picture.y);
	here.y -= row * int(picture.y);
	int left = row * int(picture.x);
	ivec2 room = ivec2(int(size.x), int(picture.y));
	int side[4] = int[](-W, W, -1, 1);
	int idx[81];
	float far[81];
	bool on[81];
	for (int i = 0; i < 81; i++) {
		int dx = i % W - 4;
		int dy = i / W - 4;
		idx[i] = 0;
		far[i] = 0.0;
		ivec2 q = here + ivec2(dx, dy);
		if (abs(dx) + abs(dy) <= 4 && q.x >= 0 && q.y >= 0 && q.x < room.x && q.y < room.y) {
			vec4 c = texelFetch(voted, q + ivec2(left, 0), 0);
			idx[i] = int(c.r * 255.0 + 0.5);
			far[i] = (floor(c.g * 255.0 + 0.5) + c.b) / 255.0;
		}
		on[i] = idx[i] > 0;
	}

#include "res://assets/rig3d_clean.gdshaderinc"

	if (two[MID]) {
		bool behind = false;
		bool own = line[idx3[0]].a > 0.5;
		for (int c = 1; c < 5; c++) {
			if (two[cell[c]]) {
				float drop = far2[MID] - far2[cell[c]];
				behind = behind || (drop > near_step[idx3[c]] / 3.0 && idx3[c] != idx3[0]) || (drop > BIG_STEP && own);
			}
		}
		COLOR = vec4(behind ? line[idx3[0]].rgb : tone[idx3[0]].rgb, 1.0);
		if (rims[0].z > 0.5 && idx3[0] == int(line[int(first + 0.5) + 4].a + 0.5) - 1) {
			ivec4 rim[2];                      // their left eye's, and their right's: where it starts, how wide, whether it's there
			bool on_rim = false;
			for (int i = 0; i < 2; i++) {
				ivec3 s = ivec3(floor(texelFetch(stamps, ivec2(row, i + 4), 0).rgb * 255.0 + 0.5));
				rim[i] = ivec4(0);
				if (s.z > 0) {
					ivec4 how = ivec4(rims[s.z - 25] + 0.5);
					ivec2 at = s.xy + ivec2(how.w / 16 - 8, how.w % 16 - 8);
					ivec2 p = here - at;
					rim[i] = ivec4(at, how.x, 1);
					if (p.x >= 0 && p.y >= 0 && p.x < how.x && p.y < how.y) {
						on_rim = on_rim || texelFetch(drawn, ivec2(0, how.z - 1) * 8 + p, 0).r > 0.0;
					}
				}
			}
			if (rim[1].w > 0 && here.y == rim[1].y + int(rim_row + 0.5)) {
				bool bridge = rim[0].w > 0 && here.x >= rim[1].x + rim[1].z && here.x < rim[0].x;
				bool beside = rim[0].w == 0 && here.x < rim[1].x && here.x >= rim[1].x - int(arm + 0.5);
				on_rim = on_rim || bridge || beside;
			}
			if (on_rim) {
				COLOR = vec4(rim_ink.rgb, 1.0);
			}
		}
		for (int i = 0; i < 6; i++) {
			ivec3 s = ivec3(floor(texelFetch(stamps, ivec2(row, i), 0).rgb * 255.0 + 0.5));
			if (s.z > 0 && idx3[0] == int(line[int(first + 0.5) + i].a + 0.5) - 1) {
				ivec3 how = ivec3(shapes[s.z - 1].xyz + 0.5);
				ivec2 p = here - s.xy;
				if (p.x >= 0 && p.y >= 0 && p.x < how.x && p.y < how.y) {
					int ink = int(texelFetch(drawn, ivec2((s.z - 1) % 3, how.z - 1) * 8 + p, 0).r * 255.0 + 0.5);
					if (ink > 0) {
						COLOR = vec4(inks[ink].rgb, 1.0);
					}
				}
			}
		}
	} else if (two[MID - W] || two[MID + W] || two[MID - 1] || two[MID + 1]) {
		COLOR = vec4(outline.rgb, 1.0);
	} else {
		COLOR = vec4(0.0);
	}
}
