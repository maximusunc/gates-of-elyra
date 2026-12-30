shader_type canvas_item;
// People and their companions in the glowing Nocthollow: LIT by what grows round them, never shining themselves (the owner's choice, "Lit, not glowing",
// tools/nightlight/styles/two_lit.txt). Their own colours, clean and full, go to deep violet in the shade; the plants' light catches along the edge that's
// turned to it, teal from one side and pink from the other where nothing nearer says otherwise; and their feet are in the moss.
//
// A person's sheet is in two halves (PlayerStudio's "aglow"): above, their plain colours; below, which way each bit of them faces (red right, green up) and what it's
// made of (blue: 0 skin, 0.5 hair, 1 cloth). An animal's says which of its coat's colours each dot takes and which way it faces, and its coat comes along beside it
// (GlowPals). Anything else their node draws goes on as it is.
#include "res://assets/glow_light.gdshaderinc"

uniform bool person = false;
varying vec2 world;
varying vec3 from_left;
varying vec3 from_right;
varying vec3 from_back;
varying float high;             // px over their feet
varying float still;
varying vec2 on;                // where on them this is, px from their feet
varying vec4 tint;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	on = world - at;
	high = -on.y;
	still = still_at(at);
	float lev = mix(0.30, 1.0, still) * 1.5;
	from_left = around(at + vec2(-36.0, -4.0)) * lev;
	from_right = around(at + vec2(36.0, -4.0)) * lev;
	from_back = around(at + vec2(0.0, -40.0)) * lev;
	tint = COLOR;
}

// A person's sheet at one spot: their colour, by how much of each texel they cover, and (e) which way they face and what they're made of.
vec4 person_at(sampler2D sheet, vec2 uv, out vec3 e) {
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

// An animal's: each dot says which two of its coat's eight colours it's between.
vec4 animal_at(sampler2D sheet, sampler2D coat, vec2 uv, out vec3 e) {
	ivec2 size = textureSize(sheet, 0);
	vec2 q = uv * vec2(size) - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	vec4 sum = vec4(0.0);
	vec2 n = vec2(0.0);
	for (int k = 0; k < 4; k++) {
		ivec2 o = ivec2(k % 2, k / 2);
		vec4 c = texelFetch(sheet, clamp(i + o, ivec2(0), size - 1), 0);
		int code = int(c.r * 255.0 + 0.5);
		vec3 own = mix(texelFetch(coat, ivec2(code & 7, 0), 0).rgb, texelFetch(coat, ivec2((code >> 3) & 7, 0), 0).rgb, float(code >> 6) / 3.0);
		float w = c.a * mix(1.0 - f.x, f.x, float(o.x)) * mix(1.0 - f.y, f.y, float(o.y));
		sum += vec4(own, 1.0) * w;
		n += c.gb * w;
	}
	e = vec3(n / max(sum.a, 0.001), 1.0);
	return vec4(sum.rgb / max(sum.a, 0.001), sum.a);
}

void fragment() {
	vec3 e = vec3(0.0);
	bool sheet = person ? textureSize(TEXTURE, 0).y > 500 : textureSize(NORMAL_TEXTURE, 0) == ivec2(8, 1);
	vec4 c = !sheet ? texture(TEXTURE, UV) : person ? person_at(TEXTURE, UV, e) : animal_at(TEXTURE, NORMAL_TEXTURE, UV, e);
	if (sheet && c.a > 0.01) {
		vec2 n = e.xy * 2.0 - 1.0;
		n.x *= dFdx(UV.x) < 0.0 ? -1.0 : 1.0;                 // (a left-facing one is the right-facing one, mirrored)
		n *= min(1.0, 0.98 / max(length(n), 0.001));
		float nz = sqrt(1.0 - dot(n, n));
		float hair = 1.0 - smoothstep(0.10, 0.30, abs(e.z - 0.5));
		float skin = (1.0 - hair) * (1.0 - smoothstep(0.80, 0.95, e.z));
		float a = atan(on.x * 1.0 + n.x * 1.6, on.y - n.y * 1.2 + 44.0);           // (hair falls away from the crown)
		float strand = 0.28 * sin(a * 84.0 + 1.6 * sin(on.y * 0.5 + a * 9.0)) + 0.22 * sin(a * 47.0 + 2.0 * sin(on.y * 0.31));

		vec3 mine = pow(c.rgb, vec3(2.2));
		mine = mix(vec3(dot(mine, vec3(0.3, 0.6, 0.1))), mine, 0.88);
		vec3 rich = max(mix(vec3(dot(mine, vec3(0.3, 0.6, 0.1))), mine, 1.35), vec3(0.0));
		float most = max(rich.r, max(rich.g, rich.b));
		vec3 pure = pow(rich / max(most, 0.04), vec3(1.25)) * mix(person ? 0.42 : 0.10, 1.0, smoothstep(0.0, 0.5, most));
		float up = smoothstep(-0.70, 0.90, dot(vec3(n, nz), normalize(vec3(-0.35, 0.60, 0.60))));      // how much of the night's soft light reaches it
		vec3 violet = pure * vec3(0.24, 0.08, 0.40) + vec3(0.022, 0.008, 0.075);
		vec3 light = mix(violet, pure * 0.78 + 0.008, up * up);
		light = mix(light, mine * mix(vec3(0.34, 0.20, 0.56), vec3(0.98, 0.80, 0.74), up), skin);
		light *= mix(0.44, 0.95, still) * (1.0 + strand * hair * 0.40);

		float edge = smoothstep(0.42, 0.72, 1.0 - nz);
		vec3 rim = (from_left + vec3(0.02, 0.20, 0.24)) * smoothstep(0.15, 0.75, -n.x) + (from_right + vec3(0.22, 0.04, 0.26)) * smoothstep(0.15, 0.75, n.x)
			+ (from_back + vec3(0.06, 0.12, 0.20)) * smoothstep(0.3, 0.9, n.y);
		light += rim * edge * (person ? 0.9 : 0.55);
		light *= mix(1.0, 0.70, clamp(1.0 - high / 7.0, 0.0, 1.0));
		c.rgb = shown(light);
		// the moss's blades stand in front of their feet
		float bx = world.x * 2.3;
		float blade = fract(sin(floor(bx) * 91.7) * 4375.5) * (person ? 1.9 : 1.2) * (1.0 - abs(fract(bx) - 0.5) * 1.2);
		c.a *= smoothstep(blade - 0.5, blade + 0.5, high + (person ? 0.4 : 0.8));
	}
	COLOR = c * tint;
}
