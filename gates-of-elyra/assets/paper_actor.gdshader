shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Redraws a character's sprite sheet in CUT PAPER (Lanternfold), once, on the GPU (ScratchLook): every cell comes out at 3 texels a
// game px. Each patch of its own colours becomes one flat piece of paper with a clean cut edge: the piece above throws a hair of
// shadow on the one below it, and every edge glows a little with the light behind. A thin card backing shows round the outside.
// A face keeps its eyes and mouth, cut from dark paper. The silhouette, the pose, the clothes and their colours are the sheet's own.

uniform sampler2D src : filter_nearest;
uniform vec2 src_origin = vec2(0.0);
uniform vec2 src_cell = vec2(32.0);
uniform float px = 1.0;                  // texels of the sheet a game px
uniform float out_px = 3.0;              // texels a game px drawn here
uniform float fine = 1.0;                // the size of its smallest marks, game px (a finer sheet, an animal's: 0.5)
uniform float neck = -1.0;               // game px from the cell's top to the shoulders (-1: no face)
uniform vec3 ink = vec3(0.150, 0.080, 0.145);      // the card behind

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - i);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec4 tap(ivec2 q, ivec2 base, ivec2 last) {
	return (q.x < 0 || q.y < 0 || q.x > last.x || q.y > last.y) ? vec4(0.0) : texelFetch(src, base + q, 0);
}

// The colour of the piece at t: of the four corners round it, the one that is most of one colour, its dark lines left out.
vec3 piece(vec2 t, ivec2 base, ivec2 last, int rad) {
	ivec2 at = ivec2(floor(t));
	vec3 best = vec3(0.0);
	float least = 1e9;
	for (int i = 0; i < 4; i++) {
		ivec2 sg = ivec2((i & 1) * 2 - 1, (i >> 1) * 2 - 1);
		vec3 m = vec3(0.0);
		vec3 m2 = vec3(0.0);
		float w = 0.0;
		for (int y = 0; y <= rad; y++) {
			for (int x = 0; x <= rad; x++) {
				vec4 c = tap(at + ivec2(x, y) * sg, base, last);
				float e = c.a * (0.03 + smoothstep(0.09, 0.17, luma(c.rgb)));
				m += c.rgb * e;
				m2 += c.rgb * c.rgb * e;
				w += e;
			}
		}
		if (w > 0.2) {
			m /= w;
			vec3 va = abs(m2 / w - m * m);
			float v = va.r + va.g + va.b + 0.02 / w;
			if (v < least) {
				least = v;
				best = m;
			}
		}
	}
	return best;
}

void fragment() {
	float r = px * fine;
	vec2 ocell = src_cell / px * out_px;
	vec2 id = floor(pos / ocell);
	vec2 g = (pos - id * ocell) / out_px;
	ivec2 base = ivec2(src_origin + id * src_cell);
	ivec2 last = ivec2(src_cell) - 1;
	vec2 t = g * px;
	bool face = neck > 0.0 && g.y < neck;

	// the outline: soft at two widths
	float a1 = 0.0;
	float a2 = 0.0;
	float w1 = 0.0;
	float w2 = 0.0;
	float dark = 0.0;
	float darkw = 0.0;
	vec3 here = vec3(0.0);
	float hw = 0.0;
	vec3 wide = vec3(0.0);
	float ww = 0.0;
	vec2 n = vec2(0.0);
	int rad = px > 1.5 ? 5 : 3;
	ivec2 at = ivec2(floor(t));
	for (int y = -rad; y <= rad; y++) {
		for (int x = -rad; x <= rad; x++) {
			vec2 d = vec2(at + ivec2(x, y)) + 0.5 - t;
			float dd = dot(d, d);
			vec4 c = tap(at + ivec2(x, y), base, last);
			float e = exp(-dd / (0.72 * r * r));
			a1 += c.a * e;
			w1 += e;
			e = exp(-dd / (2.6 * r * r));
			a2 += c.a * e;
			w2 += e;
			n -= d * c.a * e;
			float is_line = 1.0 - smoothstep(0.09, 0.17, luma(c.rgb));
			e = exp(-dd / (0.42 * r * r));
			dark += is_line * c.a * e;
			darkw += e;
			e = c.a * exp(-dd * 2.0);
			here += c.rgb * e;
			hw += e;
			e = c.a * exp(-dd / (7.0 * r * r));
			wide += c.rgb * e;
			ww += e;
		}
	}
	a1 /= w1;
	a2 /= w2;
	dark /= darkw;
	if (a2 < 0.05) {
		COLOR = vec4(0.0);
	} else {
		int pr = px > 1.5 ? 3 : 1;
		vec3 col = piece(t, base, last, pr);
		vec3 up = piece(t - vec2(0.55, 0.95) * r, base, last, pr);        // the piece above, whose shadow would fall here
		vec3 dn = piece(t + vec2(0.45, 0.75) * r, base, last, pr);        // ...and below, which this one's edge stands over
		float cut = smoothstep(0.20, 0.40, length(col - up));
		float lip = smoothstep(0.20, 0.40, length(col - dn));
		col = clamp(mix(vec3(luma(col)), col, 1.22) * 1.06, 0.0, 1.0);
		float coat = 1.0 - smoothstep(0.12, 0.30, luma(col));
		col = mix(col, vec3(0.300, 0.190, 0.330), 0.45 * coat);
		vec3 body = col;
		body *= mix(vec3(1.0), vec3(0.62, 0.50, 0.62), cut * (face ? 0.35 : 0.85));
		body += (0.12 + 0.30 * col) * lip * (1.0 - cut) * (face ? 0.25 : 0.55);
		// the sheet's own dark lines between two parts: a gap between two pieces
		float gap = smoothstep(0.52, 0.66, dark) * smoothstep(0.80, 0.97, a2);
		body = mix(body, ink * 1.25, gap * 0.85);
		// light behind: brightest along the outer edge, and from above
		vec2 nd = n / max(length(n), 0.0001);
		float rim = smoothstep(0.99, 0.72, a2) * smoothstep(0.50, 0.62, a1);
		body += (vec3(0.16, 0.10, 0.05) + 0.42 * col) * rim * (0.55 + 0.45 * dot(nd, vec2(-0.2, -0.98)));
		// fibres
		body *= 1.0 + 0.075 * (vn(g * vec2(1.1, 5.0) + id * 7.0) - 0.5) + 0.075 * (vn(g * vec2(5.0, 1.1) + id * 3.0 + 9.0) - 0.5);
		if (neck < 0.0 || face) {      // a face is read by its eyes and mouth
			vec3 plain = here / max(hw, 0.0001);
			float mark = luma(wide / max(ww, 0.0001)) - luma(plain);
			body = mix(body, mix(ink, plain, 0.45), smoothstep(0.05, 0.12, mark) * smoothstep(0.82, 0.97, a2));
			float shine = luma(plain) - luma(wide / max(ww, 0.0001));
			body = mix(body, plain, smoothstep(0.20, 0.35, shine) * smoothstep(0.90, 0.99, a2) * 0.8);
		}
		float inside = smoothstep(0.46, 0.56, a1);
		float back = smoothstep(0.24, 0.34, a2);
		COLOR = vec4(mix(ink, body, inside), max(inside, back));
	}
}
