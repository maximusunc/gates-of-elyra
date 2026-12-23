shader_type canvas_item;
// The Ruin's ground, ENGRAVED (StoneGround, `ground` "medium": "etch"; docs/world-mediums-design.md): the same buried halls,
// from the same two grids and by the same rules as ru_stone.gdshader (read that first: caps, faces, floors, the lip),
// printed from cut lines. The tiles (tools/etchart/ruin.py) hold the lines that belong to the stone itself; the shade beside
// a wall, under a lip and down a face is cut here, as more lines. Never a grey.

uniform sampler2D mat_tex : filter_nearest;
uniform sampler2D sdf_tex : filter_linear;
uniform sampler2D atlas : filter_linear;
uniform vec2 origin = vec2(0.0);
uniform float cell = 16.0;
uniform vec2 gsize = vec2(1.0);
uniform float sdf_unit = 2.0;
uniform float wall_h = 48.0;
uniform float tile = 128.0;
uniform float dense = 3.0;        // texels of the atlas a game px
uniform int mode = 0;             // 0 the ground, 1 a wall top's overhang (RuinLipView)
uniform float coping = 15.0;
uniform float warp = 9.0;
uniform int decals = 9;
uniform float decal_cell = 58.0;
uniform float decal_chance = 0.42;
uniform vec3 ink = vec3(0.120, 0.085, 0.070);
uniform vec3 paper = vec3(0.945, 0.900, 0.800);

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
	vec2 l = clamp(vec2(mod(q.x, tile), mod(q.y, h)), vec2(0.17), vec2(tile, h) - 0.17);
	return textureLod(atlas, (vec2(float(col), float(row)) * tile + l) * dense / vec2(textureSize(atlas, 0)), 0.0).rgb;
}

int rock_kind(vec2 p) {
	vec2 w = vec2(vnoise(p / 23.0 + 5.0), vnoise(p / 23.0 + 71.0)) - 0.5;
	int k = mat_at(p + w * 22.0);
	return k < 10 ? k : mat_at(p);
}

// Lines cut across the picture: `dark` 0..1 is how much ink; past half a second set crosses the first.
float cut(vec2 q, vec2 n, float gap, float dark) {
	float u = dot(q, n) / gap + (vnoise(q / 13.0) - 0.5) * 0.9;
	float f = abs(fract(u) - 0.5) * 2.0;
	float w = dark * 0.72 * (0.82 + 0.36 * vnoise(q / 4.0 + 9.0));
	return (1.0 - smoothstep(w - 0.13, w + 0.13, f)) * smoothstep(0.02, 0.10, dark);
}

float hatch(vec2 q, float dark) {
	float c = cut(q, vec2(-0.42, 0.91), 1.5, min(dark * 1.25, 1.0));
	return max(c, cut(q, vec2(0.80, 0.60), 1.6, clamp((dark - 0.45) * 1.7, 0.0, 1.0)));
}

float rim(float d, float at, float w) {
	return 1.0 - smoothstep(w * 0.5 - 0.17, w * 0.5 + 0.17, abs(d - at));
}

// A wall's top, `dc` deep into the rock.
vec3 cap(vec2 q, float dc, int kind) {
	float n = vnoise(q / 23.0);
	float hand = 0.75 + 0.5 * vnoise(q / 5.0);
	vec3 c;
	float line = rim(dc, 0.35, 0.85 * hand);
	if (kind == 2) {
		c = atlas_at(2, 1, q, tile);
		float open_ = 0.0;
		for (int i = 0; i < 4; i++) {
			float a = float(i) * 1.5708 + 0.6;
			open_ += rock_kind(q + vec2(0.0, wall_h) + vec2(cos(a), sin(a)) * 24.0) == 1 ? 0.0 : 0.25;
		}
		c = mix(c, ink, hatch(q, (1.0 - open_) * 0.9 + 0.25 * smoothstep(60.0, 260.0, dc)));
	} else if (kind == 3) {
		c = atlas_at(3, 0, q, tile);
		c = mix(c, ink, hatch(q, 0.45 * (1.0 - smoothstep(0.0, 26.0, dc))));
	} else {
		float edge = coping + (n - 0.5) * 6.0;
		float inner = edge + 26.0 + (vnoise(q / 9.0) - 0.5) * 7.0;
		if (dc < edge) {
			c = atlas_at(0, 1, q, tile);
			line = max(line, rim(dc, edge - 0.4, 0.8 * hand));
		} else {
			// the wall's core, going down into solid ground: ruled closer and closer until it is nearly all ink
			c = atlas_at(0, 1, q + vec2(37.0, 53.0), tile);
			c = mix(c, ink, hatch(q, 0.30 + 0.75 * smoothstep(edge, inner + 6.0, dc)));
			c = mix(c, atlas_at(1, 1, q, tile), smoothstep(inner - 1.0, inner + 9.0, dc + (vnoise(q / 2.0) - 0.5) * 9.0));
		}
	}
	return mix(c, ink, line);
}

