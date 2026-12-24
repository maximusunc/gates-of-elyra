// The light in the garden (AntGarden), shared by everything in it. There are no engine lights: a phone draws a scene again for every light
// with shadows. The sun never moves, so what it can see is drawn ONCE, as depths (sun_map); you and your companion move, so a small
// second picture of just the two of you is drawn each frame (body_map). Everything asks both whether the sun reaches it.
uniform sampler2D sun_map : filter_nearest, repeat_disable;
uniform sampler2D body_map : filter_nearest, repeat_disable;
uniform mat4 sun_from;             // a place in the world -> where it is in that picture, and how far from the sun
uniform mat4 body_from;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float sun_on = 1.0;        // 0 until the picture is drawn
uniform vec4 gloom = vec4(0.0);    // the watering can going over: where its shade is (x, z), how wide, how dark
uniform vec4 between = vec4(1e5);  // from the eye (x, z) to you (x, z): nothing stands in the way of that

const vec3 SUN = vec3(1.70, 1.40, 0.86);
const vec3 SKY = vec3(0.36, 0.50, 0.70);
const vec3 EARTH = vec3(0.18, 0.27, 0.17);
const vec3 HAZE = vec3(0.24, 0.56, 0.60);

bool for_the_sun(uint layers) { return (layers & 6u) != 0u; }

// 1, but 0 for something standing at `foot` right between the eye and you.
float out_of_the_way(vec2 foot, float wide) {
	vec2 ab = between.zw - between.xy;
	float t = clamp(dot(foot - between.xy, ab) / max(dot(ab, ab), 0.01), 0.0, 1.0);
	return smoothstep(wide * 0.55, wide, distance(foot, between.xy + ab * t * 0.86));
}

// Depth, in two channels of 64 steps, kept out of the darks.
vec3 as_depth(float d) {
	float k = clamp(d, 0.0, 0.9999) * 64.0;
	vec2 s = 0.3 + 0.7 * (vec2(floor(k), floor(fract(k) * 64.0)) + 0.5) / 64.0;
	return vec3(s, 1.0);
}

float depth_of(vec2 s) {
	vec2 k = floor((s - 0.3) / 0.7 * 64.0);
	return (k.x + (k.y + 0.5) / 64.0) / 64.0;
}

float seen(sampler2D map, vec3 at, float wide) {
	if (any(lessThan(at.xy, vec2(0.002))) || any(greaterThan(at.xy, vec2(0.998)))) {
		return 1.0;
	}
	vec2 p = at.xy * wide - 0.5;
	vec2 i = floor(p);
	vec2 f = p - i;
	vec4 c = vec4(depth_of(texelFetch(map, ivec2(i), 0).rg), depth_of(texelFetch(map, ivec2(i) + ivec2(1, 0), 0).rg),
			depth_of(texelFetch(map, ivec2(i) + ivec2(0, 1), 0).rg), depth_of(texelFetch(map, ivec2(i) + ivec2(1, 1), 0).rg));
	vec4 s = step(vec4(at.z), c);
	vec2 rim = min(at.xy, 1.0 - at.xy);
	return mix(1.0, mix(mix(s.x, s.y, f.x), mix(s.z, s.w, f.x), f.y), smoothstep(0.0, 0.06, min(rim.x, rim.y)));
}

float sunlit(vec3 wp, float bias) {
	vec3 a = (sun_from * vec4(wp, 1.0)).xyz;
	a.z -= bias;
	vec3 b = (body_from * vec4(wp, 1.0)).xyz;
	b.z -= bias * 0.6;
	float shade = 1.0 - gloom.w * smoothstep(1.0, 0.55, distance(wp.xz, gloom.xy) / max(gloom.z, 0.01));
	return shade * mix(1.0, seen(sun_map, a, float(textureSize(sun_map, 0).x)) * seen(body_map, b, float(textureSize(body_map, 0).x)), sun_on);
}

// `through`: how much light a thing lets through from behind; `open_`: how open to the sky the place is.
vec3 in_light(vec3 colour, vec3 through, vec3 n, float sun, float open_) {
	float front = max(dot(n, to_sun), 0.0);
	float behind = max(-dot(n, to_sun), 0.0);
	vec3 round_ = mix(EARTH, SKY, n.y * 0.5 + 0.5) * open_;
	return colour * (round_ + SUN * sun * (front * 0.92 + 0.08)) + through * SUN * sun * (behind + 0.10);
}

uniform float seen_from_afar = 0.0;  // great things loom through the haze

vec3 far_off(vec3 colour, vec3 from, vec3 at) {
	float away = distance(from, at);
	float warm = pow(max(dot((at - from) / max(away, 0.01), to_sun), 0.0), 3.0);
	colour = colour * 1.12 / (1.0 + max(colour - 0.55, 0.0) * 0.55);       // (bright things ease off rather than burn out)
	colour = pow(max(colour, 0.0), vec3(0.74));          // (this renderer shows what it is given: the eye wants the shade lifted)
	return mix(HAZE + vec3(0.42, 0.32, 0.08) * warm, colour, exp(-max(away - 4.0, 0.0) * mix(0.066, 0.026, seen_from_afar)));
}
