shader_type canvas_item;
// People and their companions in the glowing Nocthollow: themselves, in the light of whatever grows round them. It wraps round them from the side it comes
// from, the sky cools their tops a little and the moss they stand on lights them from under. A person's sheet is in two halves (PlayerStudio's "aglow"): their
// plain colours, and which way each bit of them faces and what it's made of: hair has fine strands and cloth fine threads running down it, and once they've been still
// a while those shine in their own colours, as everything that lives here does. An animal's has only the first, so how round it is comes from how near its edge it is.
// Anything else their node draws goes on as it is (only a sheet is this tall).
#include "res://assets/glow_light.gdshaderinc"

uniform bool person = false;
varying vec3 from_left;
varying vec3 from_right;
varying vec3 from_back;
varying vec3 from_front;
varying float high;
varying float still;
varying vec2 on;                // where on them this is, px from their feet, whichever way they face
varying vec4 tint;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	high = at.y - (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
	still = still_at(at);
	on = VERTEX;
	float lev = mix(0.30, 1.0, still) * 1.5;
	from_left = around(at + vec2(-36.0, -4.0)) * lev;
	from_right = around(at + vec2(36.0, -4.0)) * lev;
	from_back = around(at + vec2(0.0, -40.0)) * lev;
	from_front = around(at + vec2(0.0, 26.0)) * lev;
	tint = COLOR;
}

// Fine threads of light running down cloth, wandering as they go, each brighter in places: 1 on one, falling away beside it.
float threads(vec2 p, float often, float turn) {
	float x = p.x * often + turn + 0.7 * sin(p.y * 0.30 + p.x * 0.30 + turn * 3.0) + 0.35 * sin(p.y * 0.83 + turn);
	float k = floor(x);
	float d = abs(fract(x) - 0.5) * 2.0;
	return exp(-d * d * 7.0) * (0.30 + 0.70 * pow(0.5 + 0.5 * sin(p.y * 0.42 + k * 2.4 + turn), 2.0));
}

// A person's sheet at one spot: their colour, by how much of each texel they cover, and (e) which way they face and what they're made of.
vec4 dressed_at(sampler2D sheet, vec2 uv, out vec3 e) {
	ivec2 size = textureSize(sheet, 0);
	ivec2 down = ivec2(0, size.y / 2);
	vec2 q = uv * vec2(size) - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	vec4 sum = vec4(0.0);
	vec3 n = vec3(0.0);
	for (int k = 0; k < 4; k++) {
		ivec2 o = ivec2(k % 2, k / 2);
		ivec2 t = clamp(i + o, ivec2(0), down + ivec2(size.x, 0) - 1);
		vec4 c = texelFetch(sheet, t, 0);
		float w = c.a * mix(1.0 - f.x, f.x, float(o.x)) * mix(1.0 - f.y, f.y, float(o.y));
		sum += vec4(c.rgb, 1.0) * w;
		n += texelFetch(sheet, t + down, 0).rgb * w;
	}
	e = clamp((n / max(sum.a, 0.001) - 0.3) / 0.7, 0.0, 1.0);
	return vec4(sum.rgb / max(sum.a, 0.001), sum.a);
}

