shader_type canvas_item;
render_mode unshaded;
#include "res://assets/grit.gdshaderinc"
// One CLIFF of the pastel-on-sandpaper world (Hollowsong), on one quad (CliffView). The rock stands in blocks, each lit on its
// left and in violet shade on its right; its strata step in and out, so the sides are a mesa's; its top is pale, with chalk pressed
// hard along the lip. Every edge crumbles along the paper's grains; the lit rock is rubbed along its strata, the shade down it.
// Its footprint, its walls and the echoes are the spec's, untouched.

uniform sampler2D sheet : repeat_enable, filter_linear;      // R slow noise, G the dots' order, B quicker noise
uniform vec4 body;                   // half width, depth, wall height, seed
uniform vec4 tier_a;                 // a smaller mass on top: half width, depth, foot (y), height (0: none)
uniform vec4 tier_b;
uniform float strata[51];             // where each band starts, px up its mass: 17 for the body, then for each tier (CliffView.Pastel)
uniform vec3 arch;                   // x0, x1, height (0: none)
uniform vec3 cream = vec3(1.0, 0.925, 0.775);
uniform vec3 sand = vec3(0.930, 0.690, 0.430);
uniform vec3 orange = vec3(0.885, 0.475, 0.225);
uniform vec3 coral = vec3(0.755, 0.285, 0.165);
uniform vec3 brick = vec3(0.475, 0.165, 0.175);
uniform vec3 plum = vec3(0.265, 0.140, 0.275);
uniform vec3 rose = vec3(0.900, 0.520, 0.440);

varying vec2 at_;

void vertex() {
	at_ = VERTEX;
}

float rnd(float a, float b) {
	return fract(sin(a * 12.9898 + b * 78.233 + 0.37) * 4375.8545);
}

float cut(float d, float fine) {
	return smoothstep(-fine, fine, d);
}

vec3 lit_ink(int i) {
	i = i % 6;
	return i == 0 ? coral : (i == 1 ? orange : (i == 2 ? coral : (i == 3 ? sand : (i == 4 ? coral : orange))));
}

vec3 shade_ink(int i) {
	i = i % 6;
	return i == 3 ? coral : brick;
}

// the mass standing at `foot`, laid over what is already there
vec4 mass(vec2 p, vec4 under, float hw, float dep, float foot, float h, float seed, int first, vec4 on_top, float fine, float dot_) {
	float x = p.x;
	float y = foot - p.y + 4.0 * (texture(sheet, vec2(p.x / 150.0, 0.3 + seed)).b - 0.15);
	if (h <= 0.0 || abs(x) > hw || y < 0.0 || y > h + dep) {
		return under;
	}
	vec3 n = texture(sheet, vec2(x + seed * 61.0, y * 0.5 + seed * 17.0) / 300.0).rgb;
		// the strata: which band, how far up it
	float yy = y + (n.r - 0.5) * 7.0;
	float base = 0.0;
	float high = 0.0;
	int k = 0;
	while (k < 15 && yy >= strata[first + k + 1]) {
		k++;
	}
	base = strata[first + k];
	high = strata[first + k + 1] - base;
	float up = clamp((yy - base) / high, 0.0, 1.0);
	float fk = float(k);
	// (a mesa: wide at the foot, stepping in as it goes up)
	float ledge = 5.0 * rnd(fk + 31.0, seed) + 13.0 * smoothstep(0.0, h, base);
	float above = 5.0 * rnd(fk + 32.0, seed) + 13.0 * smoothstep(0.0, h, base + high);
	// the blocks
	float cw = clamp(h * 0.42, 34.0, 74.0);
	float at = (x + hw) / cw;
	float col = floor(at);
	float left = (rnd(col, seed + 5.0) - 0.5) * 0.80 + (rnd(col + 7.0 * fk, seed + 6.0) - 0.5) * 0.05;
	float right = 1.0 + (rnd(col + 1.0, seed + 5.0) - 0.5) * 0.80 + (rnd(col + 1.0 + 7.0 * fk, seed + 6.0) - 0.5) * 0.05;
	float u = at - col;
	if (u < left) {
		col -= 1.0;
		right = left;
		left = (rnd(col, seed + 5.0) - 0.5) * 0.80 + (rnd(col + 7.0 * fk, seed + 6.0) - 0.5) * 0.05 - 1.0;
	} else if (u >= right) {
		col += 1.0;
		left = right;
		right = 2.0 + (rnd(col + 1.0, seed + 5.0) - 0.5) * 0.80 + (rnd(col + 1.0 + 7.0 * fk, seed + 6.0) - 0.5) * 0.05;
	}
	float wide = (right - left) * cw;
	float in_left = (u - left) * cw;               // px from the block's left cut
	float in_right = (right - u) * cw;
	float rim = h - floor(rnd(col, seed + 9.0) * 4.0) * min(6.0, h * 0.07) - 3.0 * step(in_right, 6.0 + 5.0 * n.b);
	vec4 c = under;
	if (y > rim) {
		// the top: sand, a bright lip, a darker sweep at the back
		float t = (y - rim) / dep;
		float round_ = hw - 15.0 - abs(x) - 13.0 * t * t - 5.0 * n.b * t;
		vec3 top = mix(sand, mix(sand, orange, 0.45), cut((t - 0.52 - 0.34 * (n.r - 0.5)) * dep, fine));
		top = mix(top, orange, step(dot_, 0.42 * smoothstep(0.30, 0.95, t)));
		if (on_top.w > 0.0) {                      // the shadow of what stands on it
			float reach = min(x - on_top.x + 3.0, on_top.x + on_top.w * 0.55 - x);
			float down = min(on_top.z + 5.0 - p.y + (x - on_top.x) * 0.24, p.y - (on_top.z - on_top.y * 0.9) );
			top = mix(top, brick, cut(min(reach, down), fine) * 0.86);
		}
		top = mix(cream, top, cut(y - rim - 2.6 - 1.6 * n.b, fine));
		float a = cut(min(round_, (h + dep - y) - 5.0 * n.r), fine);
		c = mix(c, vec4(top, 1.0), a);
	} else {
		int ink = int(floor(rnd(seed, 3.0) * 6.0)) + k;
		// the turn from sun to shade runs down the whole block, stepping a little at each band
		float split = wide * (0.46 + 0.24 * rnd(col, seed + 11.0)) + 5.0 * (rnd(col + 5.0 * fk, seed + 12.0) - 0.5) + (up - 0.5) * 5.0;
		float dark = cut(in_left - split, fine);
		dark = max(dark, cut(16.0 + 13.0 * smoothstep(0.0, h, base) - (hw - x), fine));           // the side turned from the sun
		vec3 lit = lit_ink(ink);
		lit = mix(lit, lit_ink(ink + 1), step(dot_, 0.55 * smoothstep(0.55, 1.05, up)) * step(10.0, high));
		vec3 sh = shade_ink(ink);
		float deep = cut(in_left - mix(split, wide, 0.55) - (up - 0.5) * 4.0, fine);
		sh = mix(sh, plum, deep);
		sh = mix(sh, plum, step(dot_, 0.50 * smoothstep(0.45, 0.0, up)) * step(10.0, high));
		vec3 face = mix(lit, sh, dark);
		// a ledge over this band throws a line of shade; one that steps back shows a lit lip
		float over = ledge - above;
		face = mix(face, mix(brick, plum, dark), cut(over * 0.55 - (1.0 - up) * high, fine) * step(0.8, over));
		face = mix(face, mix(cream, orange, dark), cut(1.3 - up * high, fine) * step(over, -1.5) * (1.0 - 0.4 * dark));
		// the cut between two blocks
		face = mix(face, plum, cut(0.7 + 0.8 * rnd(col + fk, seed) - in_left, fine) * step(4.0, x + hw));
		// loose rock heaped at the foot
		float heap = (6.0 + 13.0 * rnd(col, seed + 21.0)) * (1.0 - abs(in_left / wide - 0.5) * 1.7) + 3.0 * n.b;
		vec3 loose = mix(orange, brick, cut(in_left - wide * 0.55 - y * 0.4, fine));
		loose = mix(loose, sand, step(dot_, 0.35 * (1.0 - in_left / wide)));
		face = mix(face, loose, cut(heap - y, fine));
		c = mix(c, vec4(face, 1.0), cut(hw - abs(x) - (y < 9.0 ? min(ledge, 1.0) : ledge), fine));
	}
	return c;
}

