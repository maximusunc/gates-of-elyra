shader_type canvas_item;
render_mode unshaded, blend_mul;
// The DARK of an engraved world (the Ruin): not a grey laid over the picture but more LINES. MistVeil ("medium": "etch")
// measures how much light falls on each part of the view (assets/scratch_dark.gdshader, its small off-screen render); here
// that is cut over the view at full detail: one set of lines where it is dim, a second across it where it is dark, a third
// where hardly anything shows. A flame wipes them away to bare paper and leaves its colour in it. The lines are pinned to
// the world, so they swell and thin as a light passes and never slide. Presentation only.

uniform vec4 rect = vec4(0.0, 0.0, 640.0, 360.0);      // where this quad lies, world px
uniform sampler2D light : filter_linear;
uniform vec3 ink = vec3(0.135, 0.095, 0.080);
uniform float gap = 1.9;                               // px between lines
uniform float amount = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - i);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

float cut(vec2 q, vec2 n, float wob, float w) {
	float u = dot(q, n) / gap + wob;
	float f = abs(fract(u) - 0.5) * 2.0;
	float soft = max(0.10, fwidth(u) * 1.1);
	return (1.0 - smoothstep(w - soft, w + soft, f)) * smoothstep(0.0, 0.10, w);
}

void fragment() {
	vec2 q = rect.xy + UV * rect.zw;
	vec3 l = texture(light, UV).rgb;
	float dark = (1.0 - max(l.r, max(l.g, l.b))) * amount;
	float hand = vn(q / 15.0);
	float bite = 0.86 + 0.28 * vn(q / 3.4 + 7.0);
	float c = cut(q, vec2(0.342, 0.940), hand, smoothstep(0.04, 1.0, dark) * 0.66 * bite);
	c = max(c, cut(q, vec2(-0.766, 0.643), hand * 0.8 + 3.0, smoothstep(0.44, 1.05, dark) * 0.72 * bite));
	c = max(c, cut(q, vec2(0.940, 0.342), hand * 0.7 + 5.0, smoothstep(0.68, 1.1, dark) * 0.80 * bite));
	vec3 warm = l / max(max(l.r, max(l.g, l.b)), 0.001);
	COLOR = vec4(mix(mix(warm, vec3(0.90, 0.88, 0.86), dark * 0.6), ink, c), 1.0);
}
