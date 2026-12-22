shader_type canvas_item;
render_mode unshaded;
// DRIFTHALLOW's clear ice (docs/worlds/drifthallow.md): on a clear-ice day all of Glasswater, and every day the round
// that's swept for skating. A second, darker block printed over the ice, with the plank's grain in it, wiped lighter
// toward the shore; frozen bubbles are left as small rounds of paper (hashed per cell, so they never move), and slow
// fish pass under it as flat pale shapes. Their paths are a pure function of `time` (the shared clock's seconds), so
// everyone sees the same fish. It reads the ground's own maps (WoodGround.lend_maps), so it ends at the shore you see.

uniform sampler2D sheet : repeat_enable, filter_linear;
uniform sampler2D pools : filter_linear;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float tile = 512.0;
uniform vec2 origin = vec2(0.0);
uniform vec2 lake_center = vec2(0.0);
uniform vec3 swept = vec3(0.0);          // the skating round: centre and radius (0: the whole lake)
uniform vec3 ice_color = vec3(0.11, 0.20, 0.36);
uniform vec3 paper = vec3(0.958, 0.946, 0.912);
uniform float alpha = 0.92;
uniform float time = 0.0;

varying vec2 world;

void vertex() {
	world = VERTEX + origin;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 p = world;
	float fine = length(vec2(dFdx(p.x), dFdy(p.y))) * 0.6;
	// inside the bank's own shadow (see wood_ground.gdshader)
	float wob = (texture(sheet, p / 190.0).r - 0.5) * 7.0;
	float shore = texture(pools, (p - map_rect.xy) / map_rect.zw).r + wob;
	float shelf = texture(pools, (p - vec2(0.0, 7.0) - map_rect.xy) / map_rect.zw).r + wob;
	float in_from = -max(shore + 1.5, shelf);
	if (swept.z > 0.0) in_from = min(in_from, swept.z - distance(p, swept.xy));
	float m = smoothstep(-fine, fine, in_from);
	if (m <= 0.0) discard;

	float grain = texture(sheet, p / tile).g;
	float far = clamp(distance(p, lake_center) / (swept.z > 0.0 ? swept.z : 260.0), 0.0, 1.0);
	vec3 col = ice_color * mix(0.72, 1.35, far * far) * (0.86 + 0.34 * grain);
	float a = alpha * mix(1.0, 0.72, smoothstep(26.0, 2.0, in_from)) * (0.90 + 0.16 * grain);

	// fish, slow, under the ice
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float way = mod(fi, 2.0) < 1.0 ? 1.0 : -1.0;
		float ang = time * (0.035 + fi * 0.011) * way + fi * 1.9;
		vec2 rad = vec2(150.0 - fi * 22.0, 80.0 - fi * 9.0);
		vec2 f = lake_center + vec2(cos(ang) * rad.x, sin(ang) * rad.y) + vec2(sin(time * 0.3 + fi) * 6.0, 0.0);
		vec2 q = p - f;
		if (dot(q, q) > 220.0) continue;
		vec2 dir = normalize(vec2(-sin(ang) * rad.x, cos(ang) * rad.y) * way);
		vec2 lq = vec2(dot(q, dir), dot(q, vec2(-dir.y, dir.x)));
		lq.y -= sin(time * 3.0 + fi + lq.x * 0.4) * max(-lq.x, 0.0) * 0.12;
		float body = 1.0 - length(vec2(lq.x / 7.4, lq.y / 2.6));                              // over 0 inside
		float tail = min(min(-5.2 - lq.x, lq.x + 11.0), (-5.0 - lq.x) * 0.85 - abs(lq.y));
		float in_fish = max(smoothstep(-0.10, 0.06, body), smoothstep(-0.3, 0.3, tail));
		vec3 scale = mix(vec3(0.60, 0.74, 0.84), vec3(0.34, 0.50, 0.66), smoothstep(-0.2, 0.2, lq.y - 0.4));
		scale = mix(scale, ice_color * 0.5, 1.0 - smoothstep(0.45, 0.75, distance(lq, vec2(4.4, -0.5))));       // an eye
		col = mix(col, scale, in_fish);
		a = max(a, in_fish * 0.95);
	}

	// frozen bubbles, hanging in it
	vec2 cell = floor(p / 13.0);
	float h = hash(cell);
	if (h > 0.84) {
		vec2 at = cell * 13.0 + vec2(3.5 + fract(h * 53.0) * 6.0, 3.5 + fract(h * 37.0) * 6.0);
		float r = 0.7 + fract(h * 91.0) * 2.0;
		float d = distance(p, at);
		float ring = smoothstep(fine, -fine, abs(d - r) - 0.28);
		float glint = smoothstep(fine, -fine, distance(p, at - r * vec2(0.34, 0.38)) - r * 0.30);
		float in_it = max(ring * 0.75, glint);
		col = mix(col, paper, in_it);
		a = max(a, in_it * 0.9);
	}
	COLOR = vec4(col, a * m);
}