void fragment() {
	float fine = 0.35;
	float dot_ = tooth(at_);
	// (everything is looked up a little off, by the grain under it: that is what crumbles the edges)
	vec2 p = at_ + vec2(dot_ - 0.5, tooth(at_.yx + 40.0) - 0.5) * vec2(3.0, 2.6);
	vec4 c = mass(p, vec4(plum, 0.0), body.x, body.y, 0.0, body.z, body.w, 0, tier_a, fine, dot_);
	if (arch.z > 0.0) {
		float mid = (arch.x + arch.y) * 0.5;
		float half_ = (arch.y - arch.x) * 0.5;
		float y = -p.y;
		vec3 n = texture(sheet, p / 260.0).rgb;
		float grow = 9.0 + 3.0 * n.b;
		float v = clamp((p.x - mid) / half_, -1.0, 1.0);
		float drop = min(arch.z * 0.55, half_ * 0.7);
		float open = arch.z - (1.0 - sqrt(max(0.0, 1.0 - v * v))) * drop - y;
		float v2 = clamp((p.x - mid) / (half_ + grow), -1.0, 1.0);
		float ring = min(arch.z + grow - (1.0 - sqrt(max(0.0, 1.0 - v2 * v2))) * drop - y, half_ + grow - abs(p.x - mid));
		// inside its thickness: plum overhead, the sun on the far jamb
		vec3 inner = mix(plum, orange, cut(p.x - mid - half_ * 0.80 - y * 0.10, fine));
		c.rgb = mix(c.rgb, inner, cut(ring, fine) * step(y, arch.z + grow));
		c.a *= 1.0 - cut(min(open, half_ - abs(p.x - mid)), fine);
	}
	c = mass(p, c, tier_a.x, tier_a.y, tier_a.z, tier_a.w, body.w + 3.7, 17, tier_b, fine, dot_);
	c = mass(p, c, tier_b.x, tier_b.y, tier_b.z, tier_b.w, body.w + 8.1, 34, vec4(0.0), fine, dot_);
	vec3 slow = texture(sheet, at_ / 330.0).rgb;
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float lit = smoothstep(0.24, 0.42, l);
	c.rgb = mix(c.rgb, mix(rose, c.rgb, step(0.20 * slow.b, dot_)), lit * 0.8);           // a little rose worked into the lit rock
	vec2 along = mix(vec2(at_.y, at_.x + at_.y * 0.25), vec2(at_.x, at_.y + 9.0 * slow.r), lit);
	c.rgb = rubbed(c.rgb, at_, along, mix(0.70, 0.74, lit) + 0.16 * smoothstep(0.75, 0.9, l), 0.45 + 0.15 * lit, dot_);
	COLOR = c * COLOR;
}
