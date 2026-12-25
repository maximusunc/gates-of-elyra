shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Redraws a character's sprite sheet as a CLEAR-LINE COMIC (the Bazaar's new lane), once, on the GPU (ScratchLook): every cell
// comes out at 3 texels a game px. Each of its own colours becomes one flat colour, with one flat, cooler shade on the side
// away from the sun; a thin line parts one colour from the next, and a heavier one goes all the way round. The silhouette,
// the pose, the clothes and their colours are the sheet's own; the light of the hour is laid over it as it's drawn
// (mechanics/worlds/bazaar_lane.gd).

uniform sampler2D src : filter_nearest;
uniform vec2 src_origin = vec2(0.0);
uniform vec2 src_cell = vec2(32.0);
uniform float px = 1.0;                  // texels of the sheet a game px
uniform float out_px = 3.0;              // texels a game px drawn here
uniform float fine = 1.0;                // the size of its smallest marks, game px (a finer sheet, an animal's: 0.5)
uniform float neck = -1.0;               // game px from the cell's top to the shoulders (-1: no face)
uniform vec3 ink = vec3(0.14, 0.08, 0.15);

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// (a colour in flat steps: its hue kept, its brightness one of a few)
vec3 flat_of(vec3 c) {
	float v = max(max(c.r, c.g), max(c.b, 0.001));
	float s = v * 5.0;
	float f = (floor(s) + smoothstep(0.40, 0.60, fract(s))) / 5.0;
	return c / v * mix(v, f, 0.92);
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
		// one flat colour, a little brighter than the sheet's
		vec3 col = flat_of(fill / max(fillw, 0.0001));
		col = clamp(col + (col - vec3(luma(col))) * 0.14, 0.0, 1.0);
		// where one colour stops and the next begins
		vec3 lo = vec3(9.0);
		vec3 hi = vec3(-9.0);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec4 c = TAP((at + ivec2(x, y)));
				if (c.a > 0.5) {
					lo = min(lo, c.rgb);
					hi = max(hi, c.rgb);
				}
			}
		}
		vec3 dif = hi - lo;
		float seam = smoothstep(0.30, 0.52, max(dif.r, max(dif.g, dif.b)));
		bool face = neck > 0.0 && g.y < neck;
		// the shade: one cut edge, on the side away from the sun
		float turned = 1.0 - smoothstep(-0.03, 0.03, a3 - (face ? 0.34 : 0.58));
		vec3 body = col * mix(vec3(1.0), vec3(0.72, 0.65, 0.85), turned);
		vec3 plain = soft / max(softw, 0.0001);
		float inner = max(smoothstep(0.50, 0.60, dark), face ? 0.0 : seam * 0.55);
		body = mix(body, ink, inner * 0.9 * smoothstep(0.80, 0.97, a2));
		if (neck < 0.0 || g.y < neck) {     // a face is read by its eyes and mouth: as they are, a little darker
			float mark = luma(wide / max(widew, 0.0001)) - luma(plain);
			body = mix(body, mix(ink, plain, 0.6) * (1.0 - 0.6 * smoothstep(0.12, 0.45, mark)), smoothstep(0.09, 0.15, mark) * smoothstep(0.80, 0.97, a2) * (neck > 0.0 ? 1.0 : smoothstep(0.84, 0.97, a1)));
		}
		// the line round it: even all the way
		float inside = smoothstep(0.46, 0.54, a1);
		float line = smoothstep(0.31, 0.38, a2) * (1.0 - smoothstep(0.60, 0.69, a1));
		vec3 c = mix(body, ink, line * 0.97);
		COLOR = vec4(mix(ink, c, inside), max(inside, line));
	}
}
