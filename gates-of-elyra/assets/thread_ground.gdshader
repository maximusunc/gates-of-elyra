shader_type canvas_item;
render_mode unshaded;
// The floor AND the hedges of the embroidered world (the Maze), one quad (ThreadGround). The floor is tapestry weave: passes of
// wool, each a little differently dyed, its colours meeting along the passes like the teeth of two combs. The heart of the maze is a
// panel of madder red. On it stand the hedges, padded and worked all over in fishbone leaves; past the last of them the cloth
// stops, and there is only the bare linen with the rest of the pattern still drawn on it.
//   cells  one texel a crossing of the maze's grid: R a hedge runs right from it, G a hedge runs down from it
//   weave, linen, top, face   tools/gen_maze_thread.py

uniform sampler2D cells : filter_nearest;
uniform sampler2D weave : repeat_enable, filter_linear_mipmap;
uniform sampler2D linen : repeat_enable, filter_linear_mipmap;
uniform sampler2D top : repeat_enable, filter_linear_mipmap;
uniform sampler2D face : repeat_enable, filter_linear_mipmap;
uniform vec2 origin;                     // the first crossing, world px
uniform float pitch = 100.0;             // from one crossing to the next
uniform float half_thick = 14.0;
uniform float lift = 14.0;               // how far a hedge's top stands over its foot
uniform vec4 cloth = vec4(-966.0, -966.0, 966.0, 966.0);
uniform vec4 heart = vec4(-150.0, -150.0, 150.0, 150.0);
uniform vec3 deep = vec3(0.125, 0.275, 0.300);
uniform vec3 mid = vec3(0.170, 0.350, 0.355);
uniform vec3 green = vec3(0.225, 0.415, 0.330);
uniform vec3 red_deep = vec3(0.420, 0.145, 0.160);
uniform vec3 red_mid = vec3(0.520, 0.200, 0.190);
uniform vec3 red_lit = vec3(0.610, 0.275, 0.225);
uniform vec3 canvas = vec3(0.900, 0.815, 0.660);
uniform vec3 pencil = vec3(0.330, 0.300, 0.330);
uniform vec3 gold = vec3(0.900, 0.665, 0.260);

varying vec2 at_;

