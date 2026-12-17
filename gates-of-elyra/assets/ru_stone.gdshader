shader_type canvas_item;
// The Ruin's ground (StoneGround): buried halls seen from above, from one grid of materials.
//
// Every cell (16 px) is a FLOOR (flagstone, moss, rubble, grass...) or ROCK (1 the walls and the earth they're cut
// into, 2 the hill's own earth outside, 3 a mound where the roof came down).
// A wall has a height (wall_h). Seen at the game's angle, a wall's TOP is drawn where it stands shifted up by its
// height, and its south FACE fills the band between the top and the floor. So for a point q:
//   * q is inside rock and so is q + wall_h below it  -> the wall's top (cap)
//   * q is inside rock but q + wall_h is floor         -> the face, at its depth below the top
//   * q is floor                                       -> the floor, darkened beside the walls
// The part of a wall's top that hangs over the floor north of it (where you can stand behind a wall) is not drawn
// here: RuinLipView draws it, with this shader in mode 1, in the depth-sorted scenery, so it covers whoever stands
// there and fades while they do.
//
// sdf_tex is a signed distance to the rock's edge (+ inside rock), filtered, so edges are smooth at any zoom and
// corners round off. mat_tex names each cell's material (unfiltered).

uniform sampler2D mat_tex : filter_nearest;
uniform sampler2D sdf_tex : filter_linear;
uniform sampler2D atlas : filter_nearest;
uniform vec2 origin = vec2(0.0);
uniform float cell = 16.0;
uniform vec2 gsize = vec2(1.0);
uniform float sdf_unit = 2.0;     // px per sdf step (the byte is 128 + d / sdf_unit)
uniform float wall_h = 48.0;
uniform float tile = 128.0;
uniform int mode = 0;             // 0 the ground, 1 a wall top's overhang (RuinLipView)
uniform float coping = 15.0;      // how deep the dressed coping runs in from a wall top's edge
uniform float deep_dark = 0.1;    // how dark the earth gets far inside the rock
uniform float ao = 0.42;          // how much a wall darkens the floor beside it
uniform float warp = 9.0;         // how far a floor material's edge wanders (natural edges only)
uniform int decals = 9;          // how many small things lie in the atlas's decal row
uniform float decal_cell = 52.0;  // at most one in each cell this size
uniform float decal_chance = 0.5;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec2 grid_uv(vec2 q) {
	return (q - origin) / (cell * gsize);
}

int mat_at(vec2 q) {
	vec2 uv = grid_uv(q);
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 1;
	}
	return int(texture(mat_tex, uv).r * 255.0 + 0.5);
}

float sdf_at(vec2 q) {
	vec2 uv = grid_uv(q);
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 200.0;
	}
	return (texture(sdf_tex, uv).r * 255.0 - 128.0) * sdf_unit;
}

vec3 atlas_at(int col, int row, vec2 q, float h) {
	vec2 l = vec2(mod(q.x, tile), mod(q.y, h));
	vec2 sz = vec2(textureSize(atlas, 0));
	return texture(atlas, (vec2(float(col), float(row)) * tile + floor(l) + 0.5) / sz).rgb;
}

// Which rock stands at p: its kinds meet along a wandering line, not the grid's steps.
int rock_kind(vec2 p) {
	vec2 w = vec2(vnoise(p / 23.0 + 5.0), vnoise(p / 23.0 + 71.0)) - 0.5;
	int k = mat_at(p + w * 22.0);
	return k < 10 ? k : mat_at(p);
}

// A wall's top at q, `dc` deep into the rock (measured at the point it stands on), of rock kind `kind`.
vec3 cap(vec2 q, float dc, int kind) {
	float n = vnoise(q / 23.0);
	vec3 c;
	if (kind == 2) {
		// the hill's outside: grass, its rim lit where it breaks over the face
		c = atlas_at(2, 1, q, tile);
		c *= mix(1.0, 0.78, smoothstep(60.0, 260.0, dc));
		// where the hill's top gives way to the buried halls' dark earth, it darkens into it
		// (four looks around, turned a little differently at every pixel, so the shading dithers like pixel art)
		float open_ = 0.0;
		float a0 = hash(q) * 6.2832;
		for (int i = 0; i < 4; i++) {
			float a = a0 + float(i) * 1.5708;
			float r = 14.0 + 18.0 * hash(q + float(i) * 3.7);
			open_ += rock_kind(q + vec2(0.0, wall_h) + vec2(cos(a), sin(a)) * r) == 1 ? 0.0 : 0.25;
		}
		c *= mix(0.16, 1.0, open_ * open_);
		if (dc < 2.5) {
			c = c * 1.18 + vec3(0.03);
		}
		return c;
	}
	if (kind == 3) {
		// a mound of fallen roof: broken stone heaped higher toward its middle, its rim catching the light
		// tumbled blocks of the roof, among its broken stone
		c = mix(atlas_at(3, 0, q, tile), atlas_at(0, 1, q * vec2(1.0, 1.3) + 17.0, tile), step(0.5, vnoise(q / 11.0)));
		c *= 0.78 + 0.34 * smoothstep(0.0, 30.0, dc) + (n - 0.5) * 0.12;
		if (dc < 2.5) {
			c = c * 1.2 + vec3(0.02);
		}
		return c;
	}
	float edge = coping + (n - 0.5) * 6.0;
	if (dc < edge) {
		c = atlas_at(0, 1, q, tile);
		if (dc < 1.6) {
			c = c * 1.22 + vec3(0.02);                 // the lit lip of the coping
		} else if (dc > edge - 2.0) {
			c *= 0.86;                                 // the coping's inner joint
		}
	} else if (dc < edge + 28.0) {
		// the wall's core: more blocks, a little lower than its dressed edge
		c = atlas_at(0, 1, q + vec2(37.0, 53.0), tile) * 0.9;
	} else {
		c = atlas_at(1, 1, q, tile);
		c *= mix(0.5, deep_dark, smoothstep(edge + 28.0, 72.0, dc + (n - 0.5) * 16.0));
	}
	return c;
}

