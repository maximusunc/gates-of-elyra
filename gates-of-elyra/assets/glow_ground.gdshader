shader_type canvas_item;
render_mode unshaded;
// The ground of the glowing Nocthollow: moss, seen by the light of what grows in it, warm blue where feet have just been; and the lake, which holds the
// light along its banks. One grid of points that goes along with the view (GlowGround), so how still it is somewhere is worked out per point.
#include "res://assets/glow_light.gdshaderinc"

uniform sampler2D stuff : filter_linear, repeat_enable;     // red: moss; blue: ripples
uniform sampler2D map : filter_linear, repeat_disable;      // red: how far from the water's edge; green: the ways people walk; blue: clumps
varying vec2 at;
varying float still;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	still = still_at(at);
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 q = (at - map_rect.xy) / map_rect.zw;
	vec3 m = texture(map, q).rgb;
	float off = (m.r - 0.5) * 96.0;
	float water = 1.0 - smoothstep(-1.0, 0.6, off + (texture(stuff, at / 90.0).r - 0.4) * 5.0);
	float level = 0.45 + 0.55 * mix(DIM, FULL, still);
	vec3 near = around(at) * mix(DIM, FULL, still) * breath(at, TIME);
	float under = 0.0;                // light under feet
	float pool = 0.0;                 // and round them
	if (at.x > about.x - 70.0 && at.y > about.y - 70.0 && at.x < about.z + 70.0 && at.y < about.w + 70.0) {
		for (int i = 0; i < count; i++) {
			under = max(under, along(at, dials[i].xy, trail[i].xy, 15.0));
			vec2 d = at - dials[i].xy;
			d.y /= FLAT;
			pool += (dials[i].w < 0.0 ? 0.25 : 0.5) * exp(-dot(d, d) / (dials[i].w < 0.0 ? 576.0 : 1156.0));
		}
	}
	vec3 sea = mix(vec3(0.03, 0.80, 0.90), vec3(0.03, 0.44, 0.95), 0.5 + 0.5 * sin(at.x * 0.006 + at.y * 0.004));
	vec3 light;
	if (water < 0.999) {
		float moss = max((texture(stuff, at / 256.0).r - 0.42) / 0.16, -1.6);
		float n = 0.5 + 0.5 * sin(at.x * 0.013 + at.y * 0.02) * sin(at.x * 0.019 - at.y * 0.011 + 2.0);
		vec3 c = mix(vec3(0.045, 0.15, 0.10), vec3(0.085, 0.080, 0.19), n);
		c = mix(c, vec3(0.10, 0.10, 0.14), m.g * 0.55) * max(1.0 + moss * 0.27, 0.25);
		light = c * (vec3(0.026, 0.044, 0.11) * 1.3 + near * 2.1) * mix(0.55, 1.2, m.b);
		float blade = pow(clamp(moss * 0.40 + 0.40, 0.0, 2.0), 1.5);
		light += sea * (under * 0.85 + pool * 0.45) * (blade * 0.42 + 0.02) * 0.5;
		light *= mix(0.7, 1.0, smoothstep(0.0, 9.0, off));
		light += vec3(0.02, 0.30, 0.34) * exp(-off / 7.0) * 0.12 * mix(DIM, FULL, still);
	} else {
		light = vec3(0.0);
	}
	if (water > 0.001) {
		float a = (texture(stuff, vec2(at.x + TIME * 3.0, at.y - TIME * 1.6) / vec2(256.0, 200.0)).b - 0.4) / 0.18;
		float b = (texture(stuff, vec2(at.x - TIME * 2.2, at.y + TIME * 1.1) / vec2(371.0, 290.0) + 0.37).b - 0.4) / 0.18;
		float rip = pow(clamp(a * 0.6 + b * 0.7 - 0.35, 0.0, 3.0), 1.5);
		float bank = smoothstep(-46.0, 0.0, off);
		vec3 w = vec3(0.004, 0.020, 0.052) * (0.5 + 0.9 * m.b) + vec3(0.01, 0.16, 0.20) * bank * bank * (0.42 + rip * 0.55) + sea * pool * 0.4 * (rip * 0.5 + 0.05);
		w += near * (0.03 + rip * 0.10) + vec3(0.02, 0.06, 0.11) * rip * 0.35;
		vec2 cell = floor(at / 11.0);              // (stars in it, or something that shines down there)
		float h = hash(cell);
		vec2 d = fract(at / 11.0) - vec2(0.25 + 0.5 * hash(cell + 7.0), 0.25 + 0.5 * hash(cell + 13.0));
		w += vec3(0.5, 0.9, 1.0) * step(0.80, h) * exp(-dot(d, d) * 700.0) * (h - 0.72) * 4.0 * (0.7 + 0.3 * sin(TIME * 1.1 + h * 90.0)) * (0.5 + 0.5 * still);
		light = mix(light, w, water);
	}
	COLOR = vec4(shown(light), 1.0);
}
