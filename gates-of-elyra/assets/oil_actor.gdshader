shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Redraws a character's sprite sheet in OILS, once, on the GPU (ScratchLook): every cell comes out at 3 texels a game px. Three coats of short strokes, each
// finer than the last, each stroke one colour off the sheet and laid along the form; their bristles catch the light. A face keeps its eyes and mouth. Every
// picture is painted afresh, so somebody walking is alive with it. The silhouette, the pose, the clothes and their colours are the sheet's own.

uniform sampler2D src : filter_nearest;
uniform vec2 src_origin = vec2(0.0);
uniform vec2 src_cell = vec2(32.0);
uniform float px = 1.0;                  // texels of the sheet a game px
uniform float out_px = 3.0;              // texels a game px drawn here
uniform float fine = 1.0;                // the size of its smallest marks, game px (an animal's: 0.5)
uniform float neck = -1.0;               // game px from the cell's top to the shoulders (-1: no face)
const vec3 LAMP = vec3(-0.478, -0.558, 0.678);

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

vec4 tap(vec2 t, ivec2 base) {
	ivec2 q = ivec2(floor(t));
	return q.x < 0 || q.y < 0 || q.x >= int(src_cell.x) || q.y >= int(src_cell.y) ? vec4(0.0) : texelFetch(src, base + q, 0);
}

// The sheet's colour there as a painter mixes it: sunny where it's light, toward violet where it's dark.
vec3 mixed(vec3 c) {
	float l = luma(c);
	vec3 o = c * 1.08;
	o = mix(o, o * 0.55 + vec3(0.29, 0.31, 0.61) * 0.42, smoothstep(0.55, 0.10, l) * 0.34);
	return clamp(mix(o, o * vec3(1.10, 1.03, 0.88), smoothstep(0.4, 0.8, l)), 0.0, 1.0);
}

