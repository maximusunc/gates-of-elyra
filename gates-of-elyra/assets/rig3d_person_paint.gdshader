shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A person drawn live, step 2, in the smooth styles (Soft, Button, Storybook, Inked): the facts (rig3d_person_code) filled
// in, shaded, given their face and their lines, still at four times the size; rig3d_person_shrink then averages it down,
// which is what makes the edges smooth. The same rules as `finish` in tools/rig3d/styles.py, where they're easier to read;
// tools/rig3d/check_player.py checks the two agree. Colours come out multiplied by their alpha.
#include "res://assets/rig3d_person_facts.gdshaderinc"
uniform sampler2D faces : filter_linear_mipmap, repeat_disable;   // the drawn eyes, mouths and blush, multiplied by alpha
uniform vec4 fill[32];                     // per part: its colour; alpha, how much nearer than what's behind it gets a line
uniform vec4 dark[32];                     // ...on the side away from the light
uniform vec4 ink[32];                      // ...and the line round it
uniform vec4 glow = vec4(1.0);             // the light on the hair
uniform vec4 pattern_ink = vec4(0.0);      // instead of `dark`: strokes or dots of this, this strongly
uniform float dots = 0.0;                  // dots, not strokes
uniform float weight = 1.0;                // the lines': 0 none, under 0.8 thin, over 1.4 heavy
uniform float tinted = 0.0;                // a line takes the colour of the part it goes round
uniform float sketch = 0.0;                // each line drawn again beside itself, lightly
uniform vec3 joined[2];                    // pairs of parts sewn together: a line only where one stands this far clear of the other
uniform float skin = -1.0;
uniform float side_on = -1.0;              // which picture is seen from the side
uniform vec4 far_ink = vec4(0.23, 0.15, 0.28, 0.22);
// The face: up to eight drawings a picture. Each: the turn from the picture to the drawings, where the picture's corner falls in
// them, and which drawing (its left top corner; negative: none).
uniform vec4 face_turn[40];
uniform vec4 face_at[40];
uniform float face_tile = 64.0;
uniform float face_lod = 0.0;
uniform vec2 face_tinted = vec2(99.0);     // from which column on a drawing is only a shape, for face_inks: the first, then the second
uniform vec4 face_inks[2];

bool line_between(Fact a, Fact b) {
	float gap = abs(a.far - b.far);
	if (a.part == b.part && gap <= 0.02) {
		return false;
	}
	bool line = a.part != b.part || gap > (a.far < b.far ? fill[a.part].a : fill[b.part].a);
	vec2 two = vec2(float(a.part), float(b.part));
	for (int i = 0; i < 2; i++) {
		if (gap < joined[i].z && (distance(two, joined[i].xy) < 0.5 || distance(two.yx, joined[i].xy) < 0.5)) {
			line = false;
		}
	}
	return line;
}

// Is this texel on the near side of a line (x), on the far side (y)?
bvec2 sides(ivec2 p, ivec4 box, Fact me) {
	bvec2 on = bvec2(false);
	ivec2 step_to[4] = ivec2[](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1));
	for (int i = 0; i < 4; i++) {
		Fact o = fact(p + step_to[i], box);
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
			ivec2 q = p + step_to[i];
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
			ivec2 q = p + step_to[i];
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
	vec2 t = fract(vec2(p.x * cos(a) + p.y * sin(a), -p.x * sin(a) + p.y * cos(a)) / 8.0);
	if (dots > 0.5) {
		return distance(t, vec2(0.5)) < 0.34 ? 1.0 : 0.0;
	}
	return t.x < 0.36 ? 1.0 : 0.0;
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
		if (abs(skin - float(me.part)) < 0.5) {
			for (int i = picture * 8; i < picture * 8 + 8; i++) {
				if (face_at[i].z >= 0.0) {
					vec2 t = vec2(dot(face_turn[i].xy, at), dot(face_turn[i].zw, at)) + face_at[i].xy;
					if (t.x > 0.0 && t.y > 0.0 && t.x < face_tile && t.y < face_tile) {
						vec4 d = textureLod(faces, (face_at[i].zw * face_tile + t) / vec2(textureSize(faces, 0)), face_lod);
						if (face_at[i].z > face_tinted.x - 0.5) {
							d.rgb = face_inks[face_at[i].z > face_tinted.y - 0.5 ? 1 : 0].rgb * d.a;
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
			ivec2 q = p - ivec2(1);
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
	COLOR = vec4(c * alpha, alpha);
}
