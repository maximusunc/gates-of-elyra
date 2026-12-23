shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A person drawn live, step 2, in Pixel: the facts (rig3d_person_code) voted down to the sheet's pixels, as rig3d_vote does
// for an animal. Each 4x4 block takes the part most of it holds, and that part's average depth. The eyes, mouth and blush
// aren't voted, which would change their shape from picture to picture: they count as the skin they lie on, and
// rig3d_person_stamp says where to draw them. Out: red the part / 255, green and blue its depth in 16 bits.
#include "res://assets/rig3d_person_facts.gdshaderinc"
uniform vec4 stamp[32];    // per part: how wide and tall it's stamped; what it lies on; 0 if it isn't a stamp
uniform float votes[32];   // how much each texel of it counts

void fragment() {
	ivec2 at = ivec2(UV * vec2(textureSize(code, 0)) / 4.0) * 4;
	ivec4 box = box_of(at);
	float score[32];
	float far[32];
	float count[32];
	for (int t = 0; t < 32; t++) {
		score[t] = 0.0;
		far[t] = 0.0;
		count[t] = 0.0;
	}
	float solid = 0.0;
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			Fact f = fact(at + ivec2(x, y), box);
			if (f.part > 0) {
				int t = stamp[f.part].w > 0.5 ? int(stamp[f.part].z + 0.5) : f.part;
				score[t] += stamp[f.part].w > 0.5 ? 1.0 : votes[f.part];
				far[t] += f.far / 3.0;
				count[t] += 1.0;
				solid += 1.0;
			}
		}
	}
	int best = 0;
	float most = 0.0;
	for (int t = 0; t < 32; t++) {
		if (score[t] > most) {
			most = score[t];
			best = t;
		}
	}
	COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	if (solid >= 7.0) {
		float d = clamp(far[best] / max(count[best], 1.0), 0.0, 1.0) * 255.0;
		COLOR = vec4(float(best) / 255.0, floor(d) / 255.0, fract(d), 1.0);
	}
}
