shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A person drawn live, step 2, in the smooth styles (Soft, Button, Storybook, Inked): the facts (rig3d_person_code) filled
// in, shaded, given their face and their lines, still at four times the size; rig3d_person_shrink then averages it down,
// which is what makes the edges smooth. The same rules as `finish` in tools/rig3d/styles.py, where they're easier to read;
// tools/rig3d/check_player.py checks the two agree. Colours come out multiplied by their alpha.
#include "res://assets/rig3d_person_facts.gdshaderinc"
uniform sampler2D faces : filter_linear_mipmap, repeat_disable;   // the drawn eyes, mouths and blush, multiplied by alpha
uniform vec4 fill[40];                     // per part: its colour; alpha, how much nearer than what's behind it gets a line
uniform vec4 dark[40];                     // ...on the side away from the light
uniform vec4 ink[40];                      // ...and the line round it
uniform vec4 glow = vec4(1.0);             // the light on the hair
uniform vec4 pattern_ink = vec4(0.0);      // instead of `dark`: strokes or dots of this, this strongly
uniform float dots = 0.0;                  // dots, not strokes
uniform float weight = 1.0;                // the lines': 0 none, under 0.8 thin, over 1.4 heavy
uniform float tinted = 0.0;                // a line takes the colour of the part it goes round
uniform float pen = 1.0;                   // how many texels are one of the sheets': a larger picture's lines are as thick on the person
uniform float sketch = 0.0;                // each line drawn again beside itself, lightly
uniform vec4 sewn[40];                     // per part, two others it's fixed to: a line between them only where one stands this far clear
uniform float takes[40];                   // per part, what of the face may be drawn on it: 1 all, 2 the mouth and nose, 4 the glasses (added up)
uniform float side_on = -1.0;              // which picture is seen from the side
uniform vec4 far_ink = vec4(0.23, 0.15, 0.28, 0.22);
// The face: up to eleven drawings a picture. Each: the turn from the picture to the drawings, where the picture's corner falls in
// them, and which drawing (its left top corner; negative: none).
uniform vec4 face_turn[55];
uniform vec4 face_at[55];
uniform float face_tile = 64.0;
uniform float face_lod = 0.0;
uniform vec3 face_tinted = vec3(99.0);     // from which column on a drawing's black is one of face_inks: the first, the second, the third (glasses)
uniform vec4 face_inks[3];
uniform vec2 mouths = vec2(0.0);           // the mouths' columns, from and up to
// A PAPER PUPPET (PlayerStudio's "paper" sheets, Lanternfold): every part one flat piece, throwing a hair of shadow on the piece behind
// it, with light along its cut edges, a card backing round the whole, and a brass pin at each joint.
uniform float paper = 0.0;
// A STUFFED DOLL (PlayerStudio's "pillow" sheets, Dozewood): each part a little cushion, fat in its middle and gathered at its seams,
// in the wood's own moonlight. Its warm light is the world's to add (assets/pillow_actor.gdshader), from the sheet's other half.
uniform float pillow = 0.0;
uniform sampler2D turned : filter_nearest, repeat_disable;     // which way each texel faces (rig3d_person_code)
uniform vec3 sky_light = vec3(0.80, 0.77, 0.94);
uniform vec3 key_light = vec3(0.74, 0.69, 0.68);
uniform vec4 pins[20];                     // four a picture: where, how far away, and 1 if there is one

bool line_between(Fact a, Fact b) {
	float gap = abs(a.far - b.far);
	if (a.part == b.part && gap <= 0.02) {
		return false;
	}
	bool line = a.part != b.part || gap > (a.far < b.far ? fill[a.part].a : fill[b.part].a);
	vec4 to = vec4(sewn[a.part].xz - float(b.part), sewn[b.part].xz - float(a.part));
	vec4 clear = vec4(sewn[a.part].yw, sewn[b.part].yw);
	return line && dot(step(abs(to), vec4(0.4)) * step(vec4(gap), clear), vec4(1.0)) < 0.5;
}

// Is this texel on the near side of a line (x), on the far side (y)?
bvec2 sides(ivec2 p, ivec4 box, Fact me) {
	bvec2 on = bvec2(false);
	ivec2 step_to[4] = ivec2[](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1));
	for (int i = 0; i < 4; i++) {
		Fact o = fact(p + step_to[i] * int(pen), box);
		if (line_between(me, o)) {
			on.x = on.x || (me.part > 0 && me.far <= o.far);
			on.y = on.y || ((me.part > 0 || o.part > 0) && me.far > o.far);
		}
	}
	return on;
}