void fragment() {
	vec2 ocell = src_cell / px * out_px;
	vec2 id = floor(pos / ocell);
	vec2 g = (pos - id * ocell) / out_px;       // game px into the cell
	ivec2 base = ivec2(src_origin + id * src_cell);
	float size = mix(0.72, 1.0, smoothstep(0.5, 1.0, fine));
	bool face = neck > 0.0 && g.y < neck;
	// what's under the strokes: the sheet, a little soft
	float s = 0.55 * size, a = 0.0, w = 0.0, wa = 0.0;
	vec3 under = vec3(0.0), wide = vec3(0.0);
	float ww = 0.0, wu = 0.0, ws = 0.0;
	vec3 sharp = vec3(0.0);
	for (int y = -4; y <= 4; y++) {
		for (int x = -4; x <= 4; x++) {
			vec2 d = vec2(float(x), float(y)) * 0.45 * size;
			vec4 c = tap((g + d) * px, base);
			float e = exp(-dot(d, d) / (2.0 * s * s)), e2 = exp(-dot(d, d) / (4.5 * size * size));
			a += c.a * e;
			w += e;
			float q = c.a * e * (0.03 + smoothstep(0.08, 0.16, luma(c.rgb)));      // (the sheet's own outline is let go)
			under += c.rgb * q;
			wu += q;
			sharp += c.rgb * c.a * exp(-dot(d, d) / (0.22 * size * size));
			ws += c.a * exp(-dot(d, d) / (0.22 * size * size));
			wide += c.rgb * c.a * e2;
			ww += c.a * e2;
		}
	}
	under /= max(wu, 1e-4);
	sharp /= max(ws, 1e-4);
	wide /= max(ww, 1e-4);
	a /= w;
	if (a < 0.06) {
		COLOR = vec4(0.0);
	} else {
		vec3 col = mixed(under);
		vec3 n = vec3(0.0, 0.0, 1.0);
		float cover = smoothstep(0.40, 0.60, a);
		for (int k = 0; k < 3; k++) {
			float cell = (k == 0 ? 3.3 : k == 1 ? 2.1 : 1.35) * size * (face ? 0.72 : 1.0);
			vec2 gi = floor(g / cell);
			float best = -1.0;
			vec3 bc = vec3(0.0), bn = vec3(0.0, 0.0, 1.0);
			float ba = 0.0;
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 q = gi + vec2(float(x), float(y));
					vec2 r = q * 1.37 + id * vec2(17.3, 31.7) + float(k) * 9.1;
					float h = hash(r);
					if (h < best || (k > 0 && hash(r + 5.5) > 0.80))
						continue;
					vec2 c = (q + 0.5 + (vec2(hash(r + 1.1), hash(r + 2.2)) - 0.5) * 0.7) * cell;
					vec4 m = tap(c * px, base);
					if (m.a < 0.5)
						continue;
					// along the form: across the way its light and its edge change
					float e = 1.5 * size;
					vec4 l = tap((c - vec2(e, 0.0)) * px, base), rr = tap((c + vec2(e, 0.0)) * px, base), u = tap((c - vec2(0.0, e)) * px, base), dd = tap((c + vec2(0.0, e)) * px, base);
					vec2 up = vec2(luma(rr.rgb) * rr.a - luma(l.rgb) * l.a + 0.5 * (rr.a - l.a), luma(dd.rgb) * dd.a - luma(u.rgb) * u.a + 0.5 * (dd.a - u.a));
					vec2 in_ = vec2(rr.a - l.a, dd.a - u.a);                          // near an edge the colour comes from further in
					if (dot(in_, in_) > 0.5 && luma(m.rgb) < 0.15) {
						vec4 f = tap((c + normalize(in_) * 1.1 * size) * px, base);
						m = f.a > 0.5 ? f : m;
					}
					if (luma(m.rgb) < 0.13 && luma(under) > 0.2)
						m.rgb = under;
					vec2 dir = normalize(vec2(-up.y, up.x) + vec2(0.05, 0.11) * (1.0 + 2.0 * (hash(r + 7.7) - 0.5)));
					vec2 d = g - c;
					vec2 v = vec2(dot(d, dir) / (1.05 * cell), dot(d, vec2(-dir.y, dir.x)) / (0.50 * cell));
					float edge = 1.0 - smoothstep(0.82, 1.0, pow(abs(v.x), 3.0) + v.y * v.y);
					if (edge < 0.5)
						continue;
					best = h;
					float hair = (hash(vec2(floor(v.y * 2.6 + 4.0), h * 91.0)) - 0.5);        // a bristle's own load
					bc = mixed(m.rgb);
					bc += ((hash(r + 3.3) - 0.5) * (face ? 0.05 : 0.11) + hair * (face ? 0.03 : 0.07)) * mix(vec3(0.75, 0.8, 1.05), vec3(1.15, 1.0, 0.7), step(0.5, hash(r + 3.3)));
					float lean = clamp(v.y * 0.42 + hair * 0.5, -0.7, 0.7);
					bn = normalize(vec3(vec2(-dir.y, dir.x) * lean, 1.0));
					ba = edge;
				}
			}
			if (best >= 0.0) {
				// the finest coat goes only where the coats below have lost something
				float need = k < 2 ? 1.0 : smoothstep(0.03, 0.09, abs(luma(col) - luma(mixed(under))) + 0.5 * distance(col, mixed(under)));
				col = mix(col, bc, need);
				n = normalize(mix(n, bn, need));
				cover = max(cover, smoothstep(0.16, 0.34, a) * need);           // (a stroke may run over the edge a little)
			}
		}
		col *= 1.0 + 0.55 * (dot(n, LAMP) - LAMP.z);
		if (neck < 0.0 || face) {       // eyes and mouth: as they are, one clear touch
			float mark = abs(luma(wide) - luma(sharp)) * smoothstep(0.90, 0.99, a);
			float skin = smoothstep(0.42, 0.56, luma(wide));                       // (a lock of hair is not an eye)
			col = mix(col, mix(col, mixed(under), 0.45 * float(face)), skin);     // a face is laid in quietly
			col = mix(col, sharp * (luma(sharp) < luma(wide) ? 0.55 : 1.0), smoothstep(0.06, 0.13, mark) * (face ? skin : 1.0));
		}
		COLOR = vec4(col, cover);
	}
}
