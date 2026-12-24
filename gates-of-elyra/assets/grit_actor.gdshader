shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Redraws a character's sprite sheet in PASTEL ON SANDPAPER (Hollowsong), once, on the GPU (ScratchLook): every cell comes out
// at 3 texels a game px. Each of its own colours is rubbed on over the dark paper, which shows between the grains; chalk is pressed
// along the lit top and a violet dragged under it; the outline is only where the paper was left bare. A face is rubbed in harder, so
// it stays easy to read. The silhouette, the pose, the clothes and their colours are the sheet's own.

uniform sampler2D src : filter_nearest;
uniform vec2 src_origin = vec2(0.0);
uniform vec2 src_cell = vec2(32.0);
uniform float px = 1.0;                  // texels of the sheet a game px
uniform float out_px = 3.0;              // texels a game px drawn here
uniform float fine = 1.0;                // the size of its smallest marks, game px (a finer sheet, an animal's: 0.5)
uniform float neck = -1.0;               // game px from the cell's top to the shoulders (-1: no face)
uniform vec3 ink = vec3(0.190, 0.095, 0.115);      // bare paper, and charcoal
uniform vec3 paper = vec3(1.0, 0.945, 0.800);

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
		// one flat ink: the sheet's own colour, a little bolder
		vec3 col = fill / max(fillw, 0.0001);
		col = clamp(mix(vec3(luma(col)), col, 1.10), 0.0, 1.0);
		float coat = 1.0 - smoothstep(0.20, 0.38, luma(col));
		col = mix(col, vec3(0.330, 0.190, 0.270), 0.42 * coat);                      // black prints as a deep plum
		vec3 body = col;
		bool face = neck > 0.0 && g.y < neck;
		float turned = 1.0 - smoothstep(-0.03, 0.03, a3 - (face ? 0.34 : 0.58));
		body *= mix(vec3(1.0), mix(vec3(0.74, 0.54, 0.60), vec3(0.80, 0.66, 0.74), coat), turned);
		// the sun's side: a cut of lighter ink
		float sun = smoothstep(0.30, 0.42, facing) * smoothstep(0.93, 0.88, a2) * (1.0 - turned);
		float grain = vn(g * 2.3 + id * 7.0) * 0.6 + vn(g * vec2(1.1, 1.5) + id * 3.0 + 9.0) * 0.4;       // how high this grain stands
		if (fine < 0.9) {       // an animal's face is a few grains across: a finer paper under it
			grain = vn(g * 3.6 + id * 7.0) * 0.6 + vn(g * vec2(1.8, 2.4) + id * 3.0 + 9.0) * 0.4 - 0.05;
		}
		grain = clamp((grain - 0.5) * 1.75 + 0.5, 0.0, 1.0);
		float grain2 = clamp((vn(g * (fine < 0.9 ? 3.4 : 2.1) + id * 5.0 + 31.0) - 0.5) * (fine < 0.9 ? 0.8 : 1.3) + 0.5, 0.0, 1.0);
		body = mix(body * 1.10 + vec3(0.03, 0.02, 0.01), body * 0.90, smoothstep(0.35, 0.65, grain2));
		body = mix(body, mix(ink, body, 0.55), smoothstep(-0.10, 0.10, grain - (face ? 1.2 : (fine < 0.9 ? 0.90 : 0.82))));
		sun *= smoothstep(0.75, 0.55, grain);
		body = mix(body, paper, sun * (face ? 0.34 : 0.58) * (1.0 - 0.45 * coat));
		vec3 plain = soft / max(softw, 0.0001);
		float inner = smoothstep(0.50, 0.58, dark);
		inner *= mix(0.55 * smoothstep(0.4, -0.3, facing), 1.0, smoothstep(0.86, 0.985, a2));
		body = mix(body, mix(ink, plain, 0.25), inner * 0.95);
		if (neck < 0.0 || g.y < neck) {     // a face is read by its eyes and mouth: as they are, a little darker
			float mark = luma(wide / max(widew, 0.0001)) - luma(plain);
			body = mix(body, mix(ink, plain, 0.6) * (1.0 - 0.6 * smoothstep(0.12, 0.45, mark)), smoothstep(0.05, 0.11, mark) * smoothstep(0.80, 0.97, a2) * (neck > 0.0 ? 1.0 : smoothstep(0.84, 0.97, a1)));
		}
		// a sliver of the darkest ink down the side away from the sun
		float low = 0.5 - 0.5 * facing;
		float inside = smoothstep(0.46, 0.54, a1);
		float from = mix(0.34, 0.20, low);
		float line = smoothstep(from, from + 0.06, a2) * (1.0 - smoothstep(mix(0.53, 0.60, low), mix(0.60, 0.68, low), a1));
				vec3 c = mix(body, ink, line * 0.97);
		COLOR = vec4(mix(ink, c, inside), max(inside, line));
	}
}
