shader_type canvas_item;
// Thimblewick's long grass behind the fence (the Far Side): ONE quad, every blade worked out per pixel, so nothing is
// drawn per blade on the CPU. The same grass FetchFx's rustle shivers when the companion is back there: tall blades in
// the same two greens, each with a lighter inner line, rows of them standing one behind another (a nearer row hides
// the one behind it), leaning a little and swaying in a slow wind. Coordinates are WORLD px (the node sits at the
// world's origin), snapped to whole pixels so it stays crisp like the rest of the pixel art.

uniform vec4 light_col : source_color = vec4(0.34, 0.62, 0.22, 1.0);
uniform vec4 dark_col : source_color = vec4(0.20, 0.46, 0.18, 1.0);
uniform vec4 under_col : source_color = vec4(0.13, 0.30, 0.11, 0.6);  // the shade down among the stems
uniform float top = -1200.0;       // world y of the back row's roots
uniform float front = -704.0;      // world y of the front row's roots
uniform float left = -1600.0;
uniform float right = 1600.0;
uniform float spacing = 4.4;       // px between blades in a row
uniform float row_step = 5.0;      // px between rows
uniform float h_min = 24.0;
uniform float h_max = 40.0;
uniform float sway = 1.6;          // px the tips move in the wind
uniform float wind = 1.2;

varying vec2 world;

void vertex() {
	world = VERTEX;
}

float hash(vec2 v) {
	return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453);
}

// soft value noise, for patches of lighter and darker grass across the field
float patch(vec2 v) {
	vec2 i = floor(v);
	vec2 f = fract(v);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 p = floor(world) + 0.5;
	if (p.x < left || p.x > right || p.y > front + 1.0) {
		discard;
	}
	// rows whose roots are at or below this pixel and close enough for a blade to reach it, nearest first
	float k_hi = floor((min(p.y + h_max, front) - top) / row_step);
	float k_lo = max(0.0, ceil((p.y - top) / row_step));
	vec4 col = vec4(0.0);
	bool hit = false;
	for (int i = 0; i < 10; i++) {
		float k = k_hi - float(i);
		if (k < k_lo) {
			break;
		}
		float yb = top + k * row_step;
		float off = hash(vec2(k, 7.0)) * spacing;
		float cf = floor((p.x - off) / spacing);
		for (int j = -1; j <= 1; j++) {
			float c = cf + float(j);
			vec2 id = vec2(c, k);
			float xc = off + c * spacing + (hash(id + 17.0) - 0.5) * spacing * 0.6;
			float h = mix(h_min, h_max, hash(id));
			float t = (yb - p.y) / h;
			if (t < 0.0 || t > 1.0) {
				continue;
			}
			float lean = (hash(id + 31.0) - 0.5) * 7.0 + sin(TIME * wind + xc * 0.021 + yb * 0.043) * sway;
			float x = xc + lean * t * t;
			float w = mix(1.6, 0.45, t);
			float d = p.x - x;
			if (abs(d) <= w) {
				vec3 base = hash(id + 5.0) < 0.5 ? light_col.rgb : dark_col.rgb;
				if (d > 0.0 && t < 0.75) {
					base = mix(base, vec3(1.0), 0.2);          // the lighter inner line
				}
				base *= mix(0.72, 1.0, smoothstep(0.0, 0.6, t)); // darker down at the roots
				base *= 0.86 + 0.24 * patch(vec2(xc, yb) * vec2(0.012, 0.02));  // patches across the field
				col = vec4(base, 1.0);
				hit = true;
				break;
			}
		}
		if (hit) {
			break;
		}
	}
	if (!hit) {
		if (p.y < top) {
			discard;
		}
		col = under_col;
	}
	COLOR = col;
}