// The line on this texel: its colour, and alpha 1 if there is one.
vec4 line_at(ivec2 p, ivec4 box, Fact me) {
	ivec2 step_to[4] = ivec2[](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1));
	bvec2 on = sides(p, box, me);
	bool line = weight < 0.8 ? on.y : (on.x || on.y);
	if (!line && weight >= 1.4) {
		for (int i = 0; i < 4 && !line; i++) {
			ivec2 q = p + step_to[i] * int(pen);
			if (q.x >= box.x && q.y >= box.y && q.x < box.z && q.y < int(cell.y)) {
				line = sides(q, box, fact(q, box)).y;
			}
		}
	}
	if (!line) {
		return vec4(0.0);
	}
	int owner = on.x ? me.part : 0;
	if (tinted > 0.5 && on.y) {
		for (int i = 0; i < 4 && owner == 0; i++) {
			ivec2 q = p + step_to[i] * int(pen);
			Fact o = fact(q, box);
			if (o.part > 0 && sides(q, box, o).x) {
				owner = o.part;
			}
		}
	}
	return vec4(ink[owner].rgb, 1.0);
}

float pattern_at(vec2 p) {
	float a = radians(dots > 0.5 ? 45.0 : 40.0);
	vec2 t = fract(vec2(p.x * cos(a) + p.y * sin(a), -p.x * sin(a) + p.y * cos(a)) / (8.0 * pen));
	if (dots > 0.5) {
		return distance(t, vec2(0.5)) < 0.34 ? 1.0 : 0.0;
	}
	return t.x < 0.36 ? 1.0 : 0.0;
}

