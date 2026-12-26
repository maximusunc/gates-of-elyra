shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A person drawn live, in Pixel: where each eye, the mouth and each blush goes. As a pixel artist would, they're drawn as a
// set number of pixels where the model has them (`place_stamps` in tools/rig3d/bake_pals.py): turned away one gets narrower,
// a blink is one pixel tall, and it shifts a pixel or two to keep off the face's edge.
//
// One texel an answer: across, the picture; down, which stamp (in the parts' order). Out: red its left, green its top, blue
// which of its shapes, and one, all / 255; blue 0 if it can't be seen.
#include "res://assets/rig3d_person_facts.gdshaderinc"
uniform sampler2D voted : filter_nearest, repeat_disable;
uniform vec4 stamp[40];
uniform float first;       // the first stamp's part number; the others follow it
uniform vec4 shapes[36];   // per stamp, how it is drawn: three widths, widest first, then three more shut (wide, tall; 0: not drawn)
uniform vec4 near[30];     // where to look for it: its middle in its picture, in texels, and how far round that

int skin_at(ivec2 q, ivec4 box, int over) {
	if (q.x < box.x / 4 || q.y < 0 || q.x >= box.z / 4 || q.y >= int(cell.y) / 4) {
		return 0;
	}
	return int(texelFetch(voted, q, 0).r * 255.0 + 0.5) == over ? 1 : 0;
}

void fragment() {
	int picture = int(UV.x * 5.0);
	int which = int(UV.y * 6.0);
	int part = int(first + 0.5) + which;
	ivec4 box = box_of(ivec2(picture * int(cell.x * wide + 0.5), 0));
	vec4 look = near[picture * 6 + which];
	ivec2 low = ivec2(9999);
	ivec2 high = ivec2(-1);
	int found = 0;
	int reach = int(look.z);
	for (int y = -reach; y <= reach; y++) {
		for (int x = -reach; x <= reach; x++) {
			ivec2 q = ivec2(look.xy) + ivec2(x, y);
			if (fact(q + box.xy, box).part == part) {
				low = min(low, q);
				high = max(high, q);
				found++;
			}
		}
	}
	COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	int shape = which * 6;
	if (found >= 4 && shapes[shape].z > 0.5) {
		vec2 seen = vec2(high - low + 1) / 4.0;
		if (seen.y < stamp[part].y * 0.45) {
			shape += 3;
		}
		// as wide as the mark is seen, against how wide it is from the front
		float room = floor(seen.x * shapes[shape].x / stamp[part].x + 0.5);
		for (int i = 0; i < 2 && shapes[shape].x > max(room, 1.0); i++) {
			shape++;
		}
		int w = int(shapes[shape].x);
		int h = int(shapes[shape].y);
		vec2 mid = vec2(low + high + 1) / 8.0;
		int left = int(floor(mid.x - float(w) / 2.0 + 0.5));
		int top = int(floor(mid.y - float(h) / 2.0 + 0.5));
		int over = int(stamp[part].z + 0.5);
		int shift[5] = int[](0, 1, -1, 2, -2);
		float best = -99.0;
		int go = 0;
		for (int i = 0; i < 5; i++) {
			int on = 0;
			int beside = 0;
			for (int y = 0; y < h; y++) {
				ivec2 q = ivec2(box.x / 4 + left + shift[i], top + y);
				for (int x = 0; x < w; x++) {
					on += skin_at(q + ivec2(x, 0), box, over);
				}
				beside += skin_at(q + ivec2(-1, 0), box, over) + skin_at(q + ivec2(w, 0), box, over);
			}
			float fit = 10.0 * float(on) / float(w * h) + 3.0 * float(beside) / float(h) - abs(float(shift[i]));
			if (fit > best + 0.0001) {
				best = fit;
				go = shift[i];
			}
		}
		COLOR = vec4(float(max(left + go, 0)) / 255.0, float(max(top, 0)) / 255.0, float(shape + 1) / 255.0, 1.0);
	}
}
