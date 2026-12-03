shader_type canvas_item;
// DRIFTHALLOW's clear-ice days (docs/worlds/drifthallow.md): the wind has swept Glasswater clean, and the ice is
// black and clear enough to see into. One quad over the lake; the ice is the union of up to three circles (the
// lake's ponds, in this quad's local px). Inside: a dark see-through wash, frozen bubbles hanging in it (hashed per
// cell, so they never move), a few pale stress lines, and slow fish shapes gliding under it. Their paths are a pure
// function of `time` (the shared clock's seconds), so everyone sees the same fish.

uniform vec4 c0 = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 c1 = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 c2 = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec2 lake_center = vec2(0.0);
uniform vec3 ice_color : source_color = vec3(0.05, 0.10, 0.22);
uniform float alpha = 0.66;
uniform float level = 1.0;
uniform float time = 0.0;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float inside(vec2 p, vec4 c) {
	if (c.z <= 0.0) return 0.0;
	return 1.0 - smoothstep(c.z - 10.0, c.z - 4.0, distance(p, c.xy));
}

void fragment() {
	vec2 p = floor(local);   // pixel-snapped, like the rest of the world
	float m = max(inside(p, c0), max(inside(p, c1), inside(p, c2)));
	if (m <= 0.0) discard;
	vec3 col = ice_color;
	float a = alpha;
	// depth: darker toward the middle of the lake
	float far = clamp(distance(p, lake_center) / 260.0, 0.0, 1.0);
	col = mix(col * 0.75, col * 1.25, far);
	// frozen bubbles, in loose columns
	vec2 cell = floor(p / 11.0);
	float h = hash(cell);
	if (h > 0.87) {
		vec2 at = cell * 11.0 + vec2(2.0 + h * 7.0, 2.0 + fract(h * 37.0) * 7.0);
		float r = 0.8 + fract(h * 91.0) * 1.6;
		float d = distance(p, at);
		if (d < r) {
			col = mix(col, vec3(0.80, 0.90, 1.0), 0.65);
			a = max(a, 0.85);
		} else if (d < r + 1.0) {
			col = mix(col, vec3(0.55, 0.70, 0.90), 0.35);
		}
	}
	// pale stress lines in the ice
	float s = abs(sin(p.x * 0.031 + p.y * 0.017 + sin(p.y * 0.05) * 1.7));
	if (s < 0.012) col = mix(col, vec3(0.70, 0.82, 0.96), 0.45);
	// fish, slow, under the ice
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float sp = 0.035 + fi * 0.011;
		float ang = time * sp * (mod(fi, 2.0) < 1.0 ? 1.0 : -1.0) + fi * 1.9;
		vec2 rad = vec2(150.0 - fi * 22.0, 80.0 - fi * 9.0);
		vec2 f = lake_center + vec2(cos(ang) * rad.x, sin(ang) * rad.y) + vec2(sin(time * 0.3 + fi) * 6.0, 0.0);
		vec2 dir = normalize(vec2(-sin(ang) * rad.x, cos(ang) * rad.y) * (mod(fi, 2.0) < 1.0 ? 1.0 : -1.0));
		vec2 q = p - f;
		vec2 lq = vec2(dot(q, dir), dot(q, vec2(-dir.y, dir.x)));
		float wig = sin(time * 3.0 + fi + lq.x * 0.4) * (lq.x < 0.0 ? -lq.x * 0.12 : 0.0);
		float body = (lq.x / 7.0) * (lq.x / 7.0) + ((lq.y - wig) / 2.4) * ((lq.y - wig) / 2.4);
		float tail = (lq.x < -6.0 && lq.x > -10.0 && abs(lq.y - wig) < (-6.0 - lq.x) * 0.9) ? 1.0 : 0.0;
		if (body < 1.0 || tail > 0.0) {
			col = mix(col, vec3(0.30, 0.40, 0.46), 0.7);
			a = max(a, alpha + 0.12);
		}
	}
	COLOR = vec4(col, a * m * level);
}
