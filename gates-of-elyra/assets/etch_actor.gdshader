shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Redraws a character's sprite sheet as a hand-coloured ENGRAVING (the Ruin), once, on the GPU (ScratchLook): every cell
// comes out at 3 texels a game px. Its own colours are laid on as flat watercolour, full and warm (a person must stand out
// from the stone); its shade is cut in lines that bend round it, finer than the stone's; and a contour swells round it.
// A face is left clean, with its eyes and mouth as they are. The silhouette, pose, clothes and colours are the sheet's own.

uniform sampler2D src : filter_nearest;
uniform vec2 src_origin = vec2(0.0);
uniform vec2 src_cell = vec2(32.0);
uniform float px = 1.0;                  // texels of the sheet a game px
uniform float out_px = 3.0;              // texels a game px drawn here
uniform float fine = 1.0;                // the size of its smallest marks, game px (a finer sheet, an animal's: 0.5)
uniform float neck = -1.0;               // game px from the cell's top to the shoulders (-1: no face)
uniform vec3 ink = vec3(0.120, 0.080, 0.065);
uniform vec3 paper = vec3(0.955, 0.915, 0.825);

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
	float dark_line = 0.0;     // ...and how much of this spot IS a dark line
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
			vec2 d3 = d - vec2(1.25, 1.75) * r;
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
			dark_line += is_line * c.a * e6;
			darkw += e6;
		}
	}
	a1 /= w1;
	a2 /= w2;
	dark_line /= darkw;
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
		float facing = dot(nd, normalize(vec2(-0.5, -0.86)));       // 1: toward the light

		vec3 plain = soft / max(softw, 0.0001);
		vec3 col = fill / max(fillw, 0.0001);
		col = mix(vec3(luma(col)), col, 1.06);
		float coat = 1.0 - smoothstep(0.16, 0.34, luma(col));
		col = mix(col, col * 1.25 + vec3(0.075, 0.065, 0.060), coat);          // black would swallow its own lines
		vec3 body = mix(col, paper * (0.35 + 0.75 * col), 0.20);
		bool face = neck > 0.0 && g.y < neck;

		// shade in lines: level across, sagging round the body toward the side it turns away on
		float turned = clamp(0.5 - 0.62 * facing * len + (0.80 - a3) * 0.85, 0.0, 1.0);
		float dark = smoothstep(0.26, 0.9, turned);
		float hair = 1.0 - smoothstep(0.34, 0.50, luma(col));              // on a head, only the hair is cut; skin is left clean
		dark = max(dark, 0.36) * (face ? hair * 0.9 : 1.0) + coat * 0.08;
		float gap = mix(1.45, 1.2, fine < 0.9 ? 1.0 : 0.0);
		float u = (g.y - n.x * 1.6 + g.x * 0.20) / gap + (vn(g * 0.35 + id * 9.0) - 0.5) * 0.35;
		float f = abs(fract(u) - 0.5) * 2.0;
		float wd = dark * 0.72 * smoothstep(0.05, 0.25, dark);
		float cutline = (1.0 - smoothstep(wd - 0.15, wd + 0.15, f)) * smoothstep(0.04, 0.16, dark);
		body = mix(body, body * vec3(0.90, 0.87, 0.86), max(dark - 0.36, 0.0) * 0.9);
		body = mix(body, mix(ink, col * 0.35, 0.35), cutline * 0.86);
		// the paper left bare where the light catches it
		body = mix(body, paper, 0.42 * smoothstep(0.55, 0.95, facing * len) * smoothstep(0.72, 0.95, a1) * (face ? 0.5 : 1.0));

		float inner = smoothstep(0.50, 0.60, dark_line);
		inner *= mix(0.55 * smoothstep(0.4, -0.3, facing), 1.0, smoothstep(0.86, 0.985, a2));
		body = mix(body, mix(ink, plain, 0.2), inner * 0.95);
		if (neck < 0.0 || g.y < neck) {
			float mark = luma(wide / max(widew, 0.0001)) - luma(plain);
			body = mix(body, mix(ink, plain, 0.6) * (1.0 - 0.6 * smoothstep(0.12, 0.45, mark)), smoothstep(0.05, 0.11, mark) * smoothstep(0.80, 0.97, a2) * (neck > 0.0 ? 1.0 : smoothstep(0.84, 0.97, a1)));
		}
		// the contour: thin toward the light, swelling underneath
		float low = 0.5 - 0.5 * facing;
		float inside = smoothstep(0.46, 0.54, a1);
		float from = mix(0.40, 0.25, low);
		float line = smoothstep(from, from + 0.07, a2) * (1.0 - smoothstep(mix(0.50, 0.62, low), mix(0.57, 0.70, low), a1));
		vec3 c = mix(body, ink, line * 0.97);
		COLOR = vec4(mix(ink, c, inside), max(inside, line));
	}
}