void vertex() {
	at_ = VERTEX;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 cell(ivec2 c) {
	ivec2 n = textureSize(cells, 0);
	if (c.x < 0 || c.y < 0 || c.x >= n.x || c.y >= n.y) {
		return vec2(0.0);
	}
	return texelFetch(cells, c, 0).rg;
}

// how far inside a hedge's footprint (x), and where that is on a length of hedge: along it (y), across it from its lit side (z);
// and how far inside one that runs across the screen, if there is one here (w): it is the one with a front to see. Round an end the
// leaves fan out.
vec4 hedge(vec2 p, bool drawn) {
	vec2 q = (p - origin) / pitch;
	vec2 node = floor(q + 0.5);
	vec2 rel = (q - node) * pitch;
	ivec2 c = ivec2(node);
	bool r, d, l, u;
	if (drawn) {
		r = hash(node) > 0.45;
		l = hash(node - vec2(1.0, 0.0)) > 0.45;
		d = hash(node + 71.0) > 0.45;
		u = hash(node + vec2(71.0, 70.0)) > 0.45;
	} else {
		vec2 here = cell(c);
		r = here.r > 0.5;
		d = here.g > 0.5;
		l = cell(c - ivec2(1, 0)).r > 0.5;
		u = cell(c - ivec2(0, 1)).g > 0.5;
	}
	vec4 best = vec4(-999.0, 0.0, 0.0, -999.0);
	if (l || r) {
		vec2 off = rel - vec2(clamp(rel.x, l ? -99.0 : 0.0, r ? 99.0 : 0.0), 0.0);
		float far = length(off);
		best = vec4(half_thick - far, p.x - off.x + atan(off.x, abs(off.y) + 0.01) * 11.0, half_thick + (off.y > 0.0 ? far : -far), half_thick - far);
	}
	if (u || d) {
		vec2 off = rel - vec2(0.0, clamp(rel.y, u ? -99.0 : 0.0, d ? 99.0 : 0.0));
		float far = length(off);
		if (half_thick - far > best.x) {
			best.xyz = vec3(half_thick - far, p.y - off.y + atan(off.y, abs(off.x) + 0.01) * 11.0 + 31.0, half_thick + (off.x > 0.0 ? far : -far));
		}
	}
	best.w = best.w < -900.0 ? best.x : best.w;
	return best;
}

vec3 tones(vec3 a, vec3 b, vec3 c, float t) {
	return t < 0.42 ? a : (t < 0.72 ? b : c);
}

void fragment() {
	float lod = max(0.0, log2(max(fwidth(at_.x), fwidth(at_.y)) * 3.0));
	vec3 w = textureLod(weave, at_ * 3.0 / 512.0, lod).rgb;
	float pass_ = floor(at_.y * 0.75);                               // which pass of wool
	float tooth = hash(vec2(pass_, floor(at_.x / 37.0 + hash(vec2(pass_, 5.0)) * 9.0)));
	// the woven ground
	float slow = textureLod(weave, at_ / 1150.0 + 0.23, 0.0).b;
	float t = slow + (tooth - 0.5) * 0.16;
	vec3 col = tones(deep, mid, green, t);
	vec2 hin = min(at_ - heart.xy, heart.zw - at_);
	float inside = min(hin.x, hin.y) + (tooth - 0.5) * 5.0;
	if (inside > 0.0) {
		col = tones(red_deep, red_mid, red_lit, t);
	}
	col *= (0.58 + 0.62 * w.r) * (0.90 + 0.20 * w.g);
	// past the edge of the cloth: a turned hem, then the bare linen, with the pattern drawn on it
	vec2 oin = max(cloth.xy - at_, at_ - cloth.zw);
	float out_ = max(oin.x, oin.y);
	bool bare = out_ > 0.0;
	if (bare) {
		vec3 n = textureLod(linen, at_ * 3.0 / 256.0, lod).rgb;
		col = canvas * (0.50 + 0.56 * n.r) * (0.94 + 0.12 * n.g);
		vec4 h = hedge(at_, true);
		float dash = step(0.30, fract((h.y + h.z * 0.3) / 9.0));
		float ln = smoothstep(1.1, 0.5, abs(h.x)) * dash * step(14.0, out_);
		col = mix(col, pencil, ln * 0.62 * smoothstep(0.25, 0.75, n.r));
		float along = oin.x > oin.y ? at_.y : at_.x;
		float cord = smoothstep(2.6, 2.2, abs(out_ - 3.0));
		float turn = fract((along + (out_ - 3.0) * 0.9) / 3.2) * 2.0 - 1.0;
		col = mix(col * (1.0 - 0.35 * smoothstep(9.0, 4.0, out_)), gold * (0.45 + 0.65 * sqrt(1.0 - turn * turn)) * (1.0 - 0.16 * (out_ - 3.0)), cord);
	}
	// the hedges' shadows, falling right and down, in darker wool
	float sh = max(hedge(at_ - vec2(6.0, 9.0), false).x, hedge(at_ - vec2(3.0, 4.5), false).x);
	if (sh > -4.0) {
		col *= mix(vec3(1.0), vec3(0.50, 0.47, 0.56), smoothstep(-0.6, 0.6, sh + (bare ? 0.0 : (tooth - 0.5) * 5.0)));
	}
	// a hedge's front, then its top
	vec4 up = hedge(at_ + vec2(0.0, lift), false);
	float foot = max(max(hedge(at_, false).x, hedge(at_ + vec2(0.0, lift * 0.5), false).x), up.x);
	if (foot > -3.0) {
		vec4 f = textureLod(face, vec2(at_.x / 256.0, clamp((-up.w + 1.5) / 20.0, 0.02, 0.98)), lod);
		f.a *= smoothstep(-2.6, -1.6, foot);
		col = mix(col, f.rgb, f.a);
	}
	if (up.x > -4.0) {
		vec4 h = textureLod(top, vec2(up.y / 256.0, (up.z + 4.0) / 36.0), lod);
		col = mix(col * (1.0 - 0.45 * smoothstep(-4.0, 0.0, up.x)), h.rgb * 1.14, h.a);
	}
	COLOR = vec4(col, 1.0);
}
