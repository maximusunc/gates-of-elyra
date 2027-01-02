shader_type canvas_item;
render_mode unshaded;
// The Riverbank's river: ropes of blue clay lying side by side and going by, a picture at a time (ClayGround). Everything is worked out from where we are: which
// rope this is and how far from its middle (after undoing how they bend round the rocks, which the map `bends` has ready), how much of it has gone past, and so
// which bit of which of nine photographed ropes to show.

uniform sampler2D ropes : filter_linear_mipmap, repeat_enable;       // nine of them, 256 px long, 10 px apart, 4 texels a px
uniform sampler2D bends : filter_linear, repeat_disable;
uniform vec4 rect;
uniform float time = 0.0;                 // in steps: a new picture 6 times a second
varying vec2 at;

const float PITCH = 6.05;                 // from one rope to the next, about
const vec3 DEEP = vec3(0.07, 0.32, 0.62);

float pick(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float edge_of(float i) {
	return PITCH * i + 2.4 * (pick(vec2(i, 1.0)) - 0.5);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec4 m = textureLod(bends, (at - rect.xy) / rect.zw, 0.0);
	float b = at.y + m.r;
	b += 1.3 * sin(at.x * 0.045 + time * 2.2 + b * 0.07);
	float fine = length(vec2(dFdx(at.x), dFdy(at.x)));                // px to a dot
	float i = floor(b / PITCH);
	i += b < edge_of(i) ? -1.0 : b > edge_of(i + 1.0) ? 1.0 : 0.0;
	float lo = edge_of(i);
	float hi = edge_of(i + 1.0);
	float mid = (lo + hi) * 0.5;
	float half_ = (hi - lo) * 0.5;

	float s = at.x + time * (26.0 + 12.0 * clamp((mid - 34.0) / 60.0, 0.0, 1.0) + 4.0 * pick(vec2(i, 2.0)));
	float len = mix(130.0, 240.0, pick(vec2(i, 3.0)));
	float n = floor(s / len);
	float along = s - n * len;
	float who = pick(vec2(n, i + 40.0));
	float kind = who < 0.08 ? 8.0 : who < 0.17 ? 7.0 : floor((who - 0.17) / 0.83 * 6.999);
	float end = min(along, len - along);
	float thick = min(1.0, sqrt(0.22 + end / 24.0)) * (1.0 + 0.07 * sin(along * 0.21 + mid) + 0.04 * sin(along * 0.5)) * (kind == 7.0 ? 0.78 : 1.07);
	float over = (b - mid) / (half_ * thick);
	float soft = fine / half_;
	float there = smoothstep(0.0, fine * 1.4, min(b - lo, hi - b)) * smoothstep(1.0 + soft, 1.0 - soft, abs(over)) * smoothstep(0.1, 0.1 + fine + 0.5, end) * smoothstep(0.2, 0.2 + fine * 1.5, m.b);

	vec2 uv = vec2(along / 256.0 + floor(pick(vec2(n, i)) * 12.0) / 12.0, (kind + 0.5 + clamp(over, -1.0, 1.0) * (kind == 8.0 ? 0.385 : 0.345)) / 9.0);
	// between the parted ropes: one thumbed slab of the darkest blue, in their shade
	vec2 flat_ = vec2(at.x / 90.0, (3.5 + (abs(fract(at.y * 0.035) - 0.5) - 0.25) * 1.1) / 9.0);
	vec3 bed = m.b < 0.5 ? textureLod(ropes, flat_, 2.0).rgb * mix(0.92, 0.55, smoothstep(-4.0, 0.5, m.b)) : DEEP * 0.72;
	vec3 c = mix(bed, textureLod(ropes, uv, max(0.0, log2(fine * 4.0))).rgb, there);

	// a crest: a sliver of white laid on
	float crest = (at.x + time * 44.0) / 190.0 + pick(vec2(i, 5.0));
	float q = (fract(crest) - 0.5) * 190.0;
	if (pick(vec2(floor(crest), i + 9.0)) < 0.20 && abs(q) < 20.0) {
		float w = 1.9 * sqrt(cos(q * 0.0785));
		float d = b - mid;
		c = mix(c, c * 0.62, smoothstep(w + 1.4, w - 0.4, abs(d - 0.9)));
		c = mix(c, vec3(0.95, 0.98, 0.98) * (1.0 - 0.22 * smoothstep(-0.2, 1.0, d / w)), smoothstep(w + fine, w - fine, abs(d)));
	}
	c *= mix(vec3(0.42, 0.48, 0.58), vec3(1.0), clamp(m.g, 0.0, 1.0));
	COLOR = vec4(c, 1.0);
}