// The face band at q, `t` px above the floor line it stands on.
vec3 face(vec2 q, float t, int kind) {
	float row = clamp(wall_h - t, 0.0, wall_h);
	float dark = 0.45 * smoothstep(8.0, 0.0, row) + 0.22 * smoothstep(8.0, 0.0, t);     // under the lip, and at the foot
	vec3 c;
	if (kind == 3) {
		c = mix(atlas_at(3, 0, q, tile), atlas_at(1, 2, vec2(q.x * 0.8 + 31.0, row), tile), step(0.45, vnoise(vec2(q.x / 9.0, row / 7.0))));
		dark += 0.35;
	} else {
		c = atlas_at(kind == 2 ? 2 : 0, 2, vec2(q.x, row), tile);
	}
	float corner = 0.0;
	if (sdf_at(q + vec2(-3.0, 0.0)) <= 0.0 && sdf_at(q + vec2(-3.0, -wall_h)) <= 0.0) {
		c = mix(c, paper, 0.30);
	} else if (sdf_at(q + vec2(4.0, 0.0)) <= 0.0 && sdf_at(q + vec2(4.0, -wall_h)) <= 0.0) {
		dark += 0.45;
	}
	c = mix(c, ink, hatch(q, dark));
	float hand = 0.75 + 0.5 * vnoise(q / 5.0);
	return mix(c, ink, max(max(rim(row, 0.2, 0.9 * hand), rim(t, 0.3, 1.0 * hand)), corner));
}

vec3 floor_at(vec2 q, float d) {
	int m = mat_at(q);
	vec2 w = vec2(vnoise(q / 19.0), vnoise(q / 19.0 + 37.0)) - 0.5
		+ (vec2(vnoise(q / 6.0 + 11.0), vnoise(q / 6.0 + 53.0)) - 0.5) * 0.45;
	int mw = mat_at(q + w * warp * 2.0);
	if (mw >= 10) {
		m = mw;
	}
	m = max(m, 10);
	vec3 c = atlas_at(m - 10, 0, q, tile);
	c *= 0.95 + 0.09 * vnoise(q / 170.0);
	vec2 cc = floor(q / decal_cell);
	if (hash(cc + 7.13) < decal_chance) {
		vec2 off = vec2(hash(cc + 1.7), hash(cc + 2.9)) * (decal_cell - 32.0);
		vec2 l = q - cc * decal_cell - off;
		if (l.x > 0.2 && l.y > 0.2 && l.x < 31.8 && l.y < 31.8) {
			int k = int(hash(cc + 3.31) * float(decals)) % decals;
			vec4 dcol = textureLod(atlas, (vec2(float(k) * 32.0, 3.0 * tile) + l) * dense / vec2(textureSize(atlas, 0)), 0.0);
			c = mix(c, dcol.rgb, dcol.a);
		}
	}
	// a wall's shadow lies on the floor to its lower right; elsewhere only a breath of shade along its foot
	float lee = 0.0;
	for (int i = 1; i <= 4; i++) {
		lee += smoothstep(-2.0, 2.0, sdf_at(q + vec2(-3.2, -4.6) * float(i))) * 0.25;
	}
	float dark = max(0.66 * lee, 0.30 * (1.0 - smoothstep(0.0, 13.0, -d)));
	c = mix(c, ink, hatch(q, dark));
	return mix(c, ink, rim(-d, 0.2, 0.9 * (0.75 + 0.5 * vnoise(q / 5.0))));
}

void fragment() {
	vec2 q = world;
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
