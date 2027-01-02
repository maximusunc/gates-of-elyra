// Reads the sheets that say what each dot of somebody is made of and which way it faces, for the worlds that light people themselves (glow_actor, clay_actor).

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