// The face band at q, `t` px above the floor line it stands on (wall_h at the top, 0 at the bottom).
vec3 face(vec2 q, float t, int kind) {
	float row = clamp(wall_h - t, 0.0, wall_h - 0.5);
	if (kind == 3) {
		// a mound's slope: the same broken stone, shading away down to the floor
		vec3 blocks = atlas_at(1, 2, vec2(q.x * 0.8 + 31.0, row), tile);
		vec3 grit = atlas_at(3, 0, q + vec2(0.0, row * 0.6), tile);
		return mix(grit, blocks, step(0.45, vnoise(vec2(q.x / 9.0, row / 7.0)))) * (0.42 + 0.4 * (t / wall_h));
	}
	int col = kind == 2 ? 2 : 0;
	vec3 c = atlas_at(col, 2, vec2(q.x, row), tile);
	// the face's ends, where a wall turns away north: lit on the west end, shaded on the east
	if (sdf_at(q + vec2(-3.0, 0.0)) <= 0.0 && sdf_at(q + vec2(-3.0, -wall_h)) <= 0.0) {
		c *= 1.16;
	} else if (sdf_at(q + vec2(3.0, 0.0)) <= 0.0 && sdf_at(q + vec2(3.0, -wall_h)) <= 0.0) {
		c *= 0.66;
	}
	return c;
}

vec3 floor_at(vec2 q, float d) {
	int m = mat_at(q);
	// natural floors wander into each other; dressed stone keeps its line
	vec2 w = vec2(vnoise(q / 19.0), vnoise(q / 19.0 + 37.0)) - 0.5
		+ (vec2(vnoise(q / 6.0 + 11.0), vnoise(q / 6.0 + 53.0)) - 0.5) * 0.45;
	int mw = mat_at(q + w * warp * 2.0);
	if (mw >= 10) {
		m = mw;
	}
	if (m < 10) {
		m = 10;
	}
	vec3 c = atlas_at(m - 10, 0, q, tile);
	// broad variation, so the tiles don't read as tiles
	c *= 0.92 + 0.16 * vnoise(q / 170.0);
	// something small lying there: one decal at most per cell, somewhere in it
	vec2 cc = floor(q / decal_cell);
	if (hash(cc + 7.13) < decal_chance) {
		vec2 off = floor(vec2(hash(cc + 1.7), hash(cc + 2.9)) * (decal_cell - 32.0));
		vec2 l = floor(q - cc * decal_cell - off);
		if (l.x >= 0.0 && l.y >= 0.0 && l.x < 32.0 && l.y < 32.0) {
			int k = int(hash(cc + 3.31) * float(decals)) % decals;
			vec2 sz = vec2(textureSize(atlas, 0));
			vec4 dcol = texture(atlas, (vec2(float(k) * 32.0, 3.0 * tile) + l + 0.5) / sz);
			c = mix(c, dcol.rgb * (0.92 + 0.16 * vnoise(q / 170.0)), dcol.a);
		}
	}
	// the walls darken the floor beside them; more under the light's lee (the lower right of a wall)
	float near = 1.0 - smoothstep(0.0, 26.0, -d);
	float lee = step(0.0, sdf_at(q + vec2(-9.0, -13.0))) * 0.55 + step(0.0, sdf_at(q + vec2(-5.0, -7.0))) * 0.45;
	c *= 1.0 - ao * max(near * 0.8, lee * 0.75);
	return c;
}

void fragment() {
	vec2 q = floor(world) + 0.5;
	float d = sdf_at(q);
	if (mode == 1) {
		float dc = sdf_at(q + vec2(0.0, wall_h));
		if (d > 0.0 || dc <= 0.0) {
			discard;
		}
		COLOR = vec4(cap(q, dc, rock_kind(q + vec2(0.0, wall_h))), COLOR.a);
	} else if (d > 0.0) {
		float dc = sdf_at(q + vec2(0.0, wall_h));
		int kind = mat_at(q);
		if (dc > 0.0) {
			COLOR = vec4(cap(q, dc, rock_kind(q + vec2(0.0, wall_h))), 1.0);
		} else {
			// how far down to the floor line: march, then refine between the last two steps
			float prev = d;
			float t = wall_h;
			for (int i = 1; i <= 12; i++) {
				float s = float(i) * 4.0;
				float v = sdf_at(q + vec2(0.0, s));
				if (v <= 0.0) {
					t = s - 4.0 + 4.0 * prev / max(0.001, prev - v);
					break;
				}
				prev = v;
			}
			COLOR = vec4(face(q, t, kind), 1.0);
		}
	} else if (d > -1.5 && sdf_at(q + vec2(0.0, wall_h)) > 0.0) {
		// the floor's last pixel under a wall top's overhang: the overhang (RuinLipView) can leave it uncovered by
		// a rounding, so draw the wall top here too
		COLOR = vec4(cap(q, sdf_at(q + vec2(0.0, wall_h)), rock_kind(q + vec2(0.0, wall_h))), 1.0);
	} else {
		COLOR = vec4(floor_at(q, d), 1.0);
	}
}
