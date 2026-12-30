shader_type canvas_item;
render_mode unshaded;
// The ground of the glowing Nocthollow: moss, seen by the light of what grows in it, warm blue where feet have just been; and the lake, which holds the
// light along its banks. One grid of points that goes along with the view (GlowGround), so how still it is somewhere is worked out per point.
#include "res://assets/glow_light.gdshaderinc"

uniform sampler2D stuff : filter_linear, repeat_enable;     // red: moss; blue: ripples
uniform sampler2D humps : filter_linear, repeat_enable;     // how it lies: which way each bit of it faces
uniform sampler2D map : filter_linear, repeat_disable;      // red: how far from the water's edge; green: the ways people walk; blue: clumps
varying vec2 at;
varying float still;

varying vec3 from_left;
varying vec3 from_right;
varying vec3 from_back;
varying vec3 from_front;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	still = still_at(at);
	from_left = around(at + vec2(-24.0, 0.0));
	from_right = around(at + vec2(24.0, 0.0));
	from_back = around(at + vec2(0.0, -20.0));
	from_front = around(at + vec2(0.0, 20.0));
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 q = (at - map_rect.xy) / map_rect.zw;
	vec3 m = texture(map, q).rgb;
	float fibre = (texture(stuff, at / 256.0).r - 0.42) / 0.16;
	float bank_ = (m.r - 0.5) * 96.0 + 2.2 * sin(at.x * 0.17 + 2.0 * sin(at.y * 0.11));
	float off = bank_ + 1.1 * fibre;
	float water = 1.0 - smoothstep(-0.8, 0.8, off);
	float lev = mix(DIM, FULL, still) * breath(at, TIME);
	float under = 0.0;                // light under feet
	float pool = 0.0;                 // and round them
	float shade = 1.0;                // and their shadow
	if (by_somebody(at, 70.0)) {
		for (int i = 0; i < count; i++) {
			under = max(under, along(at, dials[i].xy, trail[i].xy, 15.0));
			vec2 d = at - dials[i].xy;
			d.y /= FLAT;
			float r2 = dot(d, d);
			pool += (dials[i].w < 0.0 ? 0.25 : 0.5) * exp(-r2 / (dials[i].w < 0.0 ? 576.0 : 1156.0));
			shade *= 1.0 - 0.75 * exp(-(d.x * d.x + d.y * d.y * 3.0) / 60.0);
		}
	}
	vec3 sea = mix(vec3(0.03, 0.80, 0.90), vec3(0.03, 0.44, 0.95), 0.5 + 0.5 * sin(at.x * 0.006 + at.y * 0.004));
	vec3 light = vec3(0.0);
	if (water < 0.999) {
		vec2 n = (texture(humps, at / vec2(420.0, 300.0)).rg * 2.0 - 1.0) * vec2(1.0, -1.0);
		vec3 falls = falls_on(n, from_left * lev, from_right * lev, from_back * lev, from_front * lev, 0.85);
		float hue = 0.5 + 0.5 * sin(at.x * 0.013 + at.y * 0.02) * sin(at.x * 0.019 - at.y * 0.011 + 2.0);
		vec3 c = mix(vec3(0.045, 0.15, 0.10), vec3(0.085, 0.080, 0.19), hue);
		c = mix(c, vec3(0.10, 0.10, 0.14), m.g * 0.55);
		float tip = pow(clamp(fibre * 0.30 + 0.42, 0.0, 1.5), 2.2);          // (only the tips of it catch the light)
		light = c * falls * (0.16 + 2.6 * tip) * mix(0.5, 1.2, m.b) * 0.95;
		light += sea * (under * 0.85 + pool * 0.45) * (tip * 0.95 + 0.015) * 0.55;
		light *= mix(0.35, 1.0, smoothstep(0.0, 4.0, off)) * shade;
	}
	if (water > 0.001) {
		float a = (texture(stuff, vec2(at.x + TIME * 3.0, at.y - TIME * 1.6) / vec2(256.0, 200.0)).b - 0.4) / 0.18;
		float b = (texture(stuff, vec2(at.x - TIME * 2.2, at.y + TIME * 1.1) / vec2(371.0, 290.0) + 0.37).b - 0.4) / 0.18;
		float rip = pow(clamp(a * 0.6 + b * 0.7 - 0.35, 0.0, 3.0), 1.5);
		float bank = smoothstep(-46.0, 0.0, off);
		vec3 w = vec3(0.002, 0.010, 0.028) * (0.5 + 0.9 * m.b) + vec3(0.01, 0.16, 0.20) * bank * bank * (0.22 + rip * 0.55) * (0.40 + 0.60 * still) + sea * pool * 0.4 * (rip * 0.5 + 0.05);
		vec2 bent = vec2((a - b) * 5.0, 0.0);
		w += (around(at + bent + vec2(0.0, 26.0)) + around(at + bent + vec2(0.0, -30.0)) + around(at + bent + vec2(0.0, -58.0)) * 0.6) * lev * (0.05 + rip * 0.12);       // (what shines on the bank, drawn out in the water)
		w += vec3(0.02, 0.06, 0.11) * rip * (0.20 + 0.15 * still);
		vec2 cell = floor(at / 11.0);              // (stars in it, or something that shines down there)
		float h = hash(cell);
		vec2 d = fract(at / 11.0) - vec2(0.25 + 0.5 * hash(cell + 7.0), 0.25 + 0.5 * hash(cell + 13.0));
		w += vec3(0.5, 0.9, 1.0) * step(0.80, h) * exp(-dot(d, d) * 700.0) * (h - 0.72) * 4.0 * (0.7 + 0.3 * sin(TIME * 1.1 + h * 90.0)) * (0.5 + 0.5 * still);
		w *= mix(1.0, 0.45, smoothstep(-5.0, -1.0, off));          // (dark under the bank)
		float lap = bank_ + 3.4 + 0.9 * sin(TIME * 0.8 + at.x * 0.09 + at.y * 0.05);
		w += sea * exp(-lap * lap * 1.6) * (0.05 + 0.13 * m.b + 0.10 * still);          // (and a thread of light where it laps)
		light = mix(light, w, water);
	}
	COLOR = vec4(shown(light), 1.0);
}
