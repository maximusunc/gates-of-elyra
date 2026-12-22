shader_type canvas_item;
render_mode unshaded;
// The floor of the screen-print world (Hollowsong), one quad (PosterGround): sand in three close inks, cut along the level
// lines of a slow height and sprayed below each cut; red earth where the ground is bare; the dry riverbed a pale ribbon with its
// old water-lines cut in it; pools one flat ink with a ring of light. Long shadows lie east of the cliffs, printed over it all.
//   sheet  one seamless tile: R a slow noise, G the dots' order, B a quicker noise
//   map    how far inside a cliff's shadow (R), the riverbed (G), a pool (B): 0.5 + px / 64

uniform sampler2D sheet : repeat_enable, filter_linear;
uniform sampler2D dots : repeat_enable, filter_nearest;
uniform sampler2D map : filter_linear;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 pale = vec3(0.980, 0.845, 0.590);
uniform vec3 sand = vec3(0.965, 0.780, 0.465);
uniform vec3 gold = vec3(0.950, 0.690, 0.375);
uniform vec3 red = vec3(0.895, 0.480, 0.275);
uniform vec3 bed = vec3(0.985, 0.915, 0.760);
uniform vec3 pool = vec3(0.170, 0.385, 0.390);
uniform vec3 pool_lit = vec3(0.420, 0.745, 0.700);
uniform vec3 cream = vec3(0.985, 0.930, 0.800);
uniform vec3 shade = vec3(0.70, 0.46, 0.60);        // printed over: what it leaves of the ink under it

varying vec2 world;

void vertex() {
	world = VERTEX;
}

float cut(float d, float fine) {
	return smoothstep(-fine, fine, d);
}

vec3 tone(float id) {
	float m = mod(id, 4.0);
	return m < 0.5 ? sand : (m < 1.5 ? pale : (m < 2.5 ? sand : gold));
}

void fragment() {
	float fine = max(length(vec2(dFdx(world.x), dFdy(world.y))) * 0.42, 0.05);
	float d = texture(dots, world * 2.0 / 512.0).g;
	vec3 s = texture(sheet, world / vec2(1240.0, 900.0)).rgb;
	vec3 q = texture(sheet, world / 420.0 + 0.31).rgb;
	vec3 m = (texture(map, (world - map_rect.xy) / map_rect.zw).rgb - 0.5) * 64.0;
	// the sand
	float lv = (s.r + 0.05 * q.r) * 8.0;
	float id = floor(lv);
	float f = lv - id;
	float slope = max(fwidth(s.r + 0.05 * q.r) * 8.0, 0.012);
	vec3 col = mix(tone(id - 1.0), tone(id), smoothstep(0.0, slope, f));
	col = mix(col, tone(id + 1.0), step(d, 0.50 * smoothstep(0.62, 1.0, f)));
	// red earth
	float earth = texture(sheet, world / vec2(1700.0, 1150.0) + 0.57).r - 0.83;
	earth = earth * 420.0 + (q.r - 0.5) * 60.0 + (q.b - 0.5) * 12.0;
	vec3 e = mix(red, gold, step(d, 0.42 * smoothstep(17.0, 0.0, earth)));
	col = mix(col, e, cut(earth, fine));
	// the riverbed
	float r = m.g + (q.r - 0.5) * 16.0 + (q.b - 0.5) * 3.0;
	if (r > -4.0) {
		float lines = r + 9.0 * (s.b - 0.5);
		vec3 b = mix(bed, pale, cut(abs(fract(lines / 13.0) - 0.5) * 13.0 - 5.0, fine));
		b = mix(b, sand, step(d, 0.5 * smoothstep(9.0, 0.0, r)));
		col = mix(col, b, cut(r, fine));
		col = mix(col, red, cut(1.1 + 1.3 * q.b - abs(r), fine) * cut(q.r - 0.30, 0.02));
	}
	// a pool
	float w = m.b + (q.b - 0.5) * 5.0;
	if (w > -8.0) {
		col = mix(col, gold, cut(w + 5.0, fine));
		vec3 b = mix(pool, pool_lit, cut(w - 9.0 - 4.0 * q.r, fine));
		b = mix(b, pool, step(d, 0.45 * smoothstep(22.0, 9.0, w)));
		float glint = texture(sheet, vec2(world.x / 260.0, world.y / 40.0)).b;
		b = mix(b, cream, cut((glint - 0.80) * 24.0, fine * 2.0) * step(7.0, w));
		col = mix(col, b, cut(w, fine));
	}
	// the long shadows
	float sh = cut(m.r - 5.0 + (q.b - 0.5) * 2.5, fine);
	col *= mix(vec3(1.0), shade, sh);
	COLOR = vec4(col, 1.0);
}
