shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Rebuilds a player's sheet out of BRICKS (Clickton), once, on the GPU (ScratchLook): what BrickLook does to an animal's
// sheet on the CPU, by the same rules, but nothing has to be read back from the graphics chip. Out comes the sheet at game
// size. Each picture is cut into bricks two game px square, hung from the figure's topmost row, so the bob of a step carries
// the bricks along instead of cutting the body anew. A brick takes the colour most of it has, each colour having first been
// nudged toward a stock brick's; the outside edge is darkened; a small dark detail wholly inside (an eye) is printed on.

uniform sampler2D src : filter_nearest;
uniform vec2 src_origin = vec2(0.0);
uniform vec2 src_cell = vec2(64.0, 88.0);
uniform float px = 2.0;                  // texels of the sheet a game px
uniform float out_px = 1.0;
uniform float neck = -1.0;
uniform float quantize = 0.3;

const int CELL = 2;
const float INK_LUM = 30.0 / 255.0;
const float INK_CHROMA = 12.0 / 255.0;
const vec3 STOCK[20] = vec3[](
	vec3(0.769, 0.157, 0.106), vec3(0.051, 0.412, 0.671), vec3(0.961, 0.804, 0.188), vec3(0.157, 0.498, 0.275),
	vec3(0.855, 0.522, 0.251), vec3(0.949, 0.953, 0.953), vec3(0.106, 0.165, 0.204), vec3(0.639, 0.635, 0.647),
	vec3(0.388, 0.373, 0.384), vec3(0.843, 0.773, 0.600), vec3(0.412, 0.251, 0.157), vec3(1.000, 0.596, 0.863),
	vec3(0.655, 0.514, 0.784), vec3(0.071, 0.616, 0.616), vec3(0.800, 0.557, 0.412), vec3(0.643, 0.741, 0.278),
	vec3(0.455, 0.722, 0.871), vec3(0.482, 0.180, 0.184), vec3(0.545, 0.373, 0.255), vec3(0.918, 0.718, 0.553));

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// One game px of the picture whose left top corner is `base`.
vec4 tap(ivec2 base, ivec2 q, ivec2 room) {
	if (q.x < 0 || q.y < 0 || q.x >= room.x || q.y >= room.y) {
		return vec4(0.0);
	}
	return texelFetch(src, base + ivec2((vec2(q) + 0.5) * px), 0);
}

bool is_ink(vec3 c) {
	return luma(c) < INK_LUM && max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)) < INK_CHROMA;
}

vec3 snap(vec3 c) {
	float l = luma(c);
	vec3 best = c;
	float least = 1e9;
	for (int i = 0; i < 20; i++) {
		vec3 s = STOCK[i];
		float sl = luma(s);
		vec3 d = (s - sl) - (c - l);
		float dd = dot(d, d) + 0.35 * (sl - l) * (sl - l);
		if (dd < least) {
			least = dd;
			best = s;
		}
	}
	float f = clamp(pow(l / max(luma(best), 0.001), 0.6), 0.82, 1.12);
	return mix(c, clamp(best * f, 0.0, 1.0), quantize);
}

// A brick: its colour, and what it is: 0 none, 1 there, 0.5 all outline.
vec4 brick(ivec2 base, ivec2 at, int hung, ivec2 room) {
	vec3 seen[4];
	int n = 0;
	int filled = 0;
	int size = 0;
	for (int y = 0; y < CELL; y++) {
		for (int x = 0; x < CELL; x++) {
			ivec2 q = at * CELL + ivec2(x, y + hung);
			if (q.y < 0 || q.y >= room.y) {
				continue;
			}
			size++;
			vec4 c = tap(base, q, room);
			if (c.a >= 0.5) {
				filled++;
				if (!is_ink(c.rgb)) {
					seen[n] = c.rgb;
					n++;
				}
			}
		}
	}
	if (filled * 2 < size || filled == 0) {
		return vec4(0.0);
	}
	if (n == 0) {
		return vec4(0.0, 0.0, 0.0, 0.5);
	}
	int best = 0;
	int most = 0;
	for (int i = 0; i < n; i++) {
		int same = 0;
		for (int j = 0; j < n; j++) {
			same += distance(seen[i], seen[j]) < 0.02 ? 1 : 0;
		}
		if (same > most) {
			most = same;
			best = i;
		}
	}
	return vec4(snap(seen[best]), 1.0);
}

void fragment() {
	vec2 ocell = src_cell / px * out_px;
	vec2 id = floor(pos / ocell);
	ivec2 g = ivec2((pos - id * ocell) / out_px);
	ivec2 base = ivec2(src_origin + id * src_cell);
	ivec2 room = ivec2(src_cell / px + 0.5);
	COLOR = vec4(0.0);
	int top = -1;
	for (int y = 0; y < room.y && top < 0; y++) {
		for (int x = 0; x < room.x; x++) {
			if (tap(base, ivec2(x, y), room).a >= 0.5) {
				top = y;
				break;
			}
		}
	}
	if (top >= 0) {
		int hung = top % CELL - (top % CELL > 0 ? CELL : 0);
		ivec2 at = ivec2(g.x / CELL, (g.y - hung) / CELL);
		ivec2 in_it = ivec2(g.x, g.y - hung) - at * CELL;
		vec4 me = brick(base, at, hung, room);
		vec4 l = brick(base, at + ivec2(-1, 0), hung, room);
		vec4 r = brick(base, at + ivec2(1, 0), hung, room);
		vec4 u = brick(base, at + ivec2(0, -1), hung, room);
		vec4 d = brick(base, at + ivec2(0, 1), hung, room);
		if (me.a == 0.5 && min(min(l.a, r.a), min(u.a, d.a)) > 0.0) {      // all outline, inside: as its neighbours
			me = u.a > 0.9 ? u : (d.a > 0.9 ? d : (l.a > 0.9 ? l : r));
		}
		if (me.a > 0.9) {
			float f = in_it == ivec2(0) ? 1.18 : (in_it == ivec2(CELL - 1) ? 0.88 : 1.0);
			if ((in_it.x == 0 && l.a < 0.9) || (in_it.x == CELL - 1 && r.a < 0.9) || (in_it.y == 0 && u.a < 0.9) || (in_it.y == CELL - 1 && d.a < 0.9)) {
				f = 0.42;
			}
			COLOR = vec4(min(me.rgb * f, vec3(1.0)), 1.0);
			vec4 here = tap(base, g, room);
			if (here.a >= 0.5 && is_ink(here.rgb)) {
				bool inside = true;
				for (int y = -2; y <= 2; y++) {
					for (int x = -2; x <= 2; x++) {
						inside = inside && tap(base, g + ivec2(x, y), room).a >= 0.5;
					}
				}
				if (inside) {
					COLOR = vec4(0.11, 0.102, 0.11, 1.0);
				}
			}
		}
	}
}
