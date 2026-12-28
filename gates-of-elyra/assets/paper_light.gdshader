shader_type canvas_item;
render_mode unshaded;
// Anything cut from paper that stands (or lies) in Lanternfold, lit by the one lantern (paper_lamp.gdshaderinc). Its picture is the
// paper's own colour. A thing that never moves has a small picture of what falls on IT (`tile`: the shadows of whatever stands
// between it and the lantern); one that walks asks the ground a little further on, where the light that passes it at that height lands.
// It is a card with one fold down its middle, so one half is turned to the lantern and one away.
#include "res://assets/paper_lamp.gdshaderinc"

uniform sampler2D tiles : filter_linear, repeat_disable;
uniform vec4 tile = vec4(-1.0);      // its place in tiles.png (x, y, w, h of 1), or none
uniform vec4 box = vec4(0.0);        // the thing itself: left, top, width, height, px from its foot
uniform bool flat_down = false;      // lies on the ground: lit where each part of it is
uniform bool walks = false;
uniform bool open = false;           // the screen: nothing stands between it and the lantern
uniform float own = 0.0;             // the great lantern: a light behind its own paper
uniform float fold = 0.0;
uniform float panes = 0.0;           // it has windows: they're holes, and the lantern's light comes straight through them
uniform bool keeps = false;          // keeps its own colours, whatever the rest is made of (people, the screen, the lantern)
varying vec2 foot;
varying vec2 here;
varying vec4 tint;

void vertex() {
	here = VERTEX;
	vec2 at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	foot = flat_down ? at : (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	tint = COLOR;
}

void fragment() {
	vec4 px = texture(TEXTURE, UV);
	vec3 paper = mix(px.rgb, vec3(1.0, 0.97, 0.92) * (0.30 + 0.70 * smoothstep(0.05, 0.62, dot(px.rgb, vec3(0.34, 0.42, 0.24)))), keeps ? 0.0 : white);
	vec3 s = seen_from_lamp(foot);
	float up = flat_down ? 0.0 : max(-here.y, 0.0);
	vec2 lands = foot + vec2(flat_down ? 0.0 : here.x, 0.0) + s.xy * vec2(1.0, 1.0 / SLANT) * up * 2.0;
	vec3 v;
	if (tile.x >= 0.0) {
		vec2 q = clamp((here - box.xy) / box.zw, vec2(0.022, 0.017), vec2(0.978, 0.983));
		v = plain(textureLod(tiles, tile.xy + q * tile.zw, 0.0).rgb);
	} else if (open) {
		v = vec3(0.86);
	} else {
		v = reaches(flat_down ? foot - s.xy * 5.0 : lands);
	}
	vec3 dark = in_the_dark(s.z);
	// (far out a thing the lantern lights through is bigger than whatever it falls on: then it's in that patch of light or it isn't)
	float whole = flat_down || walks ? 0.0 : smoothstep(200.0, 480.0, s.z);
	vec3 l = lamp(mix(lands, foot, whole), s.z + up * 2.0 * (1.0 - whole)) * v;
	// the fold: the half whose face is turned to the lantern has more of it
	float side = clamp(here.x / 3.0, -1.0, 1.0);
	l *= 1.0 - fold * side * s.x * 0.42 - fold * 0.05 * side;
	// the edge toward the lantern catches it
	float edge = px.a * (1.0 - texture(TEXTURE, UV - s.xy * TEXTURE_PIXEL_SIZE * 3.2).a);
	vec3 c = paper * (dark + l) + edge * l * 0.42 * (walks ? 0.55 : 1.0);
	c += panes * smoothstep(0.82, 0.92, px.r) * smoothstep(0.30, 0.42, px.r - px.b) * vec3(1.0, 0.70, 0.34) * 0.55;
	c = mix(c, px.rgb * vec3(1.42, 1.32, 1.12), own * smoothstep(0.42, 0.74, px.r * 0.6 + px.g * 0.4));
	if (walks) {                     // (nobody is ever lost in the dark)
		c = max(c, px.rgb * mix(vec3(0.50, 0.44, 0.56), vec3(1.0), 0.45 * l));
	}
	COLOR = vec4(c, px.a) * tint;
}
