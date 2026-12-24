shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Redraws a character's sprite sheet in WATERCOLOUR (Ebbmere), once, on the GPU (ScratchLook): every cell comes out at 3
// texels a game px. The sheet's own colours are floated on, strong and clear; where two meet they run a little into each
// other; the pigment settles darker along the edge as it dries; paper is left bare along the lit side; and a loose pencil
// line from the drawing underneath still shows. No outline. The silhouette, the pose, the clothes and their colours are the
// sheet's own.

uniform sampler2D src : filter_nearest;
uniform vec2 src_origin = vec2(0.0);
uniform vec2 src_cell = vec2(32.0);
uniform float px = 1.0;                  // texels of the sheet a game px
uniform float out_px = 3.0;              // texels a game px drawn here
uniform float fine = 1.0;                // the size of its smallest marks, game px (a finer sheet, an animal's: 0.5)
uniform float neck = -1.0;               // game px from the cell's top to the shoulders (-1: no face)
uniform vec3 ink = vec3(0.17, 0.13, 0.20);
uniform vec3 paper = vec3(0.990, 0.976, 0.942);
uniform vec3 lead = vec3(0.36, 0.34, 0.42);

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
	vec2 t = g * px;
	ivec2 base = ivec2(src_origin + id * src_cell);
	ivec2 last = ivec2(src_cell) - 1;
	#define TAP(q) ((q.x < 0 || q.y < 0 || q.x > last.x || q.y > last.y) ? vec4(0.0) : texelFetch(src, base + q, 0))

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
	vec2 lean = vec2(0.0);
	bool face = neck > 0.0 && g.y < neck;
	float blend = face ? 0.26 : 0.42;      // how far one colour runs into the next
	int rad = px > 1.5 ? 7 : 4;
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
			vec2 d3 = d - vec2(1.25, 1.75) * r;
			float e7 = exp(-dot(d3, d3) / (3.4 * r * r));
			a3 += c.a * e7;
			w3 += e7;
			w2 += e2;
			lean -= d * c.a * exp(-dd / (3.2 * r * r));
			float e3 = c.a * exp(-dd * 2.6);
			soft += c.rgb * e3;
			softw += e3;
			float e4 = c.a * exp(-dd / (7.0 * r * r));
			wide += c.rgb * e4;
			widew += e4;
			float is_line = 1.0 - smoothstep(0.09, 0.17, luma(c.rgb));
			float e5 = c.a * (1.0 - is_line) * (exp(-dd / (blend * r * r)) + 0.004 * exp(-dd / (3.0 * r * r)));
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
		vec2 nd = lean / max(length(lean), 3.5 * r * r * r);                  // out of the shape here, smoothly
		float facing = dot(nd, normalize(vec2(-0.5, -0.86)));       // 1: toward the light
		// clear colour, as strong as the sheet's own
		vec2 gg = g + id * vec2(7.0, 37.0);
		float pool = vn(gg * 0.30) * 0.6 + vn(gg * 0.85) * 0.4;
		float grain = vn(gg * 2.7);
		vec3 col = fillw > 0.00002 ? fill / fillw : soft / max(softw, 0.0001);
		// near the edge the sheet has only its own outline to give: the colour is taken from a little further in
		vec3 inward = vec3(0.0);
		float inw = 0.0;
		vec2 from = t - nd * 1.25 * r;
		for (int y = -2; y <= 2; y++) {
			for (int x = -2; x <= 2; x++) {
				ivec2 q = ivec2(floor(from)) + ivec2(x, y);
				vec4 c = TAP(q);
				vec2 d = vec2(q) + 0.5 - from;
				float w = c.a * (0.02 + smoothstep(0.09, 0.17, luma(c.rgb))) * exp(-dot(d, d) / (0.8 * r * r));
				inward += c.rgb * w;
				inw += w;
			}
		}
		col = mix(col, inward / max(inw, 0.00001), step(0.0001, inw) * smoothstep(0.985, 0.86, a2));
		// a grey is never one tube: it parts into a warm and a cool as it dries
		float sat = (max(col.r, max(col.g, col.b)) - min(col.r, min(col.g, col.b))) / max(max(col.r, max(col.g, col.b)), 0.05);
		col *= mix(vec3(1.0), mix(vec3(1.045, 0.995, 0.945), vec3(0.985, 0.995, 1.02), smoothstep(0.36, 0.60, vn(gg * 0.26 + 21.0))), 1.0 - smoothstep(0.10, 0.35, sat));
		float coat = 1.0 - smoothstep(0.16, 0.34, luma(col));
		col = clamp(mix(vec3(luma(col)), col, 1.16) * 1.05 + 0.01, 0.0, 1.0);
		col = mix(col, vec3(0.27, 0.25, 0.36), 0.48 * coat);                         // black is a dark violet, let down with water
		// how much pigment lies here: thin toward the light, gathered below, uneven where it pooled
		// a second wash over the side in shade, laid when the first had dried: it has an edge
		float edge = a3 + 0.26 * (vn(gg * 0.36 + 3.0) - 0.5);
		float turned = 1.0 - smoothstep(0.52, 0.64, edge);
		float dried = exp(-pow((edge - 0.60) * 14.0, 2.0));
		float load = 0.96 + (face ? 0.26 : 1.15) * (pool - 0.5) + 0.26 * (grain - 0.5);
		load -= (face ? 0.10 : 0.30) * smoothstep(-0.1, 0.8, facing);
		// ...and the darker edge of the first, where the pigment dried last
		float rim = smoothstep(0.80, 0.56, a1);
		load += (face ? 0.25 : 0.42) * rim;
		vec3 body = paper * exp(log(clamp(col, 0.05, 0.985)) * clamp(load, 0.25, 1.9));
		body *= mix(vec3(1.0), face ? vec3(0.93, 0.84, 0.86) : vec3(0.76, 0.70, 0.84), clamp(turned * 0.85 + dried * 0.22, 0.0, 1.0));
		// bare paper along the lit side, broken here and there
		float broken = smoothstep(0.36, 0.50, vn(gg * 0.42));
		float bare = smoothstep(0.20, 0.65, facing) * smoothstep(0.995, 0.86, a2) * broken;
		body = mix(body, paper, bare * (face ? 0.24 : 0.72) * (1.0 - 0.4 * coat));
		vec3 plain = soft / max(softw, 0.0001);
		float inner = smoothstep(0.42, 0.64, dark);
		inner *= mix(0.0, 1.0, smoothstep(0.90, 0.99, a2));                          // (the sheet's own outline is let go)
		body = mix(body, mix(ink, plain, 0.3) * (0.95 + 0.4 * pool), inner * 0.80);
		if (neck < 0.0 || g.y < neck) {     // a face is read by its eyes and mouth: as they are, a little darker
			float mark = luma(wide / max(widew, 0.0001)) - luma(plain);
			mark *= neck > 0.0 ? mix(1.0, 0.30, smoothstep(0.17, 0.27, luma(plain))) : 1.0;     // (a lock of hair is not an eye)
			body = mix(body, mix(ink, plain, 0.6) * (1.0 - 0.6 * smoothstep(0.12, 0.45, mark)), smoothstep(0.05, 0.11, mark) * smoothstep(0.80, 0.97, a2) * (neck > 0.0 ? 1.0 : smoothstep(0.84, 0.97, a1)));
		}
		// the pencil line: thin, just outside the paint, lifting off now and then
		float inside = smoothstep(0.42, 0.56, a1);
		float at_line = 0.40 + 0.10 * (vn(gg * 0.22 + 5.0) - 0.5);
		float line = smoothstep(at_line - 0.09, at_line, a1) * smoothstep(at_line + 0.13, at_line + 0.04, a1);
		line *= (0.35 + 0.65 * smoothstep(0.30, 0.52, vn(gg * 0.31 + 11.0))) * (0.70 + 0.45 * grain);
		vec3 c = mix(body, lead, line * 0.75);
		COLOR = vec4(mix(lead, c, inside), max(inside, line * 0.85));
	}
}
