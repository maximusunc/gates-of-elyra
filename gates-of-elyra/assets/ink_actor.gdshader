shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Redraws a character's sprite sheet in INK WASH (Steamhollow), once, on the GPU (ScratchLook): every cell comes out at 3
// texels a game px. The body is paper; its own colours are laid over it as loose washes, thin where the light falls (the
// upper left) and gathered darker along the lower edge; then one brush line goes round it, swelling underneath and
// lifting away on the lit side. A face is left clean, with its eyes and mouth in ink. The silhouette, the pose, the
// clothes and their colours are the sheet's own.

uniform sampler2D src : filter_nearest;
uniform vec2 src_origin = vec2(0.0);
uniform vec2 src_cell = vec2(32.0);
uniform float px = 1.0;                  // texels of the sheet a game px
uniform float out_px = 3.0;              // texels a game px drawn here
uniform float fine = 1.0;                // the size of its smallest marks, game px (a finer sheet, an animal's: 0.5)
uniform float neck = -1.0;               // game px from the cell's top to the shoulders (-1: no face)
uniform vec3 ink = vec3(0.13, 0.13, 0.16);
uniform vec3 paper = vec3(0.957, 0.938, 0.890);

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
			w2 += e2;
			float e3 = c.a * exp(-dd * 2.6);
			soft += c.rgb * e3;
			softw += e3;
			float e4 = c.a * exp(-dd / (7.0 * r * r));
			wide += c.rgb * e4;
			widew += e4;
			float is_line = 1.0 - smoothstep(0.09, 0.17, luma(c.rgb));
			float e5 = c.a * exp(-dd / (0.75 * r * r)) * (1.02 - is_line);
			fill += c.rgb * e5;
			fillw += e5;
			float e6 = exp(-dd / (0.55 * r * r));
			dark += is_line * c.a * e6;
			darkw += e6;
		}
	}
	a1 /= w1;
	a2 /= w2;
	dark /= darkw;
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
		vec2 gg = g + id * 37.0;
		float pool = vn(gg * 0.34) * 0.65 + vn(gg * 0.9) * 0.35;
		float grain = vn(gg * 2.6);

		vec3 col = fill / max(fillw, 0.0001);
		// a wash: the colour let through paper, thin in the light, gathered below
		float load = 0.80 + 0.55 * (pool - 0.5) - 0.50 * len * smoothstep(0.0, 0.8, facing) + 0.34 * len * smoothstep(0.1, 0.9, -facing);
		load += 0.10 * (grain - 0.5);
		vec3 tint = clamp(col / max(max(col.r, max(col.g, col.b)), 0.35) * mix(0.72, 1.0, luma(col)), 0.03, 1.0);
		tint = mix(tint, clamp(col * 1.06, 0.03, 1.0), 0.72);
		float coat = 1.0 - smoothstep(0.26, 0.42, luma(col));      // a dark coat: ink let down with water, so its form still shows
		tint = mix(tint, vec3(0.27, 0.27, 0.31), 0.30 * coat);
		load = mix(load, 0.92 + 0.45 * (pool - 0.5), 0.62 * coat);
		vec3 body = paper * exp(log(tint) * clamp(load, 0.12, 1.35));
		// a lit edge left almost bare
		body = mix(body, paper, 0.60 * smoothstep(0.5, 0.95, facing) * smoothstep(0.55, 0.85, len) * smoothstep(0.35, 0.7, pool) * smoothstep(0.2, 0.5, luma(col)));
		// the sheet's inner dark lines, drawn with the tip; solid dark places (boots, black hair) one wet dark wash
		vec3 plain = soft / max(softw, 0.0001);
		float inner = smoothstep(0.40, 0.66, dark);
		// (the sheet's own outline gives way to the brush's: only a grey of it is left on the shaded side)
		inner *= mix(0.62 * smoothstep(0.5, -0.4, facing), 1.0, smoothstep(0.86, 0.985, a2));
		body = mix(body, mix(ink, plain, 0.35) * (0.9 + 0.35 * pool), inner * 0.92);
		if (neck < 0.0 || g.y < neck) {     // a face is read by its eyes and mouth: as they are, a little darker
			float mark = luma(wide / max(widew, 0.0001)) - luma(plain);
			body = mix(body, plain * (1.0 - 0.75 * smoothstep(0.12, 0.45, mark)), smoothstep(0.04, 0.12, mark) * smoothstep(0.80, 0.97, a2) * (neck > 0.0 ? 1.0 : smoothstep(0.84, 0.97, a1)));
		}
		// the brush line: its width swells below and thins toward the light, and it breaks where the brush lifts
		float press = 0.5 - 0.42 * facing + 0.55 * (vn(gg * 0.23 + 9.0) - 0.5);
		float inside = smoothstep(0.44, 0.56, a1);
		float from = mix(0.40, 0.20, clamp(press, 0.0, 1.0));
		float line = smoothstep(from, from + 0.10, a2) * (1.0 - smoothstep(mix(0.47, 0.60, clamp(press, 0.0, 1.0)), mix(0.56, 0.74, clamp(press, 0.0, 1.0)), a1));
		line *= mix(0.30, 0.95, smoothstep(0.0, 0.5, press)) * (0.86 + 0.22 * grain);
		vec3 c = mix(body, ink, clamp(line, 0.0, 1.0));
		COLOR = vec4(mix(ink, c, inside), max(inside, clamp(line, 0.0, 1.0)));
	}
}
