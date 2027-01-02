// What every oil shader of a painted world shares: the wind, the gusts that run over the land, the shadows people throw, the lamp the paint is lit by, and
// what's under it all (tools/oilpaint/pack.py makes the pictures; OilGround hands them out).
uniform sampler2D ground : filter_linear, repeat_disable;      // the land's colours before they are paint; alpha 1 grass or path, 0.6 rock, 0 sky
uniform vec4 ground_rect;
uniform sampler2D gusts : filter_linear, repeat_enable;
uniform sampler2D way : filter_linear, repeat_enable;          // which way the grass is brushed
uniform vec4 folk[10];                                         // whoever throws a shadow: where their feet are, how tall, how wide
uniform int folk_n = 0;
uniform vec2 wind = vec2(0.9326, -0.3610);                     // which way it blows
uniform float lean = -0.3693;                                  // and how far round the grass goes with it
const vec3 LAMP = vec3(-0.478, -0.558, 0.678);                 // (the room's light, up and to the left, on paint that stands off the canvas)
const vec3 SUNNY = vec3(1.0, 0.94, 0.635);
const vec3 GRASS = vec3(0.90, 0.94, 0.90);                     // (how the land's colours are let down before they are laid, and the clouds')
const vec3 SHADE = vec3(0.141, 0.373, 0.525);

vec4 land(vec2 p) {
	return textureLod(ground, (p - ground_rect.xy) / ground_rect.zw, 0.0);
}

vec3 aired(vec3 c) {
	c += (c - dot(c, vec3(0.3, 0.55, 0.15))) * 0.35;
	return clamp((c - 0.72) * vec3(1.16, 1.14, 1.10) + vec3(0.655, 0.700, 0.745), 0.0, 1.0);
}

float rand(float a) {
	return fract(sin(a * 91.345 + 3.71) * 4758.5453);
}

// How hard it's blowing somewhere just now, 0..1: long soft bands running with the wind.
float gust_at(vec2 p) {
	float v = -p.x * wind.y + p.y * wind.x;
	float u = dot(p, wind) + 18.0 * sin(v / 46.0);
	return smoothstep(0.50, 0.80, textureLod(gusts, vec2(fract(u / 2176.0 - TIME * 95.0 / 2176.0), v / 3968.0), 0.0).r);
}

// Which way a blade lies there, in radians.
float grass_way(vec2 p) {
	return -0.3693 + (textureLod(way, p / 512.0, 0.0).r - 0.5) * 1.5;
}

// Whether somebody's shadow is on it: they lie up and to the right of everyone, half as long again as they're tall.
float shaded(vec2 p) {
	float s = 0.0;
	for (int i = 0; i < folk_n; i++) {
		vec4 f = folk[i];
		vec2 d = p - f.xy;
		vec2 to = vec2(1.42, -1.05) * f.z;
		float t = clamp(dot(d, to) / dot(to, to), 0.0, 1.0);
		float r = f.w * mix(0.55, 1.0, smoothstep(0.0, 0.5, t));
		s = max(s, 1.0 - smoothstep(r - 1.5, r + 1.5, length(d - to * t)));
	}
	return s;
}
