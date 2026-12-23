shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Redraws a character's sprite sheet in EMBROIDERY (the Maze), once, on the GPU (ScratchLook): every cell comes out at 3
// texels a game px. Each patch of its own colours is worked in satin stitch, side by side lengths of wool that lie one way in one
// patch and another way in the next; each length is one colour from end to end, so edges step from thread to thread, as sewing does.
// A dark cord is couched round it. A face is worked finer, with its eyes and mouth in ink-dark floss. The silhouette, the pose, the
// clothes and their colours are the sheet's own.

uniform sampler2D src : filter_nearest;
uniform vec2 src_origin = vec2(0.0);
uniform vec2 src_cell = vec2(32.0);
uniform float px = 1.0;                  // texels of the sheet a game px
uniform float out_px = 3.0;              // texels a game px drawn here
uniform float fine = 1.0;                // the size of its smallest marks, game px (a finer sheet, an animal's: 0.5)
uniform float neck = -1.0;               // game px from the cell's top to the shoulders (-1: no face)
uniform vec3 ink = vec3(0.125, 0.080, 0.090);      // the cord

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

void fragment() {
	float r = px * fine;                        // how far things are softened, texels of the sheet
	vec2 ocell = src_cell / px * out_px;
	vec2 id = floor(pos / ocell);
	vec2 g = (pos - id * ocell) / out_px;
	ivec2 base = ivec2(src_origin + id * src_cell);
	ivec2 last = ivec2(src_cell) - 1;
	#define TAP(q) ((q.x < 0 || q.y < 0 || q.x > last.x || q.y > last.y) ? vec4(0.0) : texelFetch(src, base + q, 0))

	// which way the wool lies here: each colour its own way
	bool face = neck > 0.0 && g.y < neck;
	bool small = face || fine < 0.9;
	vec3 near = vec3(0.0);
	float nearw = 0.0;
	ivec2 n0 = ivec2(floor(g * px));
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec4 c = TAP((n0 + ivec2(x, y)));
			float w = c.a * (0.02 + smoothstep(0.09, 0.17, luma(c.rgb)));
			near += c.rgb * w;
			nearw += w;
		}
	}
	near /= max(nearw, 0.0001);
	float redder = near.r - near.b;
	float lie = redder > 0.22 ? 1.20 : (redder > 0.02 ? 2.05 : 1.75);
	lie += luma(near) > 0.62 ? 0.55 : 0.0;
	vec2 along = vec2(cos(lie), sin(lie));
	vec2 across = vec2(-along.y, along.x);
	float tw = small ? 0.72 : 0.92;                 // a thread's width, game px
	float v = dot(g, across) / tw;
	float row = floor(v);
	float s = dot(g, along);
	float rnd = hash(vec2(row, 7.0) + id * 3.0);
	float across_ = fract(v) * 2.0 - 1.0;
	float leng = small ? 3.6 : 5.0;
	float e = fract(s / leng + rnd);                 // how far along its length
	// everything is read from the middle of the thread, and each thread stops a little short or long
	vec2 gt = along * (s + (hash(vec2(row, 31.0) + id) - 0.5) * (small ? 0.35 : 0.55)) + across * (row + 0.5) * tw;
	gt = mix(g, gt, face ? 0.35 : (small ? 0.7 : 0.9));
	vec2 t = gt * px;

	float s1 = 0.62 * r;
	float s2 = 1.15 * r;
	float a1 = 0.0;
	float a2 = 0.0;
	float w1 = 0.0;
	float w2 = 0.0;
	vec3 soft = vec3(0.0);
	float softw = 0.0;
	vec3 fill = vec3(0.0);     // the colour round here with the sheet's own dark lines left out
	float fillw = 0.0;
	float dark = 0.0;          // ...and how much of this spot IS a dark line
	float darkw = 0.0;
	vec3 wide = vec3(0.0);
	float widew = 0.0;
	float a3 = 0.0;            // the silhouette, slid down and right: where it has left, the second block prints
	float w3 = 0.0;
	int rad = px > 1.5 ? 5 : 3;
	ivec2 at = ivec2(floor(t));
	for (int y = -rad; y <= rad; y++) {
		for (int x = -rad; x <= rad; x++) {
			ivec2 q = at + ivec2(x, y);
			vec2 d = (vec2(q) + 0.5 - t);
			float dd = dot(d, d);
			vec4 c = TAP(q);
			float e1 = exp(-dd / (2.0 * s1 * s1));
			float e2 = exp(-dd / (2.0 * s2 * s2));
			a1 += c.a * e1;
			w1 += e1;
			a2 += c.a * e2;
			vec2 d3 = d - vec2(0.7, 2.0) * r;
			float e7 = exp(-dot(d3, d3) / (1.7 * r * r));
			a3 += c.a * e7;
			w3 += e7;
			w2 += e2;
			float e3 = c.a * exp(-dd * 2.6);
			soft += c.rgb * e3;
			softw += e3;
			float e4 = c.a * exp(-dd / (7.0 * r * r));
			wide += c.rgb * e4;
			widew += e4;
			float is_line = 1.0 - smoothstep(0.09, 0.17, luma(c.rgb));
			float e5 = c.a * exp(-dd / (0.30 * r * r)) * (1.02 - is_line) + 0.0005 * c.a * (1.02 - is_line) * exp(-dd / (2.0 * r * r));
			fill += c.rgb * e5;
			fillw += e5;
			float e6 = exp(-dd / (0.42 * r * r));
			dark += is_line * c.a * e6;
			darkw += e6;
		}
	}
	a1 /= w1;
	a2 /= w2;
	dark /= darkw;
	a3 /= w3;
	if (a2 < 0.02) {
		COLOR = vec4(0.0);
	} else {
		vec2 n = vec2(0.0);
		for (int i = 0; i < 12; i++) {
			float an = float(i) * 0.5236;
			vec2 dir = vec2(cos(an), sin(an));
			for (int k = 1; k <= 3; k++) {
				ivec2 q = ivec2(floor(t + dir * float(k) * 1.45 * r));
				n -= dir * TAP(q).a * (1.2 - 0.25 * float(k));
			}
		}
		n /= 5.2;
		float len = min(1.0, length(n));
		vec2 nd = n / max(length(n), 0.001);
		float facing = dot(nd, normalize(vec2(-0.42, -0.9)));       // 1: toward the light
		vec3 col = fill / max(fillw, 0.0001);
		col = clamp(mix(vec3(luma(col)), col, 1.12) * 1.04, 0.0, 1.0);
		float coat = 1.0 - smoothstep(0.14, 0.30, luma(col));
		col = mix(col, vec3(0.260, 0.205, 0.245), 0.45 * coat);                      // black wool is never quite black
		float turned = 1.0 - smoothstep(0.20, 0.75, a3);
		vec3 body = col * mix(vec3(1.0), vec3(0.70, 0.62, 0.68), turned * (face ? 0.5 : 0.85));
		// the thread: round, dark where two lie together, catching the light in the middle of its length
		float z = sqrt(max(0.0, 1.0 - across_ * across_));
		float deepness = face ? 0.42 : (small ? 0.62 : 1.0);
		float lit = 0.60 + 0.46 * z - 0.12 * across_ * sign(across.y);
		body *= mix(1.0, lit, deepness) * (1.0 + (rnd - 0.5) * 0.14 * deepness);
		body *= 1.0 - (small ? 0.16 : 0.30) * smoothstep(0.13, 0.0, min(e, 1.0 - e));
		body += (0.35 + 0.65 * col) * exp(-pow((e - 0.45) / 0.24, 2.0)) * z * z * (small ? 0.07 : 0.15) * (1.0 - turned);
		vec3 plain = soft / max(softw, 0.0001);
		float inner = smoothstep(0.50, 0.58, dark);
		inner *= mix(0.30 * smoothstep(0.4, -0.3, facing), 1.0, smoothstep(0.86, 0.985, a2));
		body = mix(body, mix(ink, plain, 0.25) * (0.8 + 0.5 * z), inner * 0.95);
		if (neck < 0.0 || g.y < neck) {     // a face is read by its eyes and mouth: as they are, a little darker, sewn last, over the rest
			vec3 here = vec3(0.0);
			vec3 round_ = vec3(0.0);
			float hw = 0.0;
			float rw = 0.0;
			ivec2 c0 = ivec2(floor(g * px));
			for (int y = -rad; y <= rad; y++) {
				for (int x = -rad; x <= rad; x++) {
					ivec2 q = c0 + ivec2(x, y);
					vec2 d = vec2(q) + 0.5 - g * px;
					vec4 k = TAP(q);
					float w = k.a * exp(-dot(d, d) * 2.0);
					here += k.rgb * w;
					hw += w;
					w = k.a * exp(-dot(d, d) / (7.0 * r * r));
					round_ += k.rgb * w;
					rw += w;
				}
			}
			plain = here / max(hw, 0.0001);
			wide = round_;
			widew = rw;
			float mark = luma(wide / max(widew, 0.0001)) - luma(plain);
			body = mix(body, mix(ink, plain, 0.6) * (1.0 - 0.6 * smoothstep(0.12, 0.45, mark)), smoothstep(0.05, 0.11, mark) * smoothstep(0.80, 0.97, a2) * (neck > 0.0 ? 1.0 : smoothstep(0.84, 0.97, a1)));
		}
		// the cord couched round it
		float low = 0.5 - 0.5 * facing;
		float inside = smoothstep(0.44, 0.56, a1);
		float from = mix(0.32, 0.22, low);
		float line = smoothstep(from, from + 0.08, a2) * (1.0 - smoothstep(mix(0.50, 0.58, low), mix(0.58, 0.67, low), a1));
		vec3 cord = ink * (1.0 + 0.7 * sin((g.x * nd.y - g.y * nd.x + dot(g, nd)) * 3.6));
		vec3 c = mix(body, cord, line * 0.95);
		COLOR = vec4(mix(cord, c, inside), max(inside, line));
	}
}