// How this texel's piece of paper stands to the pieces round it.
vec3 cut_paper(vec3 c, ivec2 p, ivec4 box, Fact me) {
	float shade = 0.0;
	for (int i = 1; i <= 4; i++) {         // what stands over it, up and to the left, where the shadow comes from
		Fact o = fact(p - ivec2(i, i * 3) * int(pen), box);
		if (o.part > 0 && o.part != me.part && o.far < me.far - 0.012) {
			shade = max(shade, 1.0 - float(i - 1) * 0.18);
		}
	}
	c *= mix(vec3(1.0), vec3(0.50, 0.36, 0.50), shade);
	Fact up = fact(p - ivec2(1, 3) * int(pen), box);
	Fact low = fact(p + ivec2(1, 3) * int(pen), box);
	bool lit = up.part == 0 || (up.part != me.part && up.far > me.far + 0.012);
	bool lip = low.part != 0 && low.part != me.part && low.far > me.far + 0.012;
	c += (vec3(0.10, 0.07, 0.03) + 0.30 * c) * (lit ? 0.85 : (lip ? 0.6 : 0.0));
	return c;
}

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float soft_noise(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// The nap of the cloth: short fibres lying every way.
float nap(vec2 q) {
	return soft_noise(q * vec2(0.55, 0.16)) * 0.5 + soft_noise(vec2(q.x * 0.17 + q.y * 0.5, q.y * 0.17 - q.x * 0.5)) * 0.5;
}

vec3 stuffed(vec3 c, ivec2 p, ivec4 box, Fact me, vec2 at) {
	vec3 n = normalize((texelFetch(turned, p, 0).rgb - 0.3) / 0.7 * 2.0 - 1.0);
	float near = 1.0;                      // how far it is to this part's own edge, 1: well inside
	vec2 out_ = vec2(0.0);                 // and which way
	for (int i = 0; i < 12; i++) {
		vec2 d = vec2(cos(float(i) * 0.5236), sin(float(i) * 0.5236));
		float hit = 1.0;
		for (int j = 1; j <= 4; j++) {
			float r = float(j * j) * 1.35 * pen;
			Fact o = fact(p + ivec2(round(d * r)), box);
			if (o.part != me.part || abs(o.far - me.far) > 0.10) {
				hit = float(j - 1) / 4.0;
				break;
			}
		}
		near = min(near, hit);
		out_ += d * (1.0 - hit);
	}
	float along = dot(at, normalize(vec2(-out_.y, out_.x) + 0.0001)) / pen;
	float gather = (soft_noise(vec2(along * 0.24, float(me.part) * 7.0)) - 0.5) * (1.0 - near) * step(0.6, length(out_));
	n = normalize(n + vec3(out_.x, -out_.y, 0.0) * 0.16 * (1.0 - near) + vec3(gather * 0.9, gather * 0.3, 0.0));
	float key = max(0.0, dot(n, normalize(vec3(-0.45, 0.72, 0.55))) * 0.8 + 0.2);
	vec3 light = sky_light * (0.62 + 0.38 * n.y) + key_light * key;
	float deep = mix(0.66, 1.0, smoothstep(0.0, 0.75, near)) * (1.0 + gather * 0.5);
	return c * light * deep * (0.90 + 0.20 * nap(at / pen));
}

void fragment() {
	ivec2 p = ivec2(UV * vec2(textureSize(code, 0)));
	ivec4 box = box_of(p);
	int picture = p.x / (box.z - box.x);
	vec2 at = vec2(p - box.xy) + 0.5;
	Fact me = fact(p, box);
	vec3 c = vec3(0.0);
	float alpha = 0.0;
	if (me.part > 0) {
		alpha = 1.0;
		c = fill[me.part].rgb;
		if (me.marks % 2 == 1) {
			c = pattern_ink.a > 0.0 ? mix(c, pattern_ink.rgb, pattern_ink.a * pattern_at(at)) : dark[me.part].rgb;
		}
		bool far_limb = false;
		if (me.marks >= 2) {
			if (abs(glow.a - float(me.part)) < 0.5) {
				c = mix(c, glow.rgb, 0.7);
			} else {
				far_limb = abs(side_on - float(picture)) < 0.5;
			}
		}
		if (paper > 0.5) {
			c = cut_paper(c, p, box, me);
		}
		if (pillow > 0.5) {
			c = stuffed(c, p, box, me, at);
		}
		int may = int(takes[me.part] + 0.5);
		if (may > 0) {
			for (int i = picture * 11; i < picture * 11 + 11; i++) {
				float col = face_at[i].z;
				bool glasses = col > face_tinted.z - 0.5;
				bool low = (col > mouths.x - 0.5 && col < mouths.y - 0.5) || (col > face_tinted.y - 0.5 && !glasses);
				if (col >= 0.0 && (may % 2 == 1 || (glasses && may >= 4) || (low && may / 2 % 2 == 1))) {
					vec2 t = vec2(dot(face_turn[i].xy, at), dot(face_turn[i].zw, at)) + face_at[i].xy;
					if (t.x > 0.0 && t.y > 0.0 && t.x < face_tile && t.y < face_tile) {
						vec4 d = textureLod(faces, (face_at[i].zw * face_tile + t) / vec2(textureSize(faces, 0)), face_lod);
						if (col > face_tinted.x - 0.5) {
							d.rgb += face_inks[glasses ? 2 : (col > face_tinted.y - 0.5 ? 1 : 0)].rgb * (d.a - d.r);
						}
						c = d.rgb + c * (1.0 - d.a);
					}
				}
			}
		}
		if (far_limb) {
			c = mix(c, far_ink.rgb, far_ink.a);
		}
	}
	if (weight > 0.0) {
		if (sketch > 0.5) {
			ivec2 q = p - ivec2(int(pen));
			if (q.x >= box.x && q.y >= box.y) {
				vec4 again = line_at(q, box, fact(q, box));
				if (again.a > 0.5) {
					c = mix(me.part > 0 ? c : again.rgb, again.rgb, 0.45);
					alpha = max(alpha, 0.45);
				}
			}
		}
		vec4 line = line_at(p, box, me);
		if (line.a > 0.5) {
			c = line.rgb;
			alpha = 1.0;
		}
	}
	if (pillow > 0.5 && me.part == 0) {    // the fluff that stands off its edge
		for (int i = 0; i < 8 && alpha < 0.1; i++) {
			vec2 d = vec2(cos(float(i) * 0.7854), sin(float(i) * 0.7854)) * 2.6 * pen;
			Fact o = fact(p + ivec2(round(d)), box);
			if (o.part > 0) {
				c = fill[o.part].rgb * (sky_light * 0.8 + key_light * (d.y > 0.0 ? 0.7 : 0.15));
				alpha = 0.6 * step(0.52, nap(at / pen * 1.7));
			}
		}
	}
	if (paper > 0.5) {
		if (me.part == 0) {                // the card behind, a little wider than the paper
			for (int i = 0; i < 12 && alpha < 0.5; i++) {
				float a = float(i) * 0.5236;
				if (fact(p + ivec2(round(vec2(cos(a), sin(a)) * 3.4 * pen)), box).part > 0) {
					c = fill[0].rgb;
					alpha = 1.0;
				}
			}
		} else {
			for (int i = picture * 4; i < picture * 4 + 4; i++) {
				float d = distance(at, pins[i].xy) / pen;
				if (pins[i].w > 0.5 && d < 7.0 && me.far > pins[i].z - 0.10) {
					vec3 brass = mix(vec3(0.98, 0.74, 0.30), vec3(1.0, 0.95, 0.72), smoothstep(3.4, 1.0, distance(at, pins[i].xy - vec2(1.6) * pen) / pen));
					c = d < 5.4 ? brass : mix(c, vec3(0.26, 0.12, 0.14), 0.8);
				}
			}
		}
	}
	COLOR = vec4(c * alpha, alpha);
}