void fragment() {
	float tall = float(textureSize(TEXTURE, 0).y);
	vec3 e = vec3(0.0);
	vec4 c = person && tall > 500.0 ? dressed_at(TEXTURE, UV, e) : texture(TEXTURE, UV);
	if (tall > (person ? 500.0 : 110.0) && c.a > 0.01) {
		float turned = dFdx(UV.x) < 0.0 ? -1.0 : 1.0;          // (a left-facing one is the right-facing one, mirrored)
		vec2 n;
		float own = 0.0;
		float grain = 1.0;
		float skin = 0.0;
		if (person) {
			n = e.xy * 2.0 - 1.0;
			vec2 p = vec2(on.x * turned, on.y) + n * vec2(1.6, -1.2);
			float hair = 1.0 - smoothstep(0.10, 0.30, abs(e.z - 0.5));
			float cloth = smoothstep(0.80, 0.95, e.z);
			float a = atan(p.x, p.y + 44.0);                  // (hair falls away from the crown)
			float strand = 0.5 + 0.28 * sin(a * 84.0 + 1.6 * sin(p.y * 0.5 + a * 9.0)) + 0.22 * sin(a * 47.0 + 2.0 * sin(p.y * 0.31));
			float thread = max(threads(p, 1.02, 0.3), 0.6 * threads(p, 0.71, 2.1));
			float turn = dot(n, n);                          // (brightest where it turns away from us, as in a leaf)
			float drift = 0.5 + 0.5 * sin(p.x * 0.33 + p.y * 0.21 + 1.0);
			own = hair * (0.05 + strand * strand * 0.22 + (0.35 + 0.65 * strand) * 1.05 * turn) + cloth * (0.10 + thread * (0.14 + 0.20 * drift) + 1.35 * turn);
			skin = (1.0 - hair) * (1.0 - cloth);
			grain = 1.0 + hair * (strand - 0.5) * 0.26 + cloth * (thread - 0.3) * 0.18;
			grain *= mix(1.0, 0.42, cloth * smoothstep(5.5, 0.0, abs(high - 19.5)));           // (dark under the chin)
		} else {
			vec2 px = TEXTURE_PIXEL_SIZE;
			n = vec2(0.0);
			for (float i = 1.0; i < 5.0; i++) {
				n.x += texture(TEXTURE, UV - vec2(px.x * i * 1.6, 0.0)).a - texture(TEXTURE, UV + vec2(px.x * i * 1.6, 0.0)).a;
				n.y += texture(TEXTURE, UV + vec2(0.0, px.y * i * 1.6)).a - texture(TEXTURE, UV - vec2(0.0, px.y * i * 1.6)).a;
			}
			n *= 0.24;
			float fur = 0.5 + 0.5 * sin(on.x * turned * 0.9 + on.y * 2.6 + 1.5 * sin(on.x * turned * 0.35 + on.y * 0.8));
			own = (0.35 + 0.65 * fur) * (0.03 + 0.42 * dot(n, n) + 0.34 * smoothstep(0.55, 0.85, min(c.g, c.b)));      // (its edges, and what's white on it)
			grain = 0.93 + 0.14 * fur;
		}
		n.x *= turned;
		n *= min(1.0, 0.98 / max(length(n), 0.001));
		float nz = sqrt(1.0 - dot(n, n));
		vec3 mine = pow(c.rgb, vec3(2.2));
		mine = mix(vec3(dot(mine, vec3(0.3, 0.6, 0.1))), mine, 0.88);
		float low = clamp(1.0 - high / 34.0, 0.0, 1.0);
		vec3 hue = mine / max(max(mine.r, mine.g), max(mine.b, 0.04));
		hue *= hue * 0.8 + 0.2;
		mine *= grain;
		vec3 light = falls_on(n, from_left, from_right, from_back, from_front, 1.0) * 1.5;
		light += mix(vec3(0.115, 0.155, 0.27), vec3(0.20, 0.23, 0.33), still) * (0.16 + 0.84 * nz * nz) * mix(1.0, 0.55, low) * mix(1.0, mix(0.32, 0.80, skin), still);          // (enough to always see them by)
		light += vec3(0.10, 0.13, 0.26) * max(n.y, 0.0);
		light += vec3(0.03, 0.34, 0.46) * (max(-n.y, 0.0) * 1.3 + 0.25) * low;
		float edge = pow(1.0 - nz, 2.5);          // light caught along the edge that's turned to it
		vec3 rim = (from_left * max(-n.x, 0.0) + from_right * max(n.x, 0.0) + from_back * max(n.y, 0.0) + vec3(0.05, 0.10, 0.18)) * edge;
		c.rgb = shown(mine * light + rim * (mine * 0.8 + 0.12) + ((hue * 0.92 + 0.05) * own + mine * skin * vec3(0.42, 0.31, 0.25) * (0.7 + 1.3 * dot(n, n))) * (0.10 + 1.05 * still));
	}
	COLOR = c * tint;
}
