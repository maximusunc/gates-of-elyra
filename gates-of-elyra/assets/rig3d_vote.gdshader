shader_type canvas_item;
render_mode unshaded;
// The pixel look, step 2, on the graphics chip: the 4x code (rig3d_code.gdshader) voted down to the game's pixels.
// Each 4x4 block takes the tone with the most weighted votes (an eye counts six times), and that tone's average
// depth. The same rules as `vote` in tools/rig3d/bake_pals.py; tools/rig3d/check_live.py checks the two agree.
//
// Out, per game pixel: red the tone index / 255 (0: empty), green and blue its depth in 16 bits. Always opaque, so
// nothing depends on how the renderer blends.
uniform sampler2D code : filter_nearest, repeat_disable;

const int K = 4;
const int TONES = 16;
const float OPAQUE_VOTES = 7.0;   // solid when at least this many of its 16 texels are
const float STRONG = 18.0;        // ...or when one tone (an eye) has this many weighted votes

void fragment() {
	ivec2 at = ivec2(UV * vec2(textureSize(code, 0)) / float(K)) * K;
	float score[TONES];
	float far[TONES];
	float count[TONES];
	for (int t = 0; t < TONES; t++) {
		score[t] = 0.0;
		far[t] = 0.0;
		count[t] = 0.0;
	}
	float solid = 0.0;
	for (int y = 0; y < K; y++) {
		for (int x = 0; x < K; x++) {
			vec4 c = texelFetch(code, at + ivec2(x, y), 0);
			if (c.a > 0.5) {
				int t = clamp(int(floor((c.r - 0.3) / 0.035 + 0.5)), 0, TONES - 1);
				score[t] += floor((c.b - 0.3) / 0.1 + 0.5);
				far[t] += (c.g - 0.3) / 0.7;
				count[t] += 1.0;
				solid += 1.0;
			}
		}
	}
	int best = 0;
	float most = 0.0;
	for (int t = 0; t < TONES; t++) {
		if (score[t] > most) {
			most = score[t];
			best = t;
		}
	}
	if (solid >= OPAQUE_VOTES || most >= STRONG) {
		float d = clamp(far[best] / max(count[best], 1.0), 0.0, 1.0) * 255.0;
		COLOR = vec4(float(best) / 255.0, floor(d) / 255.0, fract(d), 1.0);
	} else {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	}
}
