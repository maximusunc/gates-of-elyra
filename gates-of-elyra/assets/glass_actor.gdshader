shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Redraws a character's sprite sheet as a GLASS PAINTING (Stillglass), once, on the GPU (ScratchLook): every cell comes out
// at 3 texels a game px. Each of its own colours becomes smooth enamel, a little richer, rounded by one soft light from the
// upper left and deepening away from it, with a fine bottle-dark line round it and a wet touch of light along the lit side.
// A face is left clean. The silhouette, the pose, the clothes and their colours are the sheet's own.

uniform sampler2D src : filter_nearest;
uniform vec2 src_origin = vec2(0.0);
uniform vec2 src_cell = vec2(32.0);
uniform float px = 1.0;                  // texels of the sheet a game px
uniform float out_px = 3.0;              // texels a game px drawn here
uniform float fine = 1.0;                // the size of its smallest marks, game px (a finer sheet, an animal's: 0.5)
uniform float neck = -1.0;               // game px from the cell's top to the shoulders (-1: no face)
uniform vec3 ink = vec3(0.055, 0.135, 0.175);      // the line
uniform vec3 light = vec3(1.0, 0.985, 0.930);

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
			float e7 = exp(-dot(d3, d3) / (3.4 * r * r));
			a3 += c.a * e7;
			w3 += e7;
			w2 += e2;
			lean -= d * c.a * exp(-dd / (4.5 * r * r));
			float e3 = c.a * exp(-dd * 2.6);
			soft += c.rgb * e3;
			softw += e3;
			float e4 = c.a * exp(-dd / (7.0 * r * r));
			wide += c.rgb * e4;
			widew += e4;
			float is_line = 1.0 - smoothstep(0.09, 0.17, luma(c.rgb));
			float e5 = c.a * exp(-dd / (blend * r * r)) * (1.02 - is_line) + 0.0005 * c.a * (1.02 - is_line) * exp(-dd / (2.0 * r * r));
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
		// smooth enamel: the sheet's own colour, a little richer
		vec3 col = fill / max(fillw, 0.0001);
		col = clamp(mix(vec3(luma(col)), col, 1.12) * 1.04 + 0.01, 0.0, 1.0);
		float coat = 1.0 - smoothstep(0.20, 0.38, luma(col));
		col = mix(col, vec3(0.185, 0.270, 0.360), 0.42 * coat);                      // black is deep blue glass
		// rounded: away from the light it deepens, toward it it glows
		float turned = 1.0 - smoothstep(0.12, 0.95, a3);
		vec3 body = mix(col, col * mix(vec3(0.56, 0.58, 0.74), vec3(0.72, 0.78, 0.90), coat), turned * (face ? 0.45 : 0.66));
		body = mix(body, light, ((1.0 - turned) * 0.10 + 0.16 * smoothstep(0.1, 0.8, facing) * (1.0 - coat * 0.5)) * (face ? 0.35 : 1.0));
		// the wet touch along the lit side, broken here and there
		float broken = smoothstep(0.34, 0.46, vn((g + id * vec2(7.0, 37.0)) * vec2(0.42, 0.42)));
		float wet = smoothstep(0.42, 0.62, facing) * smoothstep(0.95, 0.88, a2) * smoothstep(0.74, 0.80, a2) * broken;
		body = mix(body, light, wet * (face ? 0.34 : 0.66));
		vec3 plain = soft / max(softw, 0.0001);
		float inner = smoothstep(0.50, 0.58, dark);
		inner *= mix(0.55 * smoothstep(0.4, -0.3, facing), 1.0, smoothstep(0.86, 0.985, a2));
		body = mix(body, mix(ink, plain, 0.25), inner * 0.95);
		if (neck < 0.0 || g.y < neck) {     // a face is read by its eyes and mouth: as they are, a little darker
			float mark = luma(wide / max(widew, 0.0001)) - luma(plain);
			mark *= neck > 0.0 ? mix(1.0, 0.30, smoothstep(0.17, 0.27, luma(plain))) : 1.0;     // (a lock of hair is not an eye)
			body = mix(body, mix(ink, plain, 0.6) * (1.0 - 0.6 * smoothstep(0.12, 0.45, mark)), smoothstep(0.05, 0.11, mark) * smoothstep(0.80, 0.97, a2) * (neck > 0.0 ? 1.0 : smoothstep(0.84, 0.97, a1)));
		}
		// the carved line: even, a little heavier underneath
		float low = 0.5 - 0.5 * facing;
		float inside = smoothstep(0.46, 0.54, a1);
		float from = mix(0.34, 0.22, low);
		float line = smoothstep(from, from + 0.06, a2) * (1.0 - smoothstep(mix(0.53, 0.60, low), mix(0.60, 0.68, low), a1));
		vec3 c = mix(body, ink, line * 0.97);
		COLOR = vec4(mix(ink, c, inside), max(inside, line));
	}
}
