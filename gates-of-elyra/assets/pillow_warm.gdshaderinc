// The warm light in the pillow wood (Dozewood): the paper lamps, worked out once into a small map (PillowGround), and the fire, which
// moves. Everything is painted by moonlight already (tools/softwood/); this is what's added on top, on whichever side faces it.

uniform sampler2D lamps : filter_linear, repeat_disable;      // b: half of how much, rg: the way to it (0.5: straight up) times that
uniform sampler2D map : filter_linear, repeat_disable;        // r: how much moon gets here, g: greener or bluer cloth, b: how much of the fire gets here
uniform vec4 map_rect;                                        // x, y, width, height, world px
uniform vec2 fire = vec2(0.0);
uniform float blaze = 1.0;                                    // how high it burns just now
const vec3 LAMP = vec3(1.0, 0.70, 0.36);
const vec3 FLAME = vec3(1.0, 0.56, 0.24);
const float FLAT = 0.682;                                     // the ground is seen at a slant
const vec2 LEAN = vec2(0.682, 0.731);

// A direction over the ground (x right, y down the screen, z up) as the eye sees it: x right, y up, z toward us.
vec3 seen(vec3 g) { return vec3(g.x, -g.y * LEAN.x + g.z * LEAN.y, g.y * LEAN.y + g.z * LEAN.x); }

// p: where on the ground; up: how high over it, px; n: which way it faces, as the eye sees it; soft: how far light creeps round it.
vec3 warmth(vec2 p, float up, vec3 n, float soft) {
	vec2 here = (p - map_rect.xy) / map_rect.zw;
	vec3 m = texture(lamps, here).rgb;
	vec2 to = m.rg / max(m.b, 0.002) * 2.0 - 1.0;
	vec3 l = seen(normalize(vec3(to, 0.55 + 0.9 * (1.0 - length(to)))));
	vec3 got = LAMP * min(1.0, m.b * 2.0) * max(0.0, (dot(n, l) + soft) / (1.0 + soft));
	vec3 d = vec3((fire - p) / vec2(1.0, FLAT), 20.0 - up);
	float far = dot(d, d);
	got += FLAME * texture(map, here).b * blaze * max(0.0, (dot(n, seen(d / sqrt(far + 1.0))) + soft) / (1.0 + soft)) * 2.6 / (1.0 + far / 2600.0);
	return got;
}

// How a cloth of this colour looks with that much warm light on it as well.
vec3 lit(vec3 c, vec3 w) {
	vec3 o = c * (0.90 + 1.55 * w) + w * 0.035;
	return o / (1.0 + max(vec3(0.0), o - 0.72) * 0.55);
}
