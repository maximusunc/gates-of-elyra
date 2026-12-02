shader_type canvas_item;
// DOZEWOOD's NIGHT WATCH sky (NightWatchView): what you see lying in your cottage's hammock looking up. One quad over
// the whole view: a deep night going lilac at the edges, two layers of stars that twinkle, a soft milky band, the moon
// with its halo, and slow clouds drifting across it all. `look` slides the sky as the view tilts up, so it seems to
// come down from the treetops; `alpha` brings it in over the ordinary view. `soft` (0..1) puts it a little out of focus
// (eyes just opened: the stars and the moon swim larger and dimmer). A SHOOTING STAR: `star_line` (from xy, travel zw,
// sky units: from just off one side of the view to off the other), `star_tail` (its tail's length) and `star_t` (0..1
// through its crossing; < 0 none): a thin bright head with a fading tail, crossing the whole sky.

uniform vec3 top : source_color = vec3(0.05, 0.06, 0.16);
uniform vec3 edge : source_color = vec3(0.20, 0.16, 0.34);
uniform vec3 band : source_color = vec3(0.62, 0.58, 0.86);
uniform vec3 moon : source_color = vec3(0.98, 0.95, 0.86);
uniform vec3 cloud : source_color = vec3(0.16, 0.13, 0.26);
uniform vec2 moon_at = vec2(0.24, -0.22);   // in sky units (the view's height is 1), from the middle
uniform vec2 look = vec2(0.0, 0.0);         // how far the sky has slid (sky units)
uniform float aspect = 1.7778;
uniform float alpha = 1.0;
uniform float soft = 0.0;
uniform vec4 star_line = vec4(0.0);
uniform float star_t = -1.0;
uniform float star_tail = 0.32;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

// One layer of stars: cells of `scale` per sky unit, a star in a `share` of them, twinkling.
float stars(vec2 p, float scale, float share, float size) {
	vec2 c = floor(p * scale);
	vec2 f = fract(p * scale);
	float h = hash(c);
	if (h > share) {
		return 0.0;
	}
	vec2 at = vec2(hash(c + 3.1), hash(c + 7.7)) * 0.7 + 0.15;
	float d = length(f - at);
	float tw = 0.65 + 0.35 * sin(TIME * (0.8 + 2.0 * hash(c + 1.3)) + h * 40.0);
	float sz = size * (1.0 + 2.2 * soft);
	return smoothstep(sz, 0.0, d) * tw * (0.5 + 0.5 * hash(c + 5.5)) / (1.0 + 2.5 * soft);
}

void fragment() {
	vec2 q = (UV - 0.5) * vec2(aspect, 1.0);
	vec2 p = q + look;
	float r = length(q) / (0.5 * length(vec2(aspect, 1.0)));
	vec3 col = mix(top, edge, smoothstep(0.25, 1.0, r));
	// the milky band, across the sky on a slant
	vec2 n = normalize(vec2(0.55, 1.0));
	float d = dot(p - vec2(0.05, 0.0), n);
	float b = exp(-d * d * 22.0) * (0.45 + 0.55 * fbm(p * 3.2 + 4.0));
	col += band * b * 0.22;
	// stars: many faint ones, more in the band, and a few bright
	float s = stars(p, 70.0, 0.22 + 0.4 * b, 0.11) * 0.7 + stars(p + 13.0, 26.0, 0.10, 0.10) * 1.0;
	col += vec3(0.92, 0.92, 1.0) * s;
	// the moon and its halo
	float m = length(p - moon_at);
	float disc = smoothstep(0.052 + 0.03 * soft, 0.046 - 0.02 * soft, m);
	float shade = 0.86 + 0.14 * fbm((p - moon_at) * 40.0);
	col = mix(col, moon * shade, disc);
	col += moon * exp(-m * 7.5) * 0.22;
	// slow clouds drifting over everything, lit at their edges by the moon
	vec2 cp = p * 1.6 + vec2(TIME * 0.006, TIME * 0.0025);
	float cl = fbm(cp);
	float cover = smoothstep(0.52, 0.78, cl);
	vec3 cc = cloud + moon * 0.20 * exp(-m * 3.0) * (1.0 - smoothstep(0.6, 0.78, cl));
	col = mix(col, cc, cover * 0.85);
	// a shooting star: its head runs along the line (quick, slowing a little), the tail behind it fading, the whole
	// streak brightening in and fading out
	if (star_t >= 0.0 && star_t <= 1.0) {
		vec2 a = star_line.xy;
		vec2 v = star_line.zw;
		float run = mix(star_t, 1.0 - (1.0 - star_t) * (1.0 - star_t), 0.25);   // (a touch quicker at first)
		vec2 head = a + v * run;
		float len_v = length(v);
		vec2 dir = v / max(len_v, 1e-4);
		float tail = star_tail * smoothstep(0.0, 0.08, star_t);
		vec2 rel = p - head;
		float along = -dot(rel, dir);                 // how far back along the tail (0 at the head)
		float across = abs(dot(rel, vec2(-dir.y, dir.x)));
		float in_tail = step(-0.004, along) * (1.0 - smoothstep(0.0, max(tail, 1e-4), along));
		float w = 0.0026 * (1.0 + 0.6 * (1.0 - along / max(tail, 1e-4)));
		float line = smoothstep(w, 0.0, across) * in_tail;
		float glow_head = exp(-dot(rel, rel) * 9000.0);
		float life = smoothstep(0.0, 0.06, star_t) * (1.0 - smoothstep(0.82, 1.0, star_t));
		col += vec3(0.96, 0.95, 1.0) * (line * 0.95 + glow_head * 0.9) * life;
	}
	// a soft dark round the edge of the view
	col *= 1.0 - 0.35 * smoothstep(0.55, 1.05, r);
	COLOR = vec4(col, alpha);
}
