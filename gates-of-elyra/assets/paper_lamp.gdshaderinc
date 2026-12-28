// LANTERNFOLD'S ONE LIGHT, for everything that is lit by it (scripts/presentation/paper_ground.gd hands these round).
// What reaches a place is: how the light goes with distance (`ramp`, top row), what stands in its way (`vis`, or a thing's own tile),
// and what is cut in the lantern's drum (`drum`), whose birds, leaves and moons turn slowly round it and grow as they go. What is left
// where none of it comes is the ramp's bottom row.

uniform sampler2D vis : filter_linear, repeat_disable;
uniform sampler2D ramp : filter_linear, repeat_disable;
uniform sampler2D drum : filter_linear, repeat_enable;
uniform vec4 map_rect;               // vis covers this: x, y, width, height, world px
uniform vec2 lantern = vec2(0.0, -810.0);
uniform float white = 0.0;           // how far everything's paper is plain white (then a leaf's shadow has no colour either)
uniform float drum_k = 1.0;          // how strongly its cut-outs show (0: plain light)
const float LIGHT_MAX = 1.6;
const float REACH = 3200.0;
const float SLANT = 1.25;            // the ground is seen at a slant
const float ROUND = 5.0;             // times the drum's picture goes round it
const float TURN = 0.0042;           // turns a second, very slow

vec3 seen_from_lamp(vec2 p) {        // which way p is from the lantern (xy), and how far (z)
	vec2 v = (p - lantern) * vec2(1.0, SLANT);
	float d = max(length(v), 1.0);
	return vec3(v / d, d);
}

vec3 plain(vec3 v) {
	return mix(v, vec3(dot(v, vec3(0.4, 0.35, 0.25))), white);
}

vec3 reaches(vec2 p) {
	return plain(textureLod(vis, (p - map_rect.xy) / map_rect.zw, 0.0).rgb);
}

vec3 in_the_dark(float d) {
	return textureLod(ramp, vec2(d / REACH, 0.75), 0.0).rgb * LIGHT_MAX;
}

// The light itself at p, before anything gets in its way.
vec3 lamp(vec2 p, float d) {
	vec3 l = textureLod(ramp, vec2(d / REACH, 0.25), 0.0).rgb * LIGHT_MAX;
	vec2 v = p - lantern;
	float turn = atan(v.x, -v.y * SLANT) / 6.2831853 + TIME * TURN;
	float cut = textureLod(drum, vec2(turn, -log(d / 100.0) / 6.2831853) * ROUND, 0.0).r;
	cut = smoothstep(0.30, 0.70, cut);
	float k = drum_k * smoothstep(90.0, 230.0, d);
	return l * (1.0 + k * mix(-0.24, 0.20, cut)) + l * k * cut * vec3(0.05, 0.04, 0.0);
}
