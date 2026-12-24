shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Redraws a character's sprite sheet in SCRATCHBOARD (Underroot), once, on the GPU (ScratchLook): every cell comes
// out at 3 texels a game px, its shapes smoothed from today's sheet and then laid down in black, with short cuts of
// its own colours scratched along its form: closest together on the upper left, where the light falls. What was a
// dark line stays an uncut black one, a face is kept clean enough to read, and a pale broken rim catches the light.
// The silhouette, the pose, the clothes and their colours are the sheet's own.

uniform sampler2D src : filter_nearest;
uniform vec2 src_origin = vec2(0.0);     // where the sheet starts in src, texels
uniform vec2 src_cell = vec2(32.0);      // one cell, texels of the sheet
uniform float px = 1.0;                  // texels of the sheet a game px (1: pixel art, 2: a smooth sheet)
uniform float out_px = 3.0;              // texels a game px drawn here
uniform float fine = 1.0;                // the size of its smallest marks, game px (a finer sheet, an animal's: 0.5)
uniform float neck = -1.0;               // game px from the cell's top to the shoulders (above: a face; -1: none)
uniform vec3 ink = vec3(0.035, 0.035, 0.05);
uniform vec3 rim_color = vec3(1.0, 0.955, 0.86);
uniform float under = 0.46;              // how much of the colour shows between the cuts

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	float r = px * fine;                        // how far things are softened, texels of the sheet
	vec2 ocell = src_cell / px * out_px;
	vec2 id = floor(pos / ocell);
	vec2 g = (pos - id * ocell) / out_px;          // where in the cell, game px
	vec2 t = g * px;                               // ...and in the sheet's texels
	ivec2 base = ivec2(src_origin + id * src_cell);
	ivec2 last = ivec2(src_cell) - 1;
	#define TAP(q) ((q.x < 0 || q.y < 0 || q.x > last.x || q.y > last.y) ? vec4(0.0) : texelFetch(src, base + q, 0))

	// the smooth silhouette, and a slightly wider one for the black round it
	float s1 = 0.62 * r;
	float s2 = 1.05 * r;
	float a1 = 0.0;
	float a2 = 0.0;
	float w1 = 0.0;
	float w2 = 0.0;
	vec3 soft = vec3(0.0);
	vec3 wide = vec3(0.0);
	float widew = 0.0;
	float softw = 0.0;
	int rad = px > 1.5 ? 4 : 2;
	ivec2 at = ivec2(floor(t));
	for (int y = -rad; y <= rad; y++) {
		for (int x = -rad; x <= rad; x++) {
			ivec2 q = at + ivec2(x, y);
			vec2 d = vec2(q) + 0.5 - t;
			float dd = dot(d, d);
			vec4 c = TAP(q);
			float e1 = exp(-dd / (2.0 * s1 * s1));
			float e2 = exp(-dd / (2.0 * s2 * s2));
			a1 += c.a * e1;
			w1 += e1;
			a2 += c.a * e2;
			w2 += e2;
			float e3 = c.a * exp(-dd * 2.4);
			soft += c.rgb * e3;
			softw += e3;
			float e4 = c.a * exp(-dd / (8.0 * r * r));
			wide += c.rgb * e4;
			widew += e4;
		}
	}
	a1 /= w1;
	a2 /= w2;
	float inside = smoothstep(0.42, 0.58, a1);
	float halo = smoothstep(0.03, 0.13, a2);
	if (halo <= 0.0) {
		COLOR = vec4(0.0);
	} else {
		// the colour: of a smooth sheet as it is; of pixel art, whichever of the colours round here has the most of this
		// spot, so its steps turn into clean curved edges
		vec3 col = soft / max(softw, 0.0001);
		float share = 1.0;
		if (r < 1.5) {
			vec4 cs[9];
			float ws[9];
			float total = 0.0;
			for (int i = 0; i < 9; i++) {
				ivec2 q = at + ivec2(i % 3 - 1, i / 3 - 1);
				vec2 d = vec2(q) + 0.5 - t;
				cs[i] = TAP(q);
				ws[i] = cs[i].a > 0.5 ? exp(-dot(d, d) / 0.62) * (luma(cs[i].rgb) < 0.17 ? 1.4 : 1.0) : 0.0;   // (an eye is one dark pixel: it must win its own spot)
				total += ws[i];
			}
			float best = -1.0;
			for (int i = 0; i < 9; i++) {
				float w = 0.0;
				for (int j = 0; j < 9; j++) {
					vec3 dc = abs(cs[i].rgb - cs[j].rgb);
					w += ws[j] * step(dc.r + dc.g + dc.b, 0.03);
				}
				w *= step(0.0001, ws[i]);
				if (w > best) {
					best = w;
					col = cs[i].rgb;
				}
			}
			share = best / max(total, 0.0001);
		}
		// the form: which way the body falls away here (out of the silhouette, from a ring of taps)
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
		vec2 to_light = normalize(vec2(-0.5, -0.86));
		float lit = clamp(dot(nd, to_light) * len * 0.62 + sqrt(1.0 - len * len) * 0.42 + 0.20, 0.0, 1.0);

		// the cuts: noise drawn out along the form
		vec2 along = vec2(-nd.y, nd.x);
		along *= along.y < 0.0 ? -1.0 : 1.0;
		along = normalize(mix(vec2(0.22, 1.0), along, smoothstep(0.15, 0.6, len)));
		bool small = fine < 0.9;       // an animal: finer cuts, not so deep, so its face and its own stripes read
		float cw = small ? 0.40 : 0.62;
		float v = 0.0;
		for (int k = -6; k <= 6; k++) {
			vec2 h = (g + along * float(k) * (small ? 0.36 : 0.55)) / cw;      // (cuts about two thirds of a game px wide)
			vec2 c = floor(h);
			vec2 f = smoothstep(0.0, 1.0, h - c);
			v += mix(mix(hash(c + 3.0), hash(c + vec2(4.0, 3.0)), f.x), mix(hash(c + vec2(3.0, 4.0)), hash(c + 4.0), f.x), f.y);
		}
		v = (v / 13.0 - 0.5) / 0.066;
		float cut = smoothstep(-0.35, 0.35, v - mix(0.95, -1.15, lit));

		float l = luma(col);
		vec3 bright = min(vec3(1.0), col * 1.25 + 0.05);
		vec3 dim = col * (small ? 0.62 : under);
		if (l < 0.17) {      // a dark line stays black; a dark coat takes a few cool cuts
			bright = col + vec3(0.17, 0.18, 0.23);
			cut *= smoothstep(0.72, 0.95, share) * 0.8;
			dim = ink;
		}
		vec3 body = mix(dim, bright, cut);
		// a face, and any small mark (an eye, a nose, a stripe), is kept clean
		float clean = neck > 0.0 ? 0.74 * (1.0 - smoothstep(neck - 1.5, neck + 0.5, g.y)) : 0.0;
		clean = max(clean, 0.55 * (1.0 - smoothstep(0.55, 0.85, share)));
		clean = max(clean, small ? 0.22 : 0.0);
		body = mix(body, l < 0.17 ? ink : col, clean);
		// a face is read by its eyes and mouth: they are drawn as they are, a little darker, with no cuts across them
		if (small || (neck > 0.0 && g.y < neck)) {
			vec3 plain = soft / max(softw, 0.0001);
			float mark = luma(wide / max(widew, 0.0001)) - luma(plain);
			body = mix(body, plain * (1.0 - 0.75 * smoothstep(0.12, 0.45, mark)), smoothstep(0.04, 0.12, mark) * smoothstep(0.75, 0.95, a2) * (small ? smoothstep(0.84, 0.97, a1) : 1.0));
		}
		// the broken rim of light
		float band = smoothstep(0.50, 0.58, a1) * (1.0 - smoothstep(0.70, 0.80, a1));
		float side = smoothstep(-0.10, 0.45, dot(nd, to_light));
		body = mix(body, mix(bright, rim_color, 0.62), band * side * smoothstep(-0.9, -0.3, v));
		COLOR = vec4(mix(ink, body, inside), max(inside, halo));
	}
}
