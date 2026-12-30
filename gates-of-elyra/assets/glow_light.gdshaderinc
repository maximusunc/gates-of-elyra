// The light of the glowing Nocthollow, the same for its ground, its plants and whoever walks there (GlowGround hands it out). Everything there shines by
// itself, slowly, like breath; it goes dark round whoever is walking (scripts/world/glow_calm.gd is its twin).

const int WHO = 12;
const float DIM = 0.025;         // while somebody walks here
const float FULL = 1.18;        // once they've long been still
const float FLAT = 0.72;
uniform int count = 0;
uniform vec4 dials[WHO];        // where, how still they are 0..1, -1 for an animal (who brings no darkness)
uniform vec4 trail[WHO];        // where they were a moment ago, and a little before that
uniform vec4 about = vec4(0.0); // what part of the world their feet are in
uniform sampler2D glow_map : filter_linear, repeat_disable;     // how much light there is round here, in what colour (half of it)
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);

// How bright it is there, 0 (dark: somebody's walking by) .. 1.
float still_at(vec2 at) {
	float lit = 1.0;
	float calm = 0.0;
	for (int i = 0; i < count; i++) {
		if (dials[i].w < 0.0) {
			continue;
		}
		vec2 d = at - dials[i].xy;
		d.y /= FLAT;
		float r2 = dot(d, d);
		float stir = 1.0 - smoothstep(0.0, 1.0, dials[i].z);
		lit *= 1.0 - smoothstep(0.0, 0.15, stir) * (1.0 - smoothstep(105.0 * stir, 230.0 * stir + 0.01, sqrt(r2)));
		calm = max(calm, (1.0 - stir) * exp(-r2 / 57800.0));
	}
	return lit * mix(0.45, 1.0, calm);
}

// How near a place is to where somebody is and has just been: 1 at their feet, fading along the way they came.
float along(vec2 at, vec2 now, vec2 was, float r) {
	vec2 a = at - now;
	vec2 b = was - now;
	a.y /= FLAT;
	b.y /= FLAT;
	float t = clamp(dot(a, b) / max(dot(b, b), 0.01), 0.0, 1.0);
	vec2 d = a - b * t;
	return exp(-dot(d, d) / (r * r)) * (1.0 - 0.8 * t);
}

// How far shut a plant there is: people walking up to it shut it (animals too, from nearer), and it opens once they've passed or are still. own: its own mind.
float fold_at(vec2 at, float own) {
	float most = 0.0;
	for (int i = 0; i < count; i++) {
		float close = along(at, dials[i].xy, trail[i].zw, dials[i].w < 0.0 ? 26.0 : 60.0);
		float trust = smoothstep(0.10 + 0.3 * own, 0.45 + 0.3 * own, dials[i].z);
		most = max(most, smoothstep(0.30 + 0.25 * own, 0.52 + 0.25 * own, close) * (1.0 - trust));
	}
	return most;
}

float mind(vec2 at) {
	return fract(sin(dot(floor(at), vec2(12.99, 78.23))) * 437.58);
}

bool by_somebody(vec2 at, float r) {
	return at.x > about.x - r && at.y > about.y - r && at.x < about.z + r && at.y < about.w + r;
}

float breath(vec2 at, float t) {
	return 0.80 + 0.20 * sin(t * 0.80 + at.x * 0.012 + at.y * 0.017) + 0.10 * sin(t * 1.27 - at.x * 0.021 + at.y * 0.008);
}

vec3 around(vec2 at) {
	return textureLod(glow_map, (at - map_rect.xy) / map_rect.zw, 0.0).rgb * 2.0;
}

// Light to what the screen shows. Faint light keeps its colour, bright light goes to white slowly.
vec3 shown(vec3 light) {
	return pow(1.0 - exp(-1.7 * max(light - 0.003, vec3(0.0))), vec3(1.0 / 2.2));
}

// ...and how much brighter a haze of it makes what's behind it.
vec3 haze(vec3 light) {
	return shown(light + 0.03) - shown(vec3(0.03));
}

// What a bit of something looks like by its neighbours' light: which way it faces (right, up, 0 0 straight at us), and the light that reaches it from the
// left, the right, behind and in front (vertex: around() a step each way), under a little moonlight.
vec3 falls_on(vec2 n, vec3 left, vec3 right, vec3 back, vec3 front, float moon) {
	float nz = sqrt(max(1.0 - dot(n, n), 0.0));
	vec4 w = clamp(vec4(-n.x, n.x, n.y * 0.9 - nz * 0.15, nz * 0.75 - n.y * 0.55) * 0.68 + 0.32, 0.0, 1.0);
	w *= w;
	return left * w.x + right * w.y + back * w.z + front * w.w + vec3(0.020, 0.034, 0.080) * moon * (0.30 + 1.1 * max(n.y * 0.75 + nz * 0.35, 0.0));
}
