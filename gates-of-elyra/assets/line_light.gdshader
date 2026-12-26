shader_type canvas_item;
render_mode unshaded;
// The Bazaar's lane, lit: a picture of flat colours and ink lines, and beside it how much sun (red) and lamplight (green) falls
// on each part of it and what shines by itself (blue; a quarter: it's the ground, whose shade is paler). Both lights fall in
// flat steps with a cut edge, as in a printed comic. `evening` goes from 0 to 1 and the one turns into the other.
// Baked by tools/bazaar_lane/ (its ink.py has the same sums, for looking at).

uniform sampler2D light : filter_linear, repeat_disable;
uniform float evening = 0.0;
uniform vec3 gold = vec3(1.0);

float cut(float v, float a, float b) {
	return clamp((v - a) / (b - a), 0.0, 1.0);
}

void fragment() {
	vec4 px = texture(TEXTURE, UV);
	vec3 l = texture(light, UV).rgb;
	vec3 c = px.rgb;
	float sun = max(cut(l.r, 0.42, 0.58), 0.38 * cut(l.b, 0.12, 0.20));
	float lamp = l.g * l.g * 0.8;
	vec3 day = mix(c * vec3(0.66, 0.60, 0.80) + vec3(0.02, 0.0, 0.05), c, sun);
	vec3 eve = mix(c * vec3(0.36, 0.38, 0.66) + vec3(0.02, 0.02, 0.09), c * vec3(0.78, 0.62, 0.66) + vec3(0.03, 0.01, 0.03), cut(lamp, 0.05, 0.09));
	eve = mix(eve, c * vec3(1.06, 0.95, 0.78), cut(lamp, 0.30, 0.38));
	COLOR = vec4(mix(mix(day, eve, evening) * gold, c, cut(l.b, 0.5, 0.7)), px.a);
}
